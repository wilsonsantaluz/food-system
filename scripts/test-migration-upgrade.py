"""Ensaio de atualização 023 -> 026 sobre banco populado e descartável.

Cria dados comerciais reais, remove apenas as estruturas das migrações 024/025/026 e seus registros
de histórico, reinicia o servidor e confere que o mecanismo reaplica tudo sem perder empresas,
produtos, comandas, pagamentos e permissões anteriores. Também reinicia uma segunda vez para
provar que a reexecução é segura.
"""
import importlib.util
from pathlib import Path
import subprocess
import time
import unittest
import uuid

import fbdb

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)


class MigrationUpgradeTests(unittest.TestCase):
    setUpClass = classmethod(security.SecurityApiTests.setUpClass.__func__)
    tearDownClass = classmethod(security.SecurityApiTests.tearDownClass.__func__)
    request = security.SecurityApiTests.request
    sign_in = security.SecurityApiTests.sign_in

    def ok(self, method, path, body=None, status=200, headers=None):
        code, response_headers, payload = self.request(method, path, body, token=self.token, headers=headers)
        self.assertEqual(status, code, (method, path, payload))
        return response_headers, payload

    def start_server(self):
        type(self).process = subprocess.Popen(
            [str(security.BIN / "RhemAliceFood.Server.exe")], stdin=subprocess.PIPE,
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, encoding="utf-8",
            errors="replace", env=type(self).env)
        for _ in range(70):
            try:
                with type(self).opener.open(type(self).url + "/health", timeout=1) as response:
                    if response.status == 200:
                        return
            except (OSError, Exception):
                time.sleep(0.1)
        self.fail("servidor não subiu após a migração")

    def stop_server(self):
        process = type(self).process
        if process.poll() is not None:
            return
        try:
            process.communicate(input="\n", timeout=8)
        except subprocess.TimeoutExpired:
            process.kill()
            process.communicate()

    def downgrade_to_023(self):
        database = Path(type(self).directory.name)
        with fbdb.connect(database) as db:
            for statement in [
                "DROP TABLE order_tracking_tokens",
                "DROP TABLE public_panel_settings",
                "DROP INDEX ix_table_terminals_kind",
                "ALTER TABLE table_terminals DROP kind",
                "DROP TABLE production_events",
                "DROP TABLE production_items",
                "ALTER TABLE production_sectors DROP CONSTRAINT ck_production_sector_limits",
                "ALTER TABLE production_sectors DROP attention_minutes",
                "ALTER TABLE production_sectors DROP critical_minutes",
                "ALTER TABLE products DROP requires_preparation",
                "DELETE FROM role_permissions WHERE permission_code LIKE 'production.%'",
                "DELETE FROM permissions WHERE code LIKE 'production.%'",
                "DELETE FROM schema_migrations WHERE version >= 24",
            ]:
                db.execute(statement)
            versions = [row[0] for row in db.execute("SELECT version FROM schema_migrations ORDER BY version")]
        self.assertEqual(list(range(1, 24)), versions)

    def test_upgrade_keeps_commercial_data_and_reapplies_production(self):
        self.token = self.sign_in()
        suffix = uuid.uuid4().hex[:6]
        group = self.ok("POST", "/v1/economic-groups", {"name": "Upgrade " + suffix}, status=201)[1]
        company = self.ok("POST", "/v1/companies", {"name": "Empresa " + suffix,
                                                    "economic_group_id": group["id"]}, status=201)[1]
        unit = self.ok("POST", "/v1/establishments", {"name": "Filial", "company_id": company["id"]}, status=201)[1]
        cbase = f"/v1/companies/{company['id']}"
        ebase = f"/v1/establishments/{unit['id']}"
        measure = self.ok("POST", cbase + "/units", {"code": "UN", "description": "Unidade"}, status=201)[1]
        category = self.ok("POST", cbase + "/categories", {"name": "Cozinha"}, status=201)[1]
        product = self.ok("POST", cbase + "/products", {"code": "UPG", "description": "Prato preservado",
                                                        "category_id": category["id"], "unit_id": measure["id"]},
                          status=201)[1]
        self.ok("POST", ebase + "/prices", {"product_id": product["id"], "channel": "salon",
                                            "valid_from": "2020-01-01T00:00:00Z", "amount_cents": 1234}, status=201)
        menu = self.ok("POST", ebase + "/menus", {"name": "Salão", "channel": "salon"}, status=201)[1]
        self.ok("POST", ebase + "/menu-items", {"menu_id": menu["id"], "product_id": product["id"]}, status=201)
        sector = self.ok("POST", ebase + "/production-sectors", {"name": "Cozinha"}, status=201)[1]
        self.ok("POST", ebase + "/sector-categories", {"category_id": category["id"],
                                                       "production_sector_id": sector["id"]}, status=201)
        room = self.ok("POST", ebase + "/rooms", {"name": "Salão"}, status=201)[1]
        table = self.ok("POST", ebase + "/tables", {"room_id": room["id"], "identification": "U1"}, status=201)[1]
        legacy_table = self.ok("POST", ebase + "/tables", {"room_id": room["id"], "identification": "U2"},
                               status=201)[1]
        order = self.ok("POST", ebase + "/orders", {"channel": "salon", "table_id": table["id"]}, status=201)[1]
        order_path = f"{ebase}/orders/{order['id']}"
        self.ok("POST", order_path + "/items", {"product_id": product["id"], "quantity": 2}, status=201)
        self.ok("POST", order_path + "/send")
        # Fecha e recebe em dinheiro: o pagamento precisa sobreviver ao ciclo de migração.
        self.ok("POST", ebase + "/cash-sessions", {"opening_cents": 0}, status=201)
        order = self.ok("GET", order_path)[1]
        self.ok("POST", order_path + "/close", {}, headers={"If-Match": '"%d"' % order["version"]})
        methods = self.ok("GET", cbase + "/payment-methods?page_size=100")[1]["data"]
        cash = next(method for method in methods if method["code"] == "DIN")
        self.ok("POST", order_path + "/payments", {"payment_method_id": cash["id"],
                                                    "amount_cents": order["total_cents"],
                                                    "idempotency_key": uuid.uuid4().hex})
        before = self.ok("GET", order_path)[1]
        self.assertEqual("paid", before["status"])
        self.assertEqual(order["total_cents"], before["paid_cents"])
        self.assertEqual(2, next(item["quantity"] for item in before["items"] if item["kind"] == "product"))
        # Comanda ativa enviada antes da atualização: a projeção some no downgrade e não é
        # recriada retroativamente, mas o salão precisa sinalizá-la como legada.
        legacy_order = self.ok("POST", ebase + "/orders", {"channel": "salon", "table_id": legacy_table["id"]},
                               status=201)[1]
        legacy_path = f"{ebase}/orders/{legacy_order['id']}"
        self.ok("POST", legacy_path + "/items", {"product_id": product["id"], "quantity": 1}, status=201)
        self.ok("POST", legacy_path + "/send")

        self.stop_server()
        self.downgrade_to_023()
        self.start_server()
        self.token = self.sign_in()
        after = self.ok("GET", order_path)[1]
        self.assertEqual((before["paid_cents"], before["total_cents"], before["status"]),
                         (after["paid_cents"], after["total_cents"], after["status"]))
        self.assertEqual(2, next(item["quantity"] for item in after["items"] if item["kind"] == "product"))
        self.assertEqual([], self.ok("GET", ebase + "/production/board")[1]["data"])
        salon = self.ok("GET", ebase + "/salon/board")[1]["data"]
        legacy_row = next(row for row in salon if row["table_id"] == legacy_table["id"])
        self.assertTrue(legacy_row["legacy_without_production"])
        self.assertEqual(legacy_order["id"], legacy_row["order_id"])

        # A reaplicação criou as tabelas/colunas e um novo envio volta a gerar produção.
        new_order = self.ok("POST", ebase + "/orders", {"channel": "salon", "table_id": table["id"]},
                            status=201)[1]
        new_path = f"{ebase}/orders/{new_order['id']}"
        self.ok("POST", new_path + "/items", {"product_id": product["id"], "quantity": 1}, status=201)
        self.ok("POST", new_path + "/send")
        board = self.ok("GET", ebase + "/production/board")[1]["data"]
        self.assertEqual(1, len(board))
        self.assertEqual("waiting", board[0]["status"])
        self.assertIn("created", [event["event_type"] for event in
                                  self.ok("GET", ebase + f"/production/items/{board[0]['id']}/events")[1]["data"]])

        self.stop_server()
        self.start_server()
        self.token = self.sign_in()
        self.assertEqual(2, next(item["quantity"] for item in self.ok("GET", order_path)[1]["items"]
                                 if item["kind"] == "product"))
        self.assertEqual(1, len(self.ok("GET", ebase + "/production/board")[1]["data"]))


if __name__ == "__main__":
    unittest.main(verbosity=2)
