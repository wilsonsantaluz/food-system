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
        # Formas de pagamento pré-cadastradas na criação da empresa (Fase 2), por código.
        self.methods_path = cbase + "/payment-methods"
        listed = self.ok("GET", self.methods_path + "?page_size=100")[1]["data"]
        self.pm = {m["code"]: m["id"] for m in listed}
        return ebase + "/orders", products, tables

    def pay(self, path, code, amount, status=200, **extra):
        body = dict({"payment_method_id": self.pm[code], "amount_cents": amount,
                     "idempotency_key": uuid.uuid4().hex}, **extra)
        return self.ok("POST", path + "/payments", body, status=status)[1]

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
        self.assertEqual("amount_exceeds_balance", self.pay(path, "CRE", 20000, status=422)["error"])
        order = self.pay(path, "PIX", 5000, note="pix do Joao")
        self.assertEqual(5700, order["balance_cents"])
        self.assertEqual(("PIX", "17", "pix do Joao"), (order["payments"][0]["method_code"],
                         order["payments"][0]["fiscal_code"], order["payments"][0]["note"]))
        key = "cash-" + uuid.uuid4().hex
        body = {"payment_method_id": self.pm["DIN"], "amount_cents": 10000, "idempotency_key": key}
        order = self.ok("POST", path + "/payments", body)[1]
        self.assertEqual("paid", order["status"])
        self.assertEqual(4300, order["change_cents"])
        again = self.ok("POST", path + "/payments", body)[1]
        self.assertEqual(2, len(again["payments"]))
        # NFC-e desativada na filial: nenhuma nota.
        self.assertIsNone(again["fiscal"])
        listed = self.ok("GET", orders + "?status=paid")[1]["data"]
        self.assertEqual([order["id"]], [o["id"] for o in listed])
        # A mesa ficou livre.
        self.ok("POST", orders, {"channel": "salon", "table_id": tables[1]}, status=201)

    def test_active_table_channel_and_limit_filters(self):
        orders, _, tables = self.fixture()
        salon = self.ok("POST", orders, {"channel": "salon", "table_id": tables[0]}, status=201)[1]
        counter = self.ok("POST", orders, {"channel": "counter"}, status=201)[1]
        active = self.ok("GET", orders + "?status=active&limit=1")[1]
        self.assertEqual(1, len(active["data"]))
        self.assertIn(active["data"][0]["status"], {"open", "closing"})
        by_table = self.ok("GET", orders + f"?status=active&table_id={tables[0]}")[1]["data"]
        self.assertEqual([salon["id"]], [row["id"] for row in by_table])
        by_channel = self.ok("GET", orders + "?status=active&channel=counter")[1]["data"]
        self.assertIn(counter["id"], [row["id"] for row in by_channel])
        self.assertNotIn(salon["id"], [row["id"] for row in by_channel])
        self.assertEqual("invalid_field:limit", self.ok("GET", orders + "?limit=0", status=422)[1]["error"])
        self.assertEqual("invalid_field:table_id",
                         self.ok("GET", orders + "?table_id=not-a-uuid", status=422)[1]["error"])
        self.assertEqual("invalid_order_status", self.ok("GET", orders + "?status=unknown", status=422)[1]["error"])

    def test_item_quantity_is_a_single_transactional_operation(self):
        orders, products, tables = self.fixture()
        order = self.ok("POST", orders, {"channel": "salon", "table_id": tables[0]}, status=201)[1]
        path = f"{orders}/{order['id']}"
        order = self.ok("POST", path + "/items", {"product_id": products["P1"], "quantity": 2}, status=201)[1]
        item = [row for row in order["items"] if row["kind"] == "product"][0]
        self.assertEqual(2, item["quantity"])
        changed = self.ok("POST", f"{path}/items/{item['id']}/quantity", {"quantity": 3},
                          headers={"If-Match": '"%d"' % order["version"]})[1]
        updated = [row for row in changed["items"] if row["id"] == item["id"]][0]
        self.assertEqual(item["id"], updated["id"])
        self.assertEqual((3, 4590 * 3), (updated["quantity"], updated["total_cents"]))
        self.assertEqual(3, changed["version"])
        self.ok("POST", f"{path}/items/{item['id']}/quantity", {"quantity": 4},
                headers={"If-Match": '"1"'}, status=412)
        sent = self.ok("POST", path + "/send")[1]
        self.ok("POST", f"{path}/items/{item['id']}/quantity", {"quantity": 4},
                headers={"If-Match": '"%d"' % sent["version"]}, status=409)

    def test_payment_methods_rules(self):
        orders, products, _ = self.fixture()
        # Formas do Consumer: dinheiro com troco; inativas também vêm na lista.
        listed = {m["code"]: m for m in self.ok("GET", self.methods_path + "?page_size=100")[1]["data"]}
        self.assertEqual({"DIN", "PIX", "DEB", "CRE", "VR", "VA", "FIADO", "OUTROS", "CHQ", "TRF", "PRES", "SEMPAG"},
                         set(listed))
        self.assertEqual(("01", True, True), (listed["DIN"]["fiscal_code"], listed["DIN"]["allows_change"],
                                              listed["DIN"]["active"]))
        self.assertEqual(("05", True), (listed["FIADO"]["fiscal_code"], listed["FIADO"]["on_account"]))
        self.assertFalse(listed["CHQ"]["active"])
        # Uma única forma 01 (gaveta do caixa) por empresa; código único; tPag validado.
        self.ok("POST", self.methods_path, {"code": "DIN2", "description": "Dinheiro 2", "fiscal_code": "01"},
                status=409)
        self.ok("POST", self.methods_path, {"code": "din", "description": "Outro", "fiscal_code": "99"}, status=409)
        self.ok("POST", self.methods_path, {"code": "X", "description": "X", "fiscal_code": "07"}, status=422)
        self.ok("POST", self.methods_path, {"code": "X", "description": "X", "fiscal_code": "99",
                                            "on_account": True, "allows_change": True}, status=422)
        voucher = self.ok("POST", self.methods_path, {"code": "TICKET", "description": "Ticket com NSU",
                                                      "fiscal_code": "11", "requires_reference": True},
                          status=201)[1]
        self.pm["TICKET"] = voucher["id"]

        self.ok("POST", orders.rsplit("/orders", 1)[0] + "/cash-sessions", {"opening_cents": 0}, status=201)
        order = self.ok("POST", orders, {"channel": "counter"}, status=201)[1]
        path = f"{orders}/{order['id']}"
        self.ok("POST", path + "/items", {"product_id": products["P1"]}, status=201)
        self.ok("POST", path + "/close", {}, headers={"If-Match": '"2"'})
        self.assertEqual("invalid_reference:payment_method_id", self.ok("POST", path + "/payments", {
            "payment_method_id": str(uuid.uuid4()), "amount_cents": 100,
            "idempotency_key": uuid.uuid4().hex}, status=422)[1]["error"])
        self.ok("POST", path + "/payments", {"method": "cash", "amount_cents": 100,
                                             "idempotency_key": uuid.uuid4().hex}, status=400)
        self.assertEqual("payment_method_inactive", self.pay(path, "CHQ", 100, reference="123", status=422)["error"])
        self.assertEqual("required_field:reference", self.pay(path, "TICKET", 100, status=422)["error"])
        # Fiado sem cliente (a venda no fiado está em test-customers-api.py).
        self.assertEqual("customer_required", self.pay(path, "FIADO", 100, status=422)["error"])
        self.assertEqual("invalid_field:note", self.pay(path, "PIX", 100, note="x" * 141, status=422)["error"])
        order = self.pay(path, "TICKET", 590, reference="NSU 998877")
        self.assertEqual(("TICKET", "11", "NSU 998877"), (order["payments"][0]["method_code"],
                         order["payments"][0]["fiscal_code"], order["payments"][0]["reference"]))
        # Forma de outra empresa não serve (a fixture nova troca self.pm pelas formas da outra).
        self.fixture()
        self.assertEqual("invalid_reference:payment_method_id",
                         self.pay(path, "PIX", 100, status=422)["error"])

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
