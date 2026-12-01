"""Caixa (CX-01..04) contra a API real: abrir, suprir, sangrar, receber, fechamento cego.

Reaproveita a fixture de test-orders-api.py (empresa, cardápio, preços e mesas) num banco
temporário. Nunca usa o banco real.
"""
import datetime
import importlib.util
from pathlib import Path
import unittest
import uuid

_spec = importlib.util.spec_from_file_location("test_orders_api", Path(__file__).with_name("test-orders-api.py"))
orders_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(orders_api)

MEMBER_PASSWORD = "RhemAliceFood public member fixture 2026!"


class CashApiTests(unittest.TestCase):
    setUpClass = classmethod(orders_api.OrdersApiTests.setUpClass.__func__)
    tearDownClass = classmethod(orders_api.OrdersApiTests.tearDownClass.__func__)
    request = orders_api.OrdersApiTests.request
    sign_in = orders_api.OrdersApiTests.sign_in
    setUp = orders_api.OrdersApiTests.setUp
    ok = orders_api.OrdersApiTests.ok
    fixture = orders_api.OrdersApiTests.fixture
    pay = orders_api.OrdersApiTests.pay

    def total(self, code, expected, counted):
        return {"payment_method_id": self.pm[code], "method_code": code, "expected_cents": expected,
                "counted_cents": counted, "difference_cents": counted - expected}

    def counted(self, *pairs):
        return {"counted": [{"payment_method_id": self.pm[code], "amount_cents": amount} for code, amount in pairs]}

    def as_user(self, token, method, path, body=None, status=200, headers=None):
        saved = self.token
        self.token = token
        try:
            return self.ok(method, path, body, status=status, headers=headers)
        finally:
            self.token = saved

    def counter_order(self, orders, product):
        order = self.ok("POST", orders, {"channel": "counter"}, status=201)[1]
        path = f"{orders}/{order['id']}"
        self.ok("POST", path + "/items", {"product_id": product}, status=201)
        order = self.ok("POST", path + "/close", {}, headers={"If-Match": '"%d"' % (order["version"] + 1)})[1]
        self.assertEqual("closing", order["status"])
        return path, order

    def member(self, establishment, permissions):
        company = self.ok("GET", "/v1/establishments/" + establishment)[1]["company_id"]
        login = "public.cash." + uuid.uuid4().hex[:8]
        user = self.ok("POST", "/v1/users", {"login": login, "display_name": "Operador " + login[-4:],
                                             "password": MEMBER_PASSWORD}, status=201)[1]
        role = self.ok("POST", "/v1/roles", {"name": "Caixa " + uuid.uuid4().hex[:6], "scope_kind": "establishment",
                                             "company_id": company, "permissions": permissions}, status=201)[1]
        self.ok("POST", "/v1/role-bindings", {"user_id": user["id"], "role_id": role["id"],
                                              "establishment_id": establishment}, status=201)
        status, _, session = self.request("POST", "/v1/sessions", {"login": login, "password": MEMBER_PASSWORD})
        self.assertEqual(201, status)
        return user, session["token"]

    def test_cash_cycle_with_blind_close(self):
        orders, products, _ = self.fixture()
        ebase = orders.rsplit("/orders", 1)[0]
        cash = ebase + "/cash-sessions"
        self.ok("GET", cash + "/current", status=404)
        # CX-01: sem caixa aberto não há recebimento.
        path, order = self.counter_order(orders, products["P1"])
        self.assertEqual("cash_not_open", self.pay(path, "PIX", 1000, status=409)["error"])

        self.ok("POST", cash, {"opening_cents": -1}, status=422)
        self.ok("POST", cash, {}, status=422)
        headers, session = self.ok("POST", cash, {"opening_cents": 10000, "note": "fundo de troco"}, status=201)
        self.assertEqual("open", session["status"])
        self.assertEqual(10000, session["opening_cents"])
        # Como no Consumer: o caixa aberto já mostra o esperado (só o saldo inicial, por enquanto).
        self.assertEqual(10000, session["expected_cents"])
        self.assertEqual([(self.pm["DIN"], 10000, None)],
                         [(t["payment_method_id"], t["expected_cents"], t["counted_cents"]) for t in session["totals"]])
        self.assertEqual('"1"', headers["ETag"])
        # CX-04: um caixa aberto por operador e filial.
        self.assertEqual("cash_already_open", self.ok("POST", cash, {"opening_cents": 0}, status=409)[1]["error"])

        # CX-02: suprimento e sangria com motivo; outros tipos não entram por esta rota.
        spath = f"{cash}/{session['id']}"
        self.ok("POST", spath + "/movements", {"kind": "supply", "amount_cents": 5000, "reason": "reforço"}, status=201)
        self.assertEqual("required_field:reason", self.ok("POST", spath + "/movements", {
            "kind": "withdrawal", "amount_cents": 3000}, status=422)[1]["error"])
        self.ok("POST", spath + "/movements", {"kind": "payment", "amount_cents": 1, "reason": "xxx"}, status=422)
        self.ok("POST", spath + "/movements", {"kind": "withdrawal", "amount_cents": 0, "reason": "xxx"}, status=422)
        session = self.ok("POST", spath + "/movements", {"kind": "withdrawal", "amount_cents": 3000,
                                                         "reason": "sangria"}, status=201)[1]
        self.assertEqual(3, session["version"])

        # Recebimentos: Pix 10,00 e dinheiro 50,00 sobre saldo de 35,90 (troco 14,10).
        self.pay(path, "PIX", 1000)
        order = self.pay(path, "DIN", 5000)
        self.assertEqual("paid", order["status"])
        self.assertEqual(1410, order["change_cents"])
        self.assertEqual({session["id"]}, {p["cash_session_id"] for p in order["payments"]})

        # Caixa aberto: todos os movimentos (recebimentos com o número do pedido) e o esperado.
        current = self.ok("GET", cash + "/current")[1]
        self.assertEqual(session["id"], current["id"])
        self.assertEqual(["supply", "withdrawal", "payment", "payment", "change"],
                         [m["kind"] for m in current["movements"]])
        self.assertEqual(order["number"], current["movements"][2]["order_number"])
        self.assertEqual(16590, current["expected_cents"])
        self.assertIsNone(current["difference_cents"])

        counted = self.counted(("DIN", 15500), ("PIX", 1000))
        self.ok("POST", spath + "/close", counted, status=428)
        self.ok("POST", spath + "/close", counted, status=412, headers={"If-Match": '"1"'})
        self.ok("POST", spath + "/close", {"counted": [{"method": "cash", "amount_cents": 1}]}, status=400,
                headers={"If-Match": '"3"'})
        self.ok("POST", spath + "/close", {"counted": [{"payment_method_id": str(uuid.uuid4()), "amount_cents": 1}]},
                status=422, headers={"If-Match": '"3"'})
        self.ok("POST", spath + "/close", self.counted(("DIN", 1), ("DIN", 2)), status=422,
                headers={"If-Match": '"3"'})
        headers, closed = self.ok("POST", spath + "/close", dict(counted, note="faltou troco"),
                                  headers={"If-Match": '"3"'})
        # Dinheiro esperado: 100,00 + 50,00 - 30,00 + 50,00 - 14,10 = 155,90.
        self.assertEqual("closed", closed["status"])
        self.assertEqual([self.total("DIN", 15590, 15500), self.total("PIX", 1000, 1000)],
                         [{k: v for k, v in t.items() if k != "method_description"} for t in closed["totals"]])
        self.assertEqual("Dinheiro", closed["totals"][0]["method_description"])
        self.assertEqual((16590, 16500, -90),
                         (closed["expected_cents"], closed["counted_cents"], closed["difference_cents"]))
        self.assertEqual(["supply", "withdrawal", "payment", "payment", "change"],
                         [m["kind"] for m in closed["movements"]])
        self.assertEqual("faltou troco", closed["closing_note"])

        # Caixa fechado não aceita movimento nem novo fechamento; o operador pode abrir outro.
        self.assertEqual("cash_closed", self.ok("POST", spath + "/movements", {
            "kind": "supply", "amount_cents": 100, "reason": "tarde"}, status=409)[1]["error"])
        self.ok("POST", spath + "/close", counted, status=409, headers={"If-Match": headers["ETag"]})
        self.ok("GET", cash + "/current", status=404)
        listed = self.ok("GET", cash + "?date=" + datetime.date.today().isoformat())[1]["data"]
        self.assertEqual([session["id"]], [s["id"] for s in listed])
        self.assertEqual(-90, listed[0]["difference_cents"])
        self.ok("GET", cash + "?date=2026-13-01", status=422)
        self.assertEqual([], self.ok("GET", cash + "?date=2020-01-01")[1]["data"])
        self.ok("POST", cash, {"opening_cents": 0}, status=201)

    def test_operator_sees_only_own_cash_and_manager_closes_any(self):
        orders, products, _ = self.fixture()
        ebase = orders.rsplit("/orders", 1)[0]
        establishment = ebase.rsplit("/", 1)[1]
        cash = ebase + "/cash-sessions"
        user, operator = self.member(establishment, ["cash.operate", "orders.read", "orders.write",
                                                     "orders.close", "payments.write"])
        mine = self.as_user(operator, "POST", cash, {"opening_cents": 2000}, status=201)[1]
        self.assertEqual(user["id"], mine["operator_id"])
        # CX-04: vários caixas na mesma filial, um por operador.
        admin = self.ok("POST", cash, {"opening_cents": 0}, status=201)[1]
        self.assertNotEqual(mine["id"], admin["id"])
        # O operador recebe no próprio caixa.
        path, _ = self.counter_order(orders, products["P2"])
        paid = self.as_user(operator, "POST", path + "/payments", {"payment_method_id": self.pm["DEB"],
                                                                   "amount_cents": 700,
                                                                   "idempotency_key": uuid.uuid4().hex})[1]
        self.assertEqual(mine["id"], paid["payments"][0]["cash_session_id"])
        # Sem cash.manage: não lista os caixas do dia nem mexe no caixa de outro operador.
        self.as_user(operator, "GET", cash, status=403)
        self.as_user(operator, "GET", f"{cash}/{admin['id']}", status=403)
        self.as_user(operator, "POST", f"{cash}/{admin['id']}/movements",
                     {"kind": "supply", "amount_cents": 100, "reason": "teste"}, status=403)
        # A gerência (cash.manage) fecha o caixa esquecido do operador.
        spath = f"{cash}/{mine['id']}"
        self.ok("POST", spath + "/movements", {"kind": "withdrawal", "amount_cents": 500, "reason": "recolhimento"},
                status=201)
        closed = self.ok("POST", spath + "/close", self.counted(("DIN", 1500)), headers={"If-Match": '"2"'})[1]
        self.assertEqual([self.total("DIN", 1500, 1500), self.total("DEB", 700, 0)],
                         [{k: v for k, v in t.items() if k != "method_description"} for t in closed["totals"]])
        self.as_user(operator, "GET", cash + "/current", status=404)
        self.assertEqual(2, len(self.ok("GET", cash)[1]["data"]))


if __name__ == "__main__":
    unittest.main(verbosity=2)
