"""Dados de demonstração pelo assistente inicial (POST /v1/installation/demo-data) contra a API real.

Só o administrador da instalação carrega; sem sessão é 401; quem só tem permissão de filial é negado;
repetir é idempotente (mesma empresa, nada duplicado). Reaproveita a fixture de test-cash-api.py e
nunca usa o banco real.
"""
import importlib.util
from pathlib import Path
import unittest

_spec = importlib.util.spec_from_file_location("test_cash_api", Path(__file__).with_name("test-cash-api.py"))
cash_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cash_api)

SAMPLE_COMPANY = "e96811d9-5007-5eaa-9b4c-38d6f03f0385"


class DemoDataApiTests(unittest.TestCase):
    setUpClass = classmethod(cash_api.CashApiTests.setUpClass.__func__)
    tearDownClass = classmethod(cash_api.CashApiTests.tearDownClass.__func__)
    request = cash_api.CashApiTests.request
    sign_in = cash_api.CashApiTests.sign_in
    setUp = cash_api.CashApiTests.setUp
    ok = cash_api.CashApiTests.ok
    fixture = cash_api.CashApiTests.fixture
    as_user = cash_api.CashApiTests.as_user
    member = cash_api.CashApiTests.member

    def test_installation_admin_loads_the_demo_and_repeating_is_harmless(self):
        first = self.ok("POST", "/v1/installation/demo-data", {})[1]
        self.assertEqual(SAMPLE_COMPANY, first["company_id"])
        companies = self.ok("GET", "/v1/companies?page_size=100")[1]
        self.assertIn(SAMPLE_COMPANY, [c["id"] for c in companies["data"]])
        again = self.ok("POST", "/v1/installation/demo-data", {})[1]
        self.assertEqual(SAMPLE_COMPANY, again["company_id"])
        self.assertEqual(0, again["images"])
        after = self.ok("GET", "/v1/companies?page_size=100")[1]
        self.assertEqual(len(companies["data"]), len(after["data"]))

    def test_unauthenticated_and_branch_users_are_denied(self):
        saved = self.token
        self.token = None
        try:
            self.ok("POST", "/v1/installation/demo-data", {}, status=401)
        finally:
            self.token = saved
        orders, _, _ = self.fixture()
        establishment = orders.rsplit("/orders", 1)[0].rsplit("/", 1)[1]
        _, token = self.member(establishment, ["floor.read"])
        self.as_user(token, "POST", "/v1/installation/demo-data", {}, status=403)


if __name__ == "__main__":
    unittest.main()
