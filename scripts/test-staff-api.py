"""Funções da equipe, abrir mesa e relatório de atendimento/comissão contra a API real.

Reaproveita a fixture de test-cash-api.py (empresa, cardápio, mesas) num banco temporário; nunca usa o banco real.
"""
import importlib.util
from pathlib import Path
import unittest

_spec = importlib.util.spec_from_file_location("test_cash_api", Path(__file__).with_name("test-cash-api.py"))
cash_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cash_api)


class StaffApiTests(unittest.TestCase):
    setUpClass = classmethod(cash_api.CashApiTests.setUpClass.__func__)
    tearDownClass = classmethod(cash_api.CashApiTests.tearDownClass.__func__)
    request = cash_api.CashApiTests.request
    sign_in = cash_api.CashApiTests.sign_in
    setUp = cash_api.CashApiTests.setUp
    ok = cash_api.CashApiTests.ok
    fixture = cash_api.CashApiTests.fixture
    as_user = cash_api.CashApiTests.as_user
    member = cash_api.CashApiTests.member

    def context(self):
        orders, _, _ = self.fixture()
        establishment = orders.rsplit("/orders", 1)[0].rsplit("/", 1)[1]
        company = self.ok("GET", "/v1/establishments/" + establishment)[1]["company_id"]
        return orders, establishment, company

    def test_new_company_has_the_default_roles_and_one_role_per_person(self):
        _, establishment, company = self.context()
        base = f"/v1/companies/{company}"
        roles = self.ok("GET", base + "/staff-roles?page_size=100")[1]["data"]
        codes = {role["code"] for role in roles}
        self.assertEqual({"waiter", "attendant", "cashier", "cook", "bartender", "delivery", "manager"}, codes)
        waiter = next(role for role in roles if role["code"] == "waiter")
        cashier = next(role for role in roles if role["code"] == "cashier")
        self.assertTrue(waiter["commissioned"])
        self.assertEqual(1000, waiter["commission_bps"])
        user, _ = self.member(establishment, ["orders.read"])
        self.ok("POST", base + "/staff-assignments", {"user_id": user["id"], "staff_role_id": waiter["id"]},
                status=201)
        # Uma função por pessoa.
        self.ok("POST", base + "/staff-assignments", {"user_id": user["id"], "staff_role_id": cashier["id"]},
                status=409)
        # Comissão só vale para função comissionada.
        self.ok("POST", base + "/staff-roles", {"code": "x1", "name": "Teste", "commissioned": False,
                                                "commission_bps": 500}, status=422)

    def test_only_roles_with_open_table_can_open_a_table(self):
        orders, establishment, _ = self.context()
        table = self.ok("GET", f"/v1/establishments/{establishment}/tables?page_size=1")[1]["data"][0]["id"]
        _, plain = self.member(establishment, ["orders.read", "orders.write"])
        self.as_user(plain, "POST", orders, {"channel": "salon", "table_id": table}, status=403)
        _, waiter = self.member(establishment, ["orders.read", "orders.write", "orders.open_table"])
        self.as_user(waiter, "POST", orders, {"channel": "salon", "table_id": table}, status=201)

    def test_staff_report_needs_financial_reports_and_returns_the_period(self):
        _, establishment, _ = self.context()
        path = f"/v1/establishments/{establishment}/reports/staff"
        report = self.ok("GET", path)[1]
        for key in ("from", "to", "orders_count", "base_cents", "commission_cents", "people", "orders"):
            self.assertIn(key, report)
        _, plain = self.member(establishment, ["orders.read"])
        self.as_user(plain, "GET", path, status=403)


if __name__ == "__main__":
    unittest.main()
