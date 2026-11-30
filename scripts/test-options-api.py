"""Phase 5: real HTTP API and disposable Firebird database."""
import importlib.util
from pathlib import Path
import unittest
import uuid

_spec = importlib.util.spec_from_file_location("orders_api", Path(__file__).with_name("test-orders-api.py"))
orders_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(orders_api)

class OptionsApiTests(unittest.TestCase):
    setUpClass = classmethod(orders_api.OrdersApiTests.setUpClass.__func__)
    tearDownClass = classmethod(orders_api.OrdersApiTests.tearDownClass.__func__)
    request = orders_api.OrdersApiTests.request
    sign_in = orders_api.OrdersApiTests.sign_in
    setUp = orders_api.OrdersApiTests.setUp
    ok = orders_api.OrdersApiTests.ok
    fixture = orders_api.OrdersApiTests.fixture

    def options_fixture(self, pricing="additional"):
        orders, products, tables = self.fixture()
        ebase = orders.rsplit("/orders", 1)[0]
        company = self.ok("GET", "/v1/establishments/" + ebase.rsplit("/", 1)[1])[1]["company_id"]
        cbase = "/v1/companies/" + company
        group = self.ok("POST", cbase + "/option-groups", {
            "question": "Escolha", "min_answers": 1, "max_answers": 2,
            "min_quantity": 1, "max_quantity": 3, "pricing": pricing}, status=201)[1]
        options = []
        for code, cents, included in [("P1", 150, False), ("P2", 0, True)]:
            options.append(self.ok("POST", cbase + "/option-group-items", {
                "option_group_id": group["id"], "product_id": products[code],
                "description": code, "additional_cents": cents, "included": included}, status=201)[1])
        self.ok("POST", cbase + "/product-option-groups", {
            "product_id": products["P1"], "option_group_id": group["id"]}, status=201)
        order = self.ok("POST", orders, {"channel": "salon", "table_id": tables[0]}, status=201)[1]
        return cbase, orders + "/" + order["id"], products, group, options

    def test_options_atomic_totals_snapshot_and_cancel(self):
        cbase, path, products, group, choices = self.options_fixture()
        body = {"product_id": products["P1"], "quantity": 2}
        self.assertEqual("option_group_limits:" + group["id"],
                         self.ok("POST", path + "/items", body, status=422)[1]["error"])
        self.assertEqual([], self.ok("GET", path)[1]["items"])
        options = [{"option_id": choices[0]["id"], "quantity": 2}, {"option_id": choices[1]["id"]}]
        order = self.ok("POST", path + "/items", dict(body, options=options), status=201)[1]
        self.assertEqual((9780, 978, 10758),
                         (order["subtotal_cents"], order["service_fee_cents"], order["total_cents"]))
        root = order["items"][0]
        self.assertEqual(["product", "addon", "included"], [i["kind"] for i in order["items"]])
        self.assertEqual([2, 4, 2], [i["quantity"] for i in order["items"]])
        self.assertEqual([None, root["id"], root["id"]], [i["parent_item_id"] for i in order["items"]])
        edit = dict(choices[0])
        edit = {k: edit[k] for k in ("option_group_id", "product_id", "description", "included", "active")}
        edit["additional_cents"] = 999
        self.ok("PUT", cbase + "/option-group-items/" + choices[0]["id"], edit, headers={"If-Match": '"1"'})
        self.assertEqual(9780, self.ok("GET", path)[1]["subtotal_cents"])
        self.assertEqual("cancel_parent_item", self.ok("POST", path + "/items/" + order["items"][1]["id"] +
                         "/cancel", {}, status=409)[1]["error"])
        order = self.ok("POST", path + "/send")[1]
        self.assertEqual({"sent"}, {i["status"] for i in order["items"]})
        self.ok("POST", path + "/items/" + root["id"] + "/cancel", {}, status=422)
        order = self.ok("POST", path + "/items/" + root["id"] + "/cancel", {"reason": "desistiu"})[1]
        self.assertEqual(0, order["total_cents"])
        self.assertEqual({"cancelled"}, {i["status"] for i in order["items"]})

    def test_branch_permissions_and_audit_rollback(self):
        cbase, path, products, _, choices = self.options_fixture()
        ebase = path.split('/orders/')[0]
        establishment = ebase.rsplit('/', 1)[1]
        spec = importlib.util.spec_from_file_location('cash_api', Path(__file__).with_name('test-cash-api.py'))
        cash = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(cash)
        _, token = cash.CashApiTests.member(self, establishment, ['orders.read', 'orders.write'])
        self.assertEqual(200, self.request('GET', ebase + '/order-options/' + products['P1'], token=token)[0])
        other, _, foreign, _, _ = self.options_fixture()
        self.assertEqual(404, self.request('GET', ebase + '/order-options/' + foreign['P1'], token=token)[0])
        self.assertEqual(403, self.request('GET', path, token=cash.CashApiTests.member(
            self, establishment, ['cash.operate'])[1])[0])
        import fbdb
        from contextlib import closing
        with closing(fbdb.connect(Path(self.directory.name))) as db:
            db.execute("CREATE EXCEPTION fixture_options_audit 'fixture'")
            db.execute("CREATE TRIGGER fixture_options_audit FOR audit_events ACTIVE BEFORE INSERT AS BEGIN "
                       "IF (NEW.action='orders.item.add') THEN EXCEPTION fixture_options_audit; END")
            db.commit()
        try:
            code, _, _ = self.request('POST', path + '/items', {'product_id': products['P1'],
                'options': [{'option_id': choices[0]['id']}]}, token=token)
            self.assertEqual(500, code)
            self.assertEqual([], self.ok('GET', path)[1]['items'])
        finally:
            with closing(fbdb.connect(Path(self.directory.name))) as db:
                db.execute('DROP TRIGGER fixture_options_audit')
                db.execute('DROP EXCEPTION fixture_options_audit')
                db.commit()

    def test_read_options_and_inactive_choices(self):
        cbase, path, products, group, choices = self.options_fixture()
        base = path.split('/orders/')[0] + '/order-options/'
        data = self.ok('GET', base + products['P1'])[1]['data']
        self.assertEqual(group['id'], data[0]['id'])
        self.assertEqual({c['id'] for c in choices}, {c['id'] for c in data[0]['options']})
        self.assertEqual([], self.ok('GET', base + products['P2'])[1]['data'])
        self.assertEqual(401, self.request('GET', base + products['P1'])[0])
        _, _, foreign, _, _ = self.options_fixture()
        self.ok('GET', base + foreign['P1'], status=404)
        row = {k: choices[0][k] for k in ('option_group_id', 'product_id', 'description',
                                         'additional_cents', 'included')}
        row['active'] = False
        self.ok('PUT', cbase + '/option-group-items/' + choices[0]['id'], row, headers={'If-Match': '"1"'})
        self.assertEqual([choices[1]['id']], [c['id'] for c in self.ok('GET', base + products['P1'])[1]['data'][0]['options']])
        self.assertEqual('invalid_reference:option_id', self.ok('POST', path + '/items', {
            'product_id': products['P1'], 'options': [{'option_id': choices[0]['id']}]}, status=422)[1]['error'])

    def test_half_and_half_average(self):
        _, path, products, _, choices = self.options_fixture("average")
        order = self.ok("POST", path + "/items", {"product_id": products["P1"], "options": [
            {"option_id": choice["id"]} for choice in choices]}, status=201)[1]
        self.assertEqual(2645, order["items"][0]["unit_price_cents"])
        self.assertEqual(2645, order["subtotal_cents"])
        self.assertEqual([0, 0], [i["total_cents"] for i in order["items"][1:]])

    def test_invalid_options_and_cross_company(self):
        cbase, path, products, _, choices = self.options_fixture()
        other, _, _, foreign_group, foreign = self.options_fixture()
        base = {"product_id": products["P1"]}
        for opts, error in [
            ([{"option_id": choices[0]["id"]}] * 2, "duplicate_option"),
            ([{"option_id": foreign[0]["id"]}], "invalid_reference:option_id"),
            ([{"option_id": str(uuid.uuid4())}], "invalid_reference:option_id"),
            ([{"option_id": choices[0]["id"], "quantity": 4}], None),
            ([{"option_id": choices[0]["id"], "quantity": 4294967297}], "invalid_field:options.quantity"),
            (None, "invalid_field:options"), ([], None)]:
            response = self.ok("POST", path + "/items", dict(base, options=opts), status=422)[1]
            if error:
                self.assertEqual(error, response["error"])
        self.assertEqual('invalid_field:quantity', self.ok('POST', path + '/items',
            dict(base, quantity=4294967297), status=422)[1]['error'])
        self.assertEqual([], self.ok("GET", path)[1]["items"])
        self.ok("POST", cbase + "/product-option-groups", {"product_id": products["P1"],
                "option_group_id": foreign_group["id"]}, status=422)
        self.ok("POST", cbase + "/option-groups", {"question": "Invalid", "min_answers": 3, "max_answers": 2,
                "max_quantity": 3, "pricing": "additional"}, status=422)
        self.ok("POST", cbase + "/option-group-items", {"description": "Invalid", "option_group_id": foreign_group["id"],
                "included": True, "additional_cents": 100}, status=422)

if __name__ == "__main__":
    unittest.main(verbosity=2)
