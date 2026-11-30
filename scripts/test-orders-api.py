"""Comandas (D9) contra a API real: abrir, lançar, enviar, cancelar, fechar, pagar.

Fixture: grupo/empresa/filial, ambiente e mesas, categoria/unidade/produtos, cardápio do salão e
preços vigentes. Banco temporário (mesmo servidor de test-security-api.py).
"""
import importlib.util
from pathlib import Path
import unittest
import uuid

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)


class OrdersApiTests(unittest.TestCase):
    setUpClass = classmethod(security.SecurityApiTests.setUpClass.__func__)
    tearDownClass = classmethod(security.SecurityApiTests.tearDownClass.__func__)
    request = security.SecurityApiTests.request
    sign_in = security.SecurityApiTests.sign_in

    def setUp(self):
        self.token = self.sign_in()

    def ok(self, method, path, body=None, status=200, headers=None):
        code, response_headers, payload = self.request(method, path, body, token=self.token, headers=headers)
        if code == 500 and status != 500:
            logs = "".join(p.read_text(encoding="utf-8", errors="replace")
                           for p in Path(self.directory.name).rglob("*.log"))
            payload = [line for line in logs.splitlines() if payload.get("request_id", "-") in line] or payload
        self.assertEqual(status, code, (method, path, payload))
        return response_headers, payload

    def fixture(self):
        suffix = uuid.uuid4().hex[:6]
        group = self.ok("POST", "/v1/economic-groups", {"name": "Pedidos " + suffix}, status=201)[1]
        company = self.ok("POST", "/v1/companies", {"name": "Empresa " + suffix, "economic_group_id": group["id"]},
                          status=201)[1]
        unit = self.ok("POST", "/v1/establishments", {"name": "Filial", "company_id": company["id"]}, status=201)[1]
        cbase, ebase = f"/v1/companies/{company['id']}", f"/v1/establishments/{unit['id']}"
        category = self.ok("POST", cbase + "/categories", {"name": "Pratos"}, status=201)[1]
        measure = self.ok("POST", cbase + "/units", {"code": "UN", "description": "Unidade"}, status=201)[1]
        products = {}
        for code, name, cents in [("P1", "Parmegiana", 4590), ("P2", "Refrigerante", 700), ("P3", "Sem preco", 0)]:
            product = self.ok("POST", cbase + "/products", {"code": code, "description": name,
                                                             "category_id": category["id"],
                                                             "unit_id": measure["id"]}, status=201)[1]
            products[code] = product["id"]
            if cents:
                self.ok("POST", ebase + "/prices", {"product_id": product["id"], "channel": "salon",
                                                     "valid_from": "2020-01-01T00:00:00Z",
                                                     "amount_cents": cents}, status=201)
        # Refrigerante isento da taxa de serviço.
        self.ok("POST", cbase + "/product-fiscal", {"product_id": products["P2"], "service_fee_exempt": True},
                status=201)
        menu = self.ok("POST", ebase + "/menus", {"name": "Salão", "channel": "salon"}, status=201)[1]
        for product in products.values():
            self.ok("POST", ebase + "/menu-items", {"menu_id": menu["id"], "product_id": product}, status=201)
        room = self.ok("POST", ebase + "/rooms", {"name": "Salão"}, status=201)[1]
        tables = [self.ok("POST", ebase + "/tables", {"room_id": room["id"], "identification": str(n)},
                          status=201)[1]["id"] for n in (1, 2)]
        return ebase + "/orders", products, tables

    def test_salon_order_full_cycle(self):
        orders, products, tables = self.fixture()
        order = self.ok("POST", orders, {"channel": "salon", "table_id": tables[0], "people": 2}, status=201)[1]
        self.assertEqual("open", order["status"])
        self.assertEqual(1000, order["service_fee_bps"])
        # CM-01: a mesa já tem comanda aberta.
        self.assertEqual("table_occupied",
                         self.ok("POST", orders, {"channel": "salon", "table_id": tables[0]}, status=409)[1]["error"])
        path = f"{orders}/{order['id']}"
        self.ok("POST", path + "/items", {"product_id": products["P1"], "quantity": 2}, status=201)
        self.ok("POST", path + "/items", {"product_id": products["P2"], "quantity": 3, "note": "gelado"}, status=201)
        self.assertEqual("product_without_price",
                         self.ok("POST", path + "/items", {"product_id": products["P3"]}, status=422)[1]["error"])
        order = self.ok("POST", path + "/send")[1]
        self.assertEqual({"sent"}, {i["status"] for i in order["items"]})
        self.assertEqual("nothing_to_send", self.ok("POST", path + "/send", status=409)[1]["error"])
        # Item enviado: cancelamento exige motivo.
        drink = [i for i in order["items"] if i["product_id"] == products["P2"]][0]
        self.ok("POST", f"{path}/items/{drink['id']}/cancel", {}, status=422)
        self.ok("POST", path + "/items", {"product_id": products["P2"], "quantity": 1}, status=201)
        order = self.ok("POST", f"{path}/items/{drink['id']}/cancel", {"reason": "cliente desistiu"})[1]
        # Subtotal: 2 x 45,90 + 1 x 7,00; taxa 10% só sobre o prato (refrigerante isento).
        self.assertEqual(9180 + 700, order["subtotal_cents"])
        self.assertEqual(918, order["service_fee_cents"])
        self.assertEqual(9180 + 700 + 918, order["total_cents"])
        # Transferência de mesa e fechamento exigem If-Match.
        self.ok("POST", path + "/transfer", {"table_id": tables[1]}, status=428)
        headers, order = self.ok("POST", path + "/transfer", {"table_id": tables[1]},
                                 headers={"If-Match": '"%d"' % order["version"]})
        self.assertEqual(tables[1], order["table_id"])
        self.ok("POST", path + "/close", {"discount_cents": 500}, status=422, headers={"If-Match": headers["ETag"]})
        self.ok("POST", path + "/close", {}, status=412, headers={"If-Match": '"1"'})
        order = self.ok("POST", path + "/close", {"discount_cents": 98, "discount_reason": "arredondamento",
                                                 "customer_document": "52998224725"},
                        headers={"If-Match": headers["ETag"]})[1]
        self.assertEqual("closing", order["status"])
        self.assertEqual(10700, order["total_cents"])
        self.ok("POST", path + "/items", {"product_id": products["P1"]}, status=409)
        # Pagamentos exigem o caixa aberto do operador (CX-01, ver test-cash-api.py).
        self.ok("POST", orders.rsplit("/orders", 1)[0] + "/cash-sessions", {"opening_cents": 0}, status=201)
        # Pagamentos: cartão não passa do saldo; dinheiro gera troco; mesma chave não duplica.
        self.assertEqual("amount_exceeds_balance", self.ok("POST", path + "/payments", {
            "method": "credit", "amount_cents": 20000, "idempotency_key": uuid.uuid4().hex}, status=422)[1]["error"])
        order = self.ok("POST", path + "/payments", {"method": "pix", "amount_cents": 5000,
                                                     "idempotency_key": "pix-" + uuid.uuid4().hex})[1]
        self.assertEqual(5700, order["balance_cents"])
        key = "cash-" + uuid.uuid4().hex
        order = self.ok("POST", path + "/payments", {"method": "cash", "amount_cents": 10000, "idempotency_key": key})[1]
        self.assertEqual("paid", order["status"])
        self.assertEqual(4300, order["change_cents"])
        again = self.ok("POST", path + "/payments", {"method": "cash", "amount_cents": 10000, "idempotency_key": key})[1]
        self.assertEqual(2, len(again["payments"]))
        # NFC-e desativada na filial: nenhuma nota.
        self.assertIsNone(again["fiscal"])
        listed = self.ok("GET", orders + "?status=paid")[1]["data"]
        self.assertEqual([order["id"]], [o["id"] for o in listed])
        # A mesa ficou livre.
        self.ok("POST", orders, {"channel": "salon", "table_id": tables[1]}, status=201)

    def test_counter_order_cancel_and_numbering(self):
        orders, products, _ = self.fixture()
        first = self.ok("POST", orders, {"channel": "counter"}, status=201)[1]
        second = self.ok("POST", orders, {"channel": "counter"}, status=201)[1]
        self.assertEqual(first["number"] + 1, second["number"])
        self.assertEqual(0, first["service_fee_bps"])
        self.ok("POST", orders, {"channel": "counter", "table_id": str(uuid.uuid4())}, status=422)
        path = f"{orders}/{first['id']}"
        order = self.ok("POST", path + "/items", {"product_id": products["P1"]}, status=201)[1]
        self.assertEqual("order_has_items", self.ok("POST", path + "/cancel", {"reason": "teste"}, status=409,
                                                    headers={"If-Match": '"%d"' % order["version"]})[1]["error"])
        order = self.ok("POST", f"{path}/items/{order['items'][0]['id']}/cancel", {})[1]
        order = self.ok("POST", path + "/cancel", {"reason": "cliente foi embora"},
                        headers={"If-Match": '"%d"' % order["version"]})[1]
        self.assertEqual("cancelled", order["status"])
        self.ok("GET", f"{orders}/{uuid.uuid4()}", status=404)


if __name__ == "__main__":
    unittest.main(verbosity=2)
