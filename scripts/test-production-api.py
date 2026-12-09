"""Produção/KDS contra a API real: setores, transições, cancelamento, permissões e histórico."""
import importlib.util
from pathlib import Path
import unittest
import uuid

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)


class ProductionApiTests(unittest.TestCase):
    setUpClass = classmethod(security.SecurityApiTests.setUpClass.__func__)
    tearDownClass = classmethod(security.SecurityApiTests.tearDownClass.__func__)
    request = security.SecurityApiTests.request
    sign_in = security.SecurityApiTests.sign_in

    def setUp(self):
        self.token = self.sign_in()

    def ok(self, method, path, body=None, status=200, headers=None, token=None):
        code, response_headers, payload = self.request(method, path, body, token=token or self.token, headers=headers)
        self.assertEqual(status, code, (method, path, payload))
        return response_headers, payload

    def fixture(self):
        suffix = uuid.uuid4().hex[:6]
        group = self.ok("POST", "/v1/economic-groups", {"name": "Produção " + suffix}, status=201)[1]
        company = self.ok("POST", "/v1/companies", {"name": "Empresa " + suffix,
                                                    "economic_group_id": group["id"]}, status=201)[1]
        unit = self.ok("POST", "/v1/establishments", {"name": "Filial", "company_id": company["id"]}, status=201)[1]
        cbase = f"/v1/companies/{company['id']}"
        ebase = f"/v1/establishments/{unit['id']}"
        measure = self.ok("POST", cbase + "/units", {"code": "UN", "description": "Unidade"}, status=201)[1]
        cats = {}
        products = {}
        for name, code, requires in (("Cozinha", "K", False), ("Bar", "B", False),
                                     ("Sem setor", "S", True), ("Direto", "D", False)):
            cat = self.ok("POST", cbase + "/categories", {"name": name}, status=201)[1]
            product = self.ok("POST", cbase + "/products", {"code": code, "description": name,
                                                            "category_id": cat["id"], "unit_id": measure["id"],
                                                            "requires_preparation": requires}, status=201)[1]
            self.ok("POST", ebase + "/prices", {"product_id": product["id"], "channel": "salon",
                                                "valid_from": "2020-01-01T00:00:00Z", "amount_cents": 1000}, status=201)
            cats[code] = cat["id"]
            products[code] = product["id"]
        menu = self.ok("POST", ebase + "/menus", {"name": "Salão", "channel": "salon"}, status=201)[1]
        for product_id in products.values():
            self.ok("POST", ebase + "/menu-items", {"menu_id": menu["id"], "product_id": product_id}, status=201)
        kitchen = self.ok("POST", ebase + "/production-sectors", {"name": "Cozinha"}, status=201)[1]
        bar = self.ok("POST", ebase + "/production-sectors", {"name": "Bar"}, status=201)[1]
        self.ok("POST", ebase + "/sector-categories", {"category_id": cats["K"], "production_sector_id": kitchen["id"]},
                status=201)
        self.ok("POST", ebase + "/sector-categories", {"category_id": cats["B"], "production_sector_id": bar["id"]},
                status=201)
        room = self.ok("POST", ebase + "/rooms", {"name": "Salão"}, status=201)[1]
        table = self.ok("POST", ebase + "/tables", {"room_id": room["id"], "identification": "P1"}, status=201)[1]
        return {"company": company, "unit": unit, "cbase": cbase, "ebase": ebase,
                "orders": ebase + "/orders", "products": products, "table": table["id"],
                "kitchen": kitchen["id"], "bar": bar["id"]}

    def order_with_items(self, fixture, codes):
        order = self.ok("POST", fixture["orders"], {"channel": "salon", "table_id": fixture["table"]}, status=201)[1]
        path = f"{fixture['orders']}/{order['id']}"
        for code in codes:
            self.ok("POST", path + "/items", {"product_id": fixture["products"][code], "quantity": 2}, status=201)
        self.ok("POST", path + "/send")
        board = self.ok("GET", fixture["ebase"] + "/production/board")[1]["data"]
        return order["id"], path, board

    def test_board_creation_sectors_missing_and_direct_delivery(self):
        fixture = self.fixture()
        order_id, _, board = self.order_with_items(fixture, ["K", "B", "S", "D"])
        self.assertEqual(4, len(board))
        by_product = {row["product_id"]: row for row in board}
        self.assertEqual(("waiting", "Cozinha"), (by_product[fixture["products"]["K"]]["status"],
                                                  by_product[fixture["products"]["K"]]["sector_name"]))
        self.assertEqual(("waiting", "Bar"), (by_product[fixture["products"]["B"]]["status"],
                                              by_product[fixture["products"]["B"]]["sector_name"]))
        self.assertTrue(by_product[fixture["products"]["S"]]["sector_missing"])
        self.assertEqual("waiting", by_product[fixture["products"]["S"]]["status"])
        self.assertTrue(by_product[fixture["products"]["D"]]["direct_delivery"])
        self.assertEqual("ready", by_product[fixture["products"]["D"]]["status"])
        for row in board:
            self.assertNotIn("total_cents", row)
            self.assertNotIn("customer_name", row)
        history = self.ok("GET", fixture["ebase"] + f"/production/items/{board[0]['id']}/events")[1]["data"]
        self.assertEqual(["created"], [event["event_type"] for event in history])
        self.assertEqual(order_id, board[0]["order_id"])

    def test_transitions_partial_delivery_history_and_concurrency(self):
        fixture = self.fixture()
        _, _, board = self.order_with_items(fixture, ["K"])
        item = board[0]
        path = fixture["ebase"] + f"/production/items/{item['id']}"
        started = self.ok("POST", path + "/start", headers={"If-Match": '"%d"' % item["version"]})[1]
        self.assertEqual("preparing", started["status"])
        # Repetição idempotente não cria uma segunda transição.
        self.assertEqual("preparing", self.ok("POST", path + "/start", headers={"If-Match": '"1"'})[1]["status"])
        ready = self.ok("POST", path + "/ready", headers={"If-Match": '"%d"' % started["version"]})[1]
        self.assertEqual("ready", ready["status"])
        partial = self.ok("POST", path + "/deliver", {"quantity": 1},
                          headers={"If-Match": '"%d"' % ready["version"]})[1]
        self.assertEqual(("partial", "ready", 1), (partial["delivery_status"], partial["status"],
                                                  partial["delivered_quantity"]))
        stale = self.ok("POST", path + "/deliver", {"quantity": 1},
                        headers={"If-Match": '"%d"' % ready["version"]}, status=412)[1]
        self.assertEqual("version_conflict", stale["error"])
        final = self.ok("POST", path + "/deliver", {"quantity": 1},
                        headers={"If-Match": '"%d"' % partial["version"]})[1]
        self.assertEqual(("delivered", "delivered", 2), (final["delivery_status"], final["status"],
                                                        final["delivered_quantity"]))
        self.assertNotIn(final["id"], [row["id"] for row in self.ok("GET", fixture["ebase"] + "/production/board")[1]["data"]])
        # Entregue não pode ser cancelado pelo KDS nem reverter o preparo.
        self.ok("POST", path + "/cancel-request", {"reason": "arrependimento"},
                headers={"If-Match": '"%d"' % final["version"]}, status=409)
        events = self.ok("GET", path + "/events")[1]["data"]
        self.assertEqual(["created", "started", "ready", "delivered", "delivered"],
                         [event["event_type"] for event in events])
        # Ações Web registram a sessão responsável; nenhum IP ou terminal fictício.
        self.assertTrue(all(event["terminal"].startswith("session:")
                            for event in events if event["event_type"] != "created"))

    def test_commercial_cancel_after_delivery_preserves_production_record(self):
        fixture = self.fixture()
        order_id, order_path, board = self.order_with_items(fixture, ["K"])
        item = board[0]
        path = fixture["ebase"] + f"/production/items/{item['id']}"
        started = self.ok("POST", path + "/start", headers={"If-Match": '"%d"' % item["version"]})[1]
        ready = self.ok("POST", path + "/ready", headers={"If-Match": '"%d"' % started["version"]})[1]
        self.ok("POST", path + "/deliver", {"quantity": 2},
                headers={"If-Match": '"%d"' % ready["version"]})
        # O fluxo comercial pode corrigir a comanda, mas não apaga nem reescreve a entrega.
        cancelled = self.ok("POST", order_path + f"/items/{item['order_item_id']}/cancel",
                            {"reason": "devolução registrada no comercial"})[1]
        self.assertEqual("cancelled", next(line["status"] for line in cancelled["items"]
                                           if line["id"] == item["order_item_id"]))
        events = self.ok("GET", path + "/events")[1]["data"]
        self.assertEqual(("commercial_cancelled", "delivered", "delivered"),
                         (events[-1]["event_type"], events[-1]["from_status"], events[-1]["to_status"]))
        self.assertNotIn(item["id"], [row["id"] for row in self.ok(
            "GET", fixture["ebase"] + "/production/board")[1]["data"]])

    def test_cancel_request_and_authorization_are_distinct(self):
        fixture = self.fixture()
        _, _, board = self.order_with_items(fixture, ["K"])
        item = board[0]
        path = fixture["ebase"] + f"/production/items/{item['id']}"
        suffix = uuid.uuid4().hex[:6]
        requester = self.ok("POST", "/v1/users", {"login": "prod.req." + suffix,
                                                  "display_name": "Requester", "password": security.PUBLIC_PASSWORD},
                            status=201)[1]
        role = self.ok("POST", "/v1/roles", {"name": "Req " + suffix, "scope_kind": "establishment",
                                             "company_id": fixture["company"]["id"],
                                             "permissions": ["production.read", "production.cancel.request"]},
                       status=201)[1]
        self.ok("POST", "/v1/role-bindings", {"user_id": requester["id"], "role_id": role["id"],
                                              "establishment_id": fixture["unit"]["id"]}, status=201)
        token = self.ok("POST", "/v1/sessions", {"login": "prod.req." + suffix,
                                                 "password": security.PUBLIC_PASSWORD}, status=201)[1]["token"]
        requested = self.ok("POST", path + "/cancel-request", {"reason": "cliente desistiu"},
                            headers={"If-Match": '"%d"' % item["version"]}, token=token)[1]
        self.assertEqual(("pending", "waiting"), (requested["cancel_request_status"], requested["status"]))
        # O mesmo usuário não tem autorização para efetivar.
        self.ok("POST", path + "/cancel-authorize", headers={"If-Match": '"%d"' % requested["version"]},
                token=token, status=403)
        authorized = self.ok("POST", path + "/cancel-authorize",
                             headers={"If-Match": '"%d"' % requested["version"]})[1]
        self.assertEqual(("cancelled", "authorized"), (authorized["status"], authorized["cancel_request_status"]))
        events = self.ok("GET", path + "/events")[1]["data"]
        self.assertEqual(["created", "cancel_requested", "cancel_authorized"],
                         [event["event_type"] for event in events])

    def test_salon_board_timeline_and_commercial_regularization(self):
        fixture = self.fixture()
        order_id, order_path, board = self.order_with_items(fixture, ["K"])
        item = board[0]
        path = fixture["ebase"] + f"/production/items/{item['id']}"
        started = self.ok("POST", path + "/start", headers={"If-Match": '"%d"' % item["version"]})[1]
        self.ok("POST", path + "/ready", headers={"If-Match": '"%d"' % started["version"]})
        salon = self.ok("GET", fixture["ebase"] + "/salon/board")[1]
        table = next(row for row in salon["data"] if row["table_id"] == fixture["table"])
        self.assertEqual(("occupied", 1), (table["occupancy"], table["ready_count"]))
        self.assertEqual(1, salon["summary"]["ready"])
        order = self.ok("GET", order_path)[1]
        timeline = self.ok("GET", order_path + "/timeline")[1]["data"]
        types = [entry["type"] for entry in timeline]
        self.assertIn("order_opened", types)
        self.assertIn("created", types)
        self.assertIn("ready", types)
        self.assertTrue(all(entry["occurred_at"] for entry in timeline))
        self.assertEqual(order["id"], order_id)

    def test_cancelled_production_requires_commercial_resolution(self):
        fixture = self.fixture()
        _, order_path, board = self.order_with_items(fixture, ["K"])
        item = board[0]
        path = fixture["ebase"] + f"/production/items/{item['id']}"
        requested = self.ok("POST", path + "/cancel-request", {"reason": "acabou o ingrediente"},
                            headers={"If-Match": '"%d"' % item["version"]})[1]
        self.ok("POST", path + "/cancel-authorize", headers={"If-Match": '"%d"' % requested["version"]})
        order = self.ok("GET", order_path)[1]
        self.assertEqual(1, order["commercial_pending_count"])
        self.ok("POST", order_path + "/close", {}, headers={"If-Match": '"%d"' % order["version"]}, status=409)
        resolved = self.ok("POST", order_path + f"/production-pending/{item['id']}/resolve",
                           {"decision": "keep_charge", "reason": "cortesia autorizada pela gerência"},
                           headers={"If-Match": '"%d"' % order["version"]})[1]
        self.assertEqual(0, resolved["commercial_pending_count"])
        timeline = self.ok("GET", order_path + "/timeline")[1]["data"]
        self.assertIn("commercial_kept", [entry["type"] for entry in timeline])
        closed = self.ok("POST", order_path + "/close", {}, headers={"If-Match": '"%d"' % resolved["version"]})[1]
        self.assertEqual("closing", closed["status"])

    def test_commercial_cancel_resolution_removes_charge(self):
        fixture = self.fixture()
        _, order_path, board = self.order_with_items(fixture, ["K"])
        item = board[0]
        path = fixture["ebase"] + f"/production/items/{item['id']}"
        requested = self.ok("POST", path + "/cancel-request", {"reason": "cliente desistiu"},
                            headers={"If-Match": '"%d"' % item["version"]})[1]
        self.ok("POST", path + "/cancel-authorize", headers={"If-Match": '"%d"' % requested["version"]})
        order = self.ok("GET", order_path)[1]
        resolved = self.ok("POST", order_path + f"/production-pending/{item['id']}/resolve",
                           {"decision": "cancel", "reason": "cliente desistiu no salão"},
                           headers={"If-Match": '"%d"' % order["version"]})[1]
        commercial = next(line for line in resolved["items"] if line["id"] == item["order_item_id"])
        self.assertEqual(("cancelled", 0), (commercial["status"], resolved["commercial_pending_count"]))
        self.assertEqual(0, resolved["total_cents"])
        events = self.ok("GET", path + "/events")[1]["data"]
        self.assertEqual("commercial_cancelled", events[-1]["event_type"])

    def test_commercial_cancel_resolution_after_item_already_cancelled(self):
        # Chamado #13: linha ja cancelada na comanda e pendencia ainda aberta nao pode dar 409.
        fixture = self.fixture()
        _, order_path, board = self.order_with_items(fixture, ["K"])
        item = board[0]
        path = fixture["ebase"] + f"/production/items/{item['id']}"
        requested = self.ok("POST", path + "/cancel-request", {"reason": "acabou o ingrediente"},
                            headers={"If-Match": '"%d"' % item["version"]})[1]
        self.ok("POST", path + "/cancel-authorize", headers={"If-Match": '"%d"' % requested["version"]})
        self.ok("POST", order_path + f"/items/{item['order_item_id']}/cancel", {"reason": "sem ingrediente"})
        order = self.ok("GET", order_path)[1]
        resolved = self.ok("POST", order_path + f"/production-pending/{item['id']}/resolve",
                           {"decision": "cancel", "reason": "regularizando linha ja cancelada"},
                           headers={"If-Match": '"%d"' % order["version"]})[1]
        self.assertEqual(0, resolved["commercial_pending_count"])

    def test_paid_order_stays_in_production_and_blocks_cancel(self):
        fixture = self.fixture()
        order_id, path, board = self.order_with_items(fixture, ["K"])
        item = board[0]
        self.ok("POST", fixture["ebase"] + "/cash-sessions", {"opening_cents": 0}, status=201)
        order = self.ok("GET", path)[1]
        self.ok("POST", path + "/close", {}, headers={"If-Match": '"%d"' % order["version"]})
        methods = self.ok("GET", fixture["cbase"] + "/payment-methods?page_size=100")[1]["data"]
        cash = next(method for method in methods if method["code"] == "DIN")
        self.ok("POST", path + "/payments", {"payment_method_id": cash["id"],
                                             "amount_cents": order["total_cents"],
                                             "idempotency_key": uuid.uuid4().hex})
        self.assertEqual("paid", self.ok("GET", path)[1]["status"])
        self.assertEqual([item["id"]], [row["id"] for row in self.ok(
            "GET", fixture["ebase"] + "/production/board")[1]["data"]])
        self.ok("POST", fixture["ebase"] + f"/production/items/{item['id']}/cancel-request",
                {"reason": "tentativa após pagamento"},
                headers={"If-Match": '"%d"' % item["version"]}, status=409)

    def test_permissions_and_print_failure_do_not_hide_production(self):
        fixture = self.fixture()
        _, _, board = self.order_with_items(fixture, ["K"])
        item = board[0]
        suffix = uuid.uuid4().hex[:6]
        user = self.ok("POST", "/v1/users", {"login": "no.prod." + suffix, "display_name": "Sem produção",
                                             "password": security.PUBLIC_PASSWORD}, status=201)[1]
        role = self.ok("POST", "/v1/roles", {"name": "Sem produção " + suffix, "scope_kind": "establishment",
                                             "company_id": fixture["company"]["id"],
                                             "permissions": ["orders.read"]}, status=201)[1]
        self.ok("POST", "/v1/role-bindings", {"user_id": user["id"], "role_id": role["id"],
                                              "establishment_id": fixture["unit"]["id"]}, status=201)
        token = self.ok("POST", "/v1/sessions", {"login": "no.prod." + suffix,
                                                 "password": security.PUBLIC_PASSWORD}, status=201)[1]["token"]
        self.ok("GET", fixture["ebase"] + "/production/board", token=token, status=403)
        jobs = self.ok("GET", fixture["ebase"] + f"/print-jobs?order_id={item['order_id']}")[1]["data"]
        for job in jobs:
            self.ok("POST", fixture["ebase"] + f"/print-jobs/{job['id']}/result",
                    {"status": "failed", "error": "impressora desligada"})
        self.assertIn(item["id"], [row["id"] for row in self.ok(
            "GET", fixture["ebase"] + "/production/board")[1]["data"]])

if __name__ == "__main__":
    unittest.main(verbosity=2)
