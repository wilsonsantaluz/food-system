"""Ensaio de atualização 023 -> 028 sobre banco populado e descartável, com backup anterior.

Cria dados comerciais reais, remove apenas as estruturas das migrações 024/025/026 e seus registros
de histórico, reinicia o servidor e confere que o mecanismo reaplica tudo sem perder empresas,
produtos, comandas, pagamentos e permissões anteriores. Também reinicia uma segunda vez para
provar que a reexecução é segura.
"""
import importlib.util
from pathlib import Path
import shutil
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
        try:
            _, error = type(self).process.communicate(input="\n", timeout=5)
        except Exception:
            type(self).process.kill()
            _, error = type(self).process.communicate()
        self.fail("servidor não subiu após a migração: " + (error or "")[-1500:])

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
                "ALTER TABLE print_jobs DROP tracking_token_protected",
                "DROP INDEX ix_terminal_credentials_expiry",
                "ALTER TABLE table_terminal_credentials DROP expires_at",
                "DELETE FROM role_permissions WHERE permission_code LIKE 'tracking.%'",
                "DELETE FROM permissions WHERE code LIKE 'tracking.%'",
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
        role = self.ok("POST", "/v1/roles", {"name": "Upgrade " + suffix, "scope_kind": "establishment",
                                             "company_id": company["id"], "permissions": ["orders.read"]},
                       status=201)[1]
        user = self.ok("POST", "/v1/users", {"login": "upgrade." + suffix,
                                             "display_name": "Usuário upgrade",
                                             "password": security.PUBLIC_PASSWORD}, status=201)[1]
        self.ok("POST", "/v1/role-bindings", {"user_id": user["id"], "role_id": role["id"],
                                              "establishment_id": unit["id"]}, status=201)
        terminal = self.ok("POST", ebase + "/table-terminals", {"name": "Terminal upgrade"}, status=201)[1]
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
        # Backup explícito antes da atualização: o arquivo copiado abre e mantém a empresa.
        database = next(path for path in Path(self.directory.name).glob("*") if path.suffix.lower() == ".fdb")
        backup = Path(self.directory.name) / "backup-before-update.fdb"
        shutil.copy2(database, backup)
        with fbdb.connect(backup) as copy:
            self.assertEqual(1, copy.execute("SELECT COUNT(*) FROM companies WHERE id=?", [company["id"]]).fetchone()[0])
        self.downgrade_to_023()
        self.start_server()
        self.token = self.sign_in()
        after = self.ok("GET", order_path)[1]
        self.assertEqual((before["paid_cents"], before["total_cents"], before["status"]),
                         (after["paid_cents"], after["total_cents"], after["status"]))
        self.assertEqual(2, next(item["quantity"] for item in after["items"] if item["kind"] == "product"))
        # Usuário, perfil e terminal pareado continuam existindo após o upgrade.
        self.assertEqual("Usuário upgrade", self.ok("GET", f"/v1/users/{user['id']}")[1]["display_name"])
        self.assertEqual("Upgrade " + suffix, self.ok("GET", f"/v1/roles/{role['id']}")[1]["name"])
        self.assertEqual("Terminal upgrade", self.ok("GET", f"{ebase}/table-terminals/{terminal['id']}")[1]["name"])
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

    def test_existing_display_credential_gets_absolute_expiry_on_028(self):
        self.token = self.sign_in()
        suffix = uuid.uuid4().hex[:6]
        group = self.ok("POST", "/v1/economic-groups", {"name": "Display " + suffix}, status=201)[1]
        company = self.ok("POST", "/v1/companies", {"name": "Empresa " + suffix,
                                                    "economic_group_id": group["id"]}, status=201)[1]
        unit = self.ok("POST", "/v1/establishments", {"name": "Filial", "company_id": company["id"]}, status=201)[1]
        ebase = f"/v1/establishments/{unit['id']}"
        display = self.ok("POST", ebase + "/table-terminals", {"name": "TV " + suffix, "kind": "display"},
                          status=201)[1]
        code = self.ok("POST", f"{ebase}/table-terminals/{display['id']}/pairing-code", status=201)[1]
        status, _, panel = self.request("POST", "/v1/public/panel/pairing", {"code": code["code"]},
                                        headers={"X-RhemAlice-Panel": "1"})
        self.assertEqual(201, status, panel)
        self.stop_server()
        with fbdb.connect(Path(self.directory.name)) as db:
            db.execute("DROP INDEX ix_terminal_credentials_expiry")
            db.execute("ALTER TABLE table_terminal_credentials DROP expires_at")
            db.execute("ALTER TABLE print_jobs DROP tracking_token_protected")
            db.execute("DELETE FROM role_permissions WHERE permission_code LIKE 'tracking.%'")
            db.execute("DELETE FROM permissions WHERE code LIKE 'tracking.%'")
            db.execute("DELETE FROM schema_migrations WHERE version=28")
        self.start_server()
        self.token = self.sign_in()
        self.assertEqual("paired", self.ok("GET", f"{ebase}/table-terminals/{display['id']}")[1]["status"])
        with fbdb.connect(Path(self.directory.name)) as db:
            expires = db.execute("SELECT expires_at FROM table_terminal_credentials "
                                 "WHERE terminal_id=? AND revoked_at IS NULL", [display["id"]]).fetchone()[0]
        self.assertTrue(expires and expires > "2026-12-04", expires)


if __name__ == "__main__":
    unittest.main(verbosity=2)
