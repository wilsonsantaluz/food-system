"""Composição e tamanhos do produto (migração 050) contra a API real, em banco temporário.

Tamanhos por produto com preço próprio por filial/canal/vigência (prices.size_id): sem sobreposição
no mesmo tamanho, tamanho do produto certo, "a partir de" no cardápio do tablet, tamanho obrigatório
no pedido do funcionário e no envio do tablet, preço congelado do tamanho e tamanho sem preço vigente
fora do cardápio. Nunca usa o banco real.
"""
import importlib.util
from pathlib import Path
import unittest
import uuid

_spec = importlib.util.spec_from_file_location("tablet_orders_api", Path(__file__).with_name("test-tablet-orders-api.py"))
orders = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(orders)


class _Shared:
    cls = orders.TabletOrdersApiTests


class ProductSizesApiTests(unittest.TestCase):
    for _name in ("request", "sign_in", "ok", "tablet", "tablet_raw", "fixture", "terminal", "code", "pair",
                  "identity", "db", "setUp", "catalog", "setup_table", "employee", "attend", "open_order", "order",
                  "attendance", "submit"):
        locals()[_name] = getattr(_Shared.cls, _name)
    del _name

    @classmethod
    def setUpClass(cls):
        _Shared.cls.setUpClass.__func__(cls)

    @classmethod
    def tearDownClass(cls):
        _Shared.cls.tearDownClass.__func__(cls)

    @classmethod
    def stop_server(cls):
        _Shared.cls.stop_server.__func__(cls)

    @classmethod
    def start_server(cls):
        _Shared.cls.start_server.__func__(cls)

    def pizza(self, unit, sizes=(("Pequena", 3000), ("Grande", 5000), ("Média", 4000))):
        """Produto com composição, tamanhos e preços vigentes, no cardápio do salão."""
        cbase = "/v1/companies/" + unit["company"]["id"]
        category = self.ok("GET", cbase + "/categories")[1]["data"][0]
        unit_row = self.ok("GET", cbase + "/units")[1]["data"][0]
        product = self.ok("POST", cbase + "/products", {
            "code": "PZ" + uuid.uuid4().hex[:6].upper(), "description": "Pizza Tamanhos", "category_id": category["id"],
            "unit_id": unit_row["id"], "composition": "Molho, mussarela e orégano"}, status=201)[1]
        self.assertEqual("Molho, mussarela e orégano", product["composition"])
        made = {}
        for position, (name, cents) in enumerate(sizes, 1):
            size = self.ok("POST", cbase + "/product-sizes", {"product_id": product["id"], "name": name,
                                                              "code": name[:1].upper(), "position": position},
                           status=201)[1]
            made[name] = size["id"]
            self.ok("POST", unit["base"] + "/prices", {"product_id": product["id"], "size_id": size["id"],
                                                       "channel": "salon", "valid_from": "2020-01-01T00:00:00Z",
                                                       "amount_cents": cents}, status=201)
        menu = [m for m in self.ok("GET", unit["base"] + "/menus")[1]["data"] if m["channel"] == "salon"][0]
        self.ok("POST", unit["base"] + "/menu-items", {"menu_id": menu["id"], "product_id": product["id"],
                                                        "position": 9}, status=201)
        return cbase, product["id"], made

    def test_sizes_prices_menu_and_orders(self):
        units, unit, self.products, o, _, secret = self.setup_table()
        cbase, pizza, sizes = self.pizza(unit)
        # Tamanho repetido no mesmo produto (sem diferenciar caixa) é recusado.
        self.ok("POST", cbase + "/product-sizes", {"product_id": pizza, "name": "grande"}, status=409)
        # Preço do mesmo tamanho não pode sobrepor; outro tamanho é independente.
        code = self.ok("POST", unit["base"] + "/prices", {
            "product_id": pizza, "size_id": sizes["Grande"], "channel": "salon",
            "valid_from": "2021-01-01T00:00:00Z", "amount_cents": 5500}, status=409)[1]
        self.assertEqual("price_overlap", code["error"])
        # Tamanho de outro produto não vale.
        other = self.products["SUCO"]
        mismatch = self.ok("POST", unit["base"] + "/prices", {
            "product_id": other, "size_id": sizes["Grande"], "channel": "delivery",
            "valid_from": "2020-01-01T00:00:00Z", "amount_cents": 100}, status=409)[1]
        self.assertEqual("price_size_mismatch", mismatch["error"])
        # Cardápio do tablet: composição, "a partir de" (menor preço) e tamanhos na ordem.
        order = self.open_order(unit)
        self.attend(secret, unit)
        menu = self.tablet("GET", "/v1/tablet/menu", cookie=secret)[2]
        item = next(i for i in menu["items"] if i["product_id"] == pizza)
        self.assertEqual("Molho, mussarela e orégano", item["composition"])
        self.assertTrue(item["has_sizes"])
        self.assertEqual(3000, item["amount_cents"])
        self.assertEqual(["Pequena", "Grande", "Média"], [s["name"] for s in item["sizes"]])
        plain = next(i for i in menu["items"] if i["product_id"] == self.products["SUCO"])
        self.assertFalse(plain["has_sizes"])
        self.assertEqual([], plain["sizes"])
        # Cardápio do funcionário (PDV/salão/Montar cardápio) traz os mesmos campos.
        staff = self.ok("GET", unit["base"] + "/menu-view?channel=salon")[1]
        sitem = next(i for i in staff["items"] if i["product_id"] == pizza)
        self.assertEqual("Molho, mussarela e orégano", sitem["composition"])
        self.assertTrue(sitem["has_sizes"])
        self.assertEqual(["Pequena", "Grande", "Média"], [s["name"] for s in sitem["sizes"]])
        self.assertEqual([3000, 5000, 4000], [s["amount_cents"] for s in sitem["sizes"]])
        # Funcionário: tamanho obrigatório, válido e do produto.
        items = f"{unit['base']}/orders/{order['id']}/items"
        self.assertEqual("size_required", self.ok("POST", items, {"product_id": pizza}, status=422)[1]["error"])
        self.ok("POST", items, {"product_id": pizza, "size_id": str(uuid.uuid4())}, status=422)
        self.ok("POST", items, {"product_id": self.products["SUCO"], "size_id": sizes["Grande"]}, status=422)
        added = self.ok("POST", items, {"product_id": pizza, "size_id": sizes["Grande"]}, status=201)[1]
        line = [i for i in added["items"] if i["product_id"] == pizza][0]
        self.assertEqual(("Pizza Tamanhos - Grande", 5000, sizes["Grande"]),
                         (line["description"], line["unit_price_cents"], line["size_id"]))
        # Tablet: o tamanho vai no envio e o preço conferido é o do tamanho.
        att = self.attendance(secret)
        code, _, body = self.submit(secret, att["id"], [{"product_id": pizza, "quantity": 2,
                                                         "size_id": sizes["Pequena"],
                                                         "expected_total_cents": 6000}])
        self.assertEqual(201, code, body)
        code, _, body = self.submit(secret, att["id"], [{"product_id": pizza, "quantity": 1,
                                                         "expected_total_cents": 3000}])
        self.assertEqual(422, code, body)
        code, _, body = self.submit(secret, att["id"], [{"product_id": pizza, "quantity": 1,
                                                         "size_id": sizes["Média"],
                                                         "expected_total_cents": 3000}])
        self.assertEqual(409, code, body)  # preço mudou: o cliente confirma o novo valor
        # Tamanho sem preço vigente agora não aparece e não pode ser pedido.
        cbase2, future, fsizes = self.pizza(unit, (("Hoje", 2000),))
        self.ok("POST", cbase2 + "/product-sizes", {"product_id": future, "name": "Amanhã"}, status=201)
        menu = self.tablet("GET", "/v1/tablet/menu", cookie=secret)[2]
        item = next(i for i in menu["items"] if i["product_id"] == future)
        self.assertEqual(["Hoje"], [s["name"] for s in item["sizes"]])


if __name__ == "__main__":
    unittest.main(verbosity=2)
