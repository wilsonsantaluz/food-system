"""Contas a receber (F3) contra a API real: taxa por forma, geração a partir das vendas,
recebimento e outras receitas.
O estorno da venda é coberto em test-card-payments-api.py (só a maquininha estorna).
 Banco temporário; nunca o real.
"""
import importlib.util
from pathlib import Path
import unittest
import uuid

_spec = importlib.util.spec_from_file_location("test_cash_api", Path(__file__).with_name("test-cash-api.py"))
cash_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cash_api)


class ReceivablesApiTests(unittest.TestCase):
    setUpClass = classmethod(cash_api.CashApiTests.setUpClass.__func__)
    tearDownClass = classmethod(cash_api.CashApiTests.tearDownClass.__func__)
    request = cash_api.CashApiTests.request
    sign_in = cash_api.CashApiTests.sign_in
    setUp = cash_api.CashApiTests.setUp
    ok = cash_api.CashApiTests.ok
    fixture = cash_api.CashApiTests.fixture
    pay = cash_api.CashApiTests.pay
    as_user = cash_api.CashApiTests.as_user
    member = cash_api.CashApiTests.member
    counter_order = cash_api.CashApiTests.counter_order

    def test_sales_become_receivables(self):
        orders, products, _ = self.fixture()
        ebase = orders.rsplit("/orders", 1)[0]
        company = self.ok("GET", "/v1/establishments/" + ebase.rsplit("/", 1)[1])[1]["company_id"]
        cbase = "/v1/companies/" + company
        url = ebase + "/receivables"
        self.ok("POST", ebase + "/cash-sessions", {"opening_cents": 0}, status=201)
        path, _ = self.counter_order(orders, products["P1"])  # 45,90
        self.pay(path, "PIX", 4590)
        cash_path, _ = self.counter_order(orders, products["P2"])  # dinheiro não gera recebível
        self.pay(cash_path, "DIN", 700)

        # Sem regra: líquido cheio, previsto no dia da venda.
        listed = self.ok("GET", url)[1]
        self.assertEqual([(4590, 0, 4590, False, "pending")], [
            (r["gross_cents"], r["fee_cents"], r["net_cents"], r["has_rule"], r["status"]) for r in listed["data"]])
        self.assertEqual(1, len(self.ok("GET", url)[1]["data"]))  # consultar de novo não duplica

        # A regra cadastrada depois vale para o que ainda não foi recebido.
        rule = {"payment_method_id": self.pm["PIX"], "min_installments": 1, "max_installments": 1,
                "fee_bps": 199, "days": 30}
        self.ok("POST", cbase + "/card-fee-rules", dict(rule, max_installments=0), status=422)
        self.ok("POST", cbase + "/card-fee-rules", rule, status=201)
        item = self.ok("GET", url)[1]["data"][0]
        self.assertEqual((91, 4499, True), (item["fee_cents"], item["net_cents"], item["has_rule"]))
        self.assertGreater(item["expected_date"], item["sale_date"])

        received = self.ok("POST", url + "/receive", {"items": [{"id": item["id"]}]})[1]
        self.assertEqual(4499, received["received_cents"])
        self.ok("POST", url + "/receive", {"items": [{"id": item["id"]}]})
        self.assertEqual(4499, self.ok("GET", url + "?status=received")[1]["received_cents"])
        self.ok("POST", f"{url}/{item['id']}/cancel", {"reason": "não pode"}, status=409)
        self.assertEqual("pending", self.ok("POST", f"{url}/{item['id']}/reopen",
                                            {"reason": "conferência errada"})[1]["status"])

        # Outra receita: categoria de receita, idempotente, cancelável.
        income = self.ok("POST", cbase + "/financial-categories",
                         {"name": "Aluguel de espaço", "kind": "income", "dre_group": "other"}, status=201)[1]
        body = {"category_id": income["id"], "description": "Evento", "expected_date": "2099-01-10",
                "amount_cents": 10000, "idempotency_key": uuid.uuid4().hex}
        manual = self.ok("POST", url, body, status=201)[1]
        self.assertEqual(manual["id"], self.ok("POST", url, body, status=201)[1]["id"])
        self.assertEqual(10000, self.ok("GET", url + "?status=pending&from=2099-01-01")[1]["pending_cents"])
        self.assertEqual("cancelled", self.ok("POST", f"{url}/{manual['id']}/cancel",
                                              {"reason": "evento adiado"})[1]["status"])

        # Relatório anual: venda, taxa e despesa; o custo reduz o resultado e a margem não passa de 100%.
        report_url = ebase + "/financial-report"

        def totals():
            report = self.ok("GET", report_url)[1]
            return report, {row["key"]: row["total_cents"] for row in report["dre"]}

        report, before = totals()
        self.assertEqual((5290, -91, 5199), (before["sales"], before["fees"], before["result"]))
        self.assertLessEqual(before["margin"], 10000)
        expense = self.ok("POST", cbase + "/financial-categories",
                          {"name": "Mercadorias", "kind": "expense", "dre_group": "operating"}, status=201)[1]
        today = item["sale_date"]
        self.ok("POST", ebase + "/payables", {"category_id": expense["id"], "description": "Compra",
                "due_date": today, "amount_cents": 2000, "idempotency_key": uuid.uuid4().hex}, status=201)
        report, after = totals()
        self.assertEqual((-2000, before["result"] - 2000), (after["operating_expense"], after["result"]))
        self.assertLess(after["margin"], before["margin"])
        self.assertEqual([("Mercadorias", 2000)], [(r["name"], r["total_cents"]) for r in report["expenses"]])
        # Fluxo: só o dinheiro entrou (o Pix foi reaberto e a compra não foi paga).
        self.assertEqual([700, 0, 700], [row["total_cents"] for row in report["flow"]])
        self.assertEqual(0, self.ok("GET", report_url + "?year=2001")[1]["dre"][0]["total_cents"])
        self.ok("GET", report_url + "?year=1", status=422)

        _, waiter = self.member(ebase.rsplit("/", 1)[1], ["orders.read"])
        self.as_user(waiter, "GET", url, status=403)


if __name__ == "__main__":
    unittest.main()
