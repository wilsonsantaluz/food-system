"""Rachar conta e senha (Fase 7) contra a API real: divisão em partes iguais (FC-05), pagamento por
item ("conferir e rachar") sem quitar o mesmo item duas vezes, senha automática no balcão e na
retirada, editável, e impressa na comanda.

Reaproveita as fixtures de test-orders-api.py e test-cash-api.py num banco temporário. Nunca usa
o banco real.
"""
import importlib.util
from pathlib import Path
import unittest

_spec = importlib.util.spec_from_file_location("test_cash_api", Path(__file__).with_name("test-cash-api.py"))
cash_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cash_api)


class SplitApiTests(unittest.TestCase):
    setUpClass = classmethod(cash_api.CashApiTests.setUpClass.__func__)
    tearDownClass = classmethod(cash_api.CashApiTests.tearDownClass.__func__)
    request = cash_api.CashApiTests.request
    sign_in = cash_api.CashApiTests.sign_in
    setUp = cash_api.CashApiTests.setUp
    ok = cash_api.CashApiTests.ok
    fixture = cash_api.CashApiTests.fixture
    pay = cash_api.CashApiTests.pay

    def test_equal_split_and_pay_by_item(self):
        orders, products, tables = self.fixture()
        ebase = orders.rsplit("/orders", 1)[0]
        order = self.ok("POST", orders, {"channel": "salon", "table_id": tables[0]}, status=201)[1]
        self.assertIsNone(order["call_number"])  # salão não tem senha automática
        path = orders + "/" + order["id"]
        self.ok("POST", path + "/items", {"product_id": products["P1"], "quantity": 2}, status=201)
        order = self.ok("POST", path + "/items", {"product_id": products["P2"]}, status=201)[1]
        dish = next(i for i in order["items"] if i["product_id"] == products["P1"])
        soda = next(i for i in order["items"] if i["product_id"] == products["P2"])
        order = self.ok("POST", path + "/close", {}, headers={"If-Match": '"%d"' % order["version"]})[1]
        # Subtotal 98,80; taxa 10% só sobre os pratos (refrigerante isento) = 9,18; total 107,98.
        self.assertEqual(10798, order["total_cents"])

        # FC-05: três partes iguais, os centavos que sobram vão para a primeira.
        split = self.ok("POST", path + "/split", {"parts": 3})[1]
        self.assertEqual([3600, 3599, 3599], split["total_parts"])
        self.assertEqual(split["total_parts"], split["balance_parts"])
        self.assertEqual(10798, sum(split["total_parts"]))
        for parts in (100, -1):
            self.assertEqual("invalid_field:parts", self.ok("POST", path + "/split", {"parts": parts},
                                                             status=422)[1]["error"])

        # Conferir e rachar: um prato = 45,90 * 107,98 / 98,80 = 50,16 (taxa e desconto rateados).
        split = self.ok("POST", path + "/split", {"items": [{"item_id": dish["id"], "quantity": 1}]})[1]
        self.assertEqual((4590, 5016), (split["items_cents"], split["suggested_cents"]))
        self.assertEqual([{"item_id": dish["id"], "quantity": 1, "amount_cents": 5016}], split["items"])
        for items, error in [([{"item_id": "00000000-0000-4000-8000-000000000001"}], "invalid_reference:items"),
                             ([{"item_id": dish["id"]}, {"item_id": dish["id"]}], "invalid_field:items"),
                             ([{"item_id": dish["id"], "quantity": 3}], "invalid_field:items"),
                             ([{"item_id": dish["id"], "quantity": 0}], "invalid_field:items")]:
            self.assertEqual(error, self.ok("POST", path + "/split", {"items": items}, status=422)[1]["error"])

        self.ok("POST", ebase + "/cash-sessions", {"opening_cents": 0}, status=201)
        order = self.pay(path, "PIX", 5016, items=[{"item_id": dish["id"], "quantity": 1}])
        self.assertEqual(1, next(i for i in order["items"] if i["id"] == dish["id"])["paid_quantity"])
        self.assertEqual([{"item_id": dish["id"], "quantity": 1, "amount_cents": 5016}],
                         order["payments"][0]["items"])
        # O mesmo prato não pode ser quitado duas vezes.
        self.assertEqual("item_already_paid",
                         self.pay(path, "PIX", 100, status=409, items=[{"item_id": dish["id"], "quantity": 2}])[
                             "error"])
        # Restante: o outro prato e o refrigerante, com a sugestão limitada ao que falta pagar.
        rest = [{"item_id": dish["id"], "quantity": 1}, {"item_id": soda["id"]}]
        split = self.ok("POST", path + "/split", {"items": rest, "parts": 2})[1]
        self.assertEqual(5782, split["balance_cents"])
        self.assertEqual(5782, split["suggested_cents"])
        self.assertEqual([2891, 2891], split["balance_parts"])
        order = self.pay(path, "DIN", 6000, items=rest)
        self.assertEqual(("paid", 218), (order["status"], order["change_cents"]))
        self.assertTrue(all(i["paid_quantity"] == i["quantity"] for i in order["items"] if i["kind"] == "product"))

    def test_call_number(self):
        orders, products, tables = self.fixture()
        first = self.ok("POST", orders, {"channel": "counter"}, status=201)[1]
        second = self.ok("POST", orders, {"channel": "pickup"}, status=201)[1]
        salon = self.ok("POST", orders, {"channel": "salon", "table_id": tables[0]}, status=201)[1]
        given = self.ok("POST", orders, {"channel": "counter", "call_number": "P12"}, status=201)[1]
        self.assertEqual(("1", "2", None, "P12"), (first["call_number"], second["call_number"],
                                                  salon["call_number"], given["call_number"]))
        # A próxima senha automática continua a sequência do dia (a informada não consome número).
        self.assertEqual("3", self.ok("POST", orders, {"channel": "counter"}, status=201)[1]["call_number"])
        path = orders + "/" + salon["id"]
        changed = self.ok("POST", path + "/details", {"call_number": " 7 "},
                          headers={"If-Match": '"%d"' % salon["version"]})[1]
        self.assertEqual("7", changed["call_number"])
        self.assertEqual("invalid_field:call_number",
                         self.ok("POST", path + "/details", {"call_number": "12345678901"},
                                 headers={"If-Match": '"%d"' % changed["version"]}, status=422)[1]["error"])
        self.ok("POST", path + "/items", {"product_id": products["P1"]}, status=201)
        bill = self.ok("POST", path + "/print", {"kind": "bill"}, status=201)[1]["data"][0]
        self.assertIn("SENHA 7", bill["content"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
