"""Cadastros pela tela web, ponta a ponta, em banco limpo (API real + Playwright)."""
import importlib.util
import os
from pathlib import Path
import subprocess
import sys
import unittest

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)
_spec = importlib.util.spec_from_file_location("test_customers_api", Path(__file__).with_name("test-customers-api.py"))
customers = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(customers)
WEB = Path(__file__).resolve().parent.parent / "src" / "web"


def playwright(case, spec, flag):
    env = os.environ.copy()
    env.update({"RHEMALICE_FOOD_API_PORT": str(case.port), "RHEMALICE_FOOD_E2E_LOGIN": security.LOGIN,
                "RHEMALICE_FOOD_E2E_PASSWORD": security.PUBLIC_PASSWORD, flag: "1"})
    npx = "npx.cmd" if sys.platform == "win32" else "npx"
    result = subprocess.run([npx, "playwright", "test", spec, "--reporter=line"], cwd=WEB,
                            env=env, capture_output=True, text=True, encoding="utf-8", errors="replace",
                            timeout=400)
    sys.stdout.buffer.write(result.stdout[-4000:].encode("utf-8", "replace"))
    case.assertEqual(0, result.returncode, result.stderr[-2000:])


class WebRegistrations(unittest.TestCase):
    setUpClass = classmethod(security.SecurityApiTests.setUpClass.__func__)
    tearDownClass = classmethod(security.SecurityApiTests.tearDownClass.__func__)
    request = security.SecurityApiTests.request
    sign_in = security.SecurityApiTests.sign_in

    def post(self, path, body):
        status, _, row = self.request("POST", path, body, token=self.token)
        self.assertEqual(201, status, (path, row))
        return row

    def test_every_registration_saves(self):
        self.token = self.sign_in()
        group = self.post("/v1/economic-groups", {"name": "Grupo"})
        company = self.post("/v1/companies", {"name": "Cozinha Base", "economic_group_id": group["id"]})
        self.post("/v1/establishments", {"name": "Cozinha em Cena", "company_id": company["id"]})
        playwright(self, "registrations.spec.ts", "RHEMALICE_FOOD_E2E_REGISTRY")


class WebCustomerAccounts(customers.CustomersApiTests):
    """Fiado pela tela: a venda é semeada pela API e o recebimento é feito no navegador."""

    def test_receive_by_screen(self):
        orders, products, _ = self.fixture()
        ebase, cbase = self.bases(orders)
        maria = self.ok("POST", cbase + "/customers", {"name": "Maria", "credit_limit_cents": 5000}, status=201)[1]
        session = self.ok("POST", ebase + "/cash-sessions", {"opening_cents": 0}, status=201)[1]
        path, _ = self.counter_order(orders, products["P1"])
        self.pay(path, "FIADO", 4590, customer_id=maria["id"])
        playwright(self, "customer-accounts.spec.ts", "RHEMALICE_FOOD_E2E_FIADO")
        self.assertEqual(0, self.ok("GET", f"{cbase}/customers/{maria['id']}/account")[1]["balance_cents"])
        totals = self.ok("GET", f"{ebase}/cash-sessions/{session['id']}")[1]["totals"]
        self.assertEqual([("DIN", 4590)], [(t["method_code"], t["expected_cents"]) for t in totals])


class WebPayables(customers.CustomersApiTests):
    """Contas a pagar pela tela, com o caixa aberto para o pagamento em dinheiro."""

    def test_payables_by_screen(self):
        orders, _, _ = self.fixture()
        ebase, cbase = self.bases(orders)
        self.ok("POST", cbase + "/financial-categories",
                {"name": "Despesas fixas", "kind": "expense", "dre_group": "operating"}, status=201)
        session = self.ok("POST", ebase + "/cash-sessions", {"opening_cents": 10000}, status=201)[1]
        playwright(self, "payables.spec.ts", "RHEMALICE_FOOD_E2E_PAYABLES")
        moves = self.ok("GET", f"{ebase}/cash-sessions/{session['id']}")[1]
        self.assertEqual([("withdrawal", 2000), ("supply", 2000)],
                         [(m["kind"], m["amount_cents"]) for m in moves["movements"]])


class WebReceivables(customers.CustomersApiTests):
    """Contas a receber pela tela: a venda no Pix vem da API."""

    def test_receivables_by_screen(self):
        orders, products, _ = self.fixture()
        ebase, cbase = self.bases(orders)
        self.ok("POST", cbase + "/card-fee-rules", {"payment_method_id": self.pm["PIX"], "min_installments": 1,
                "max_installments": 1, "fee_bps": 100, "days": 0}, status=201)
        self.ok("POST", ebase + "/cash-sessions", {"opening_cents": 0}, status=201)
        path, _ = self.counter_order(orders, products["P1"])
        self.pay(path, "PIX", 4590)
        playwright(self, "receivables.spec.ts", "RHEMALICE_FOOD_E2E_RECEIVABLES")
        listed = self.ok("GET", ebase + "/receivables?status=received")[1]
        self.assertEqual(4544, listed["received_cents"])
        playwright(self, "financial-report.spec.ts", "RHEMALICE_FOOD_E2E_REPORT")
        for _ in range(2):
            path, _ = self.counter_order(orders, products["P1"])
            self.pay(path, "PIX", 4590)
        playwright(self, "financial-screens.spec.ts", "RHEMALICE_FOOD_E2E_SCREENS")


# Os testes de API herdados rodam em test-customers-api.py.
del customers.CustomersApiTests.test_customer_registry_search_and_addresses
del customers.CustomersApiTests.test_on_account_sale_limit_statement_and_receipt


if __name__ == "__main__":
    unittest.main()
