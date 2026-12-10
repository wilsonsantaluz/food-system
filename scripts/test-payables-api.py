"""Categorias de contas e contas a pagar (F2) contra a API real: dois níveis de categoria,
parcelas e repetição, baixa com desconto e juros, caixa, estorno, cancelamento e filtros.

Reaproveita as fixtures de test-orders-api.py e test-cash-api.py num banco temporário. Nunca usa
o banco real.
"""
import importlib.util
from pathlib import Path
import unittest
import uuid

_spec = importlib.util.spec_from_file_location("test_cash_api", Path(__file__).with_name("test-cash-api.py"))
cash_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cash_api)


class PayablesApiTests(unittest.TestCase):
    setUpClass = classmethod(cash_api.CashApiTests.setUpClass.__func__)
    tearDownClass = classmethod(cash_api.CashApiTests.tearDownClass.__func__)
    request = cash_api.CashApiTests.request
    sign_in = cash_api.CashApiTests.sign_in
    setUp = cash_api.CashApiTests.setUp
    ok = cash_api.CashApiTests.ok
    fixture = cash_api.CashApiTests.fixture
    as_user = cash_api.CashApiTests.as_user
    member = cash_api.CashApiTests.member

    def bases(self):
        orders, _, _ = self.fixture()
        ebase = orders.rsplit("/orders", 1)[0]
        company = self.ok("GET", "/v1/establishments/" + ebase.rsplit("/", 1)[1])[1]["company_id"]
        return ebase, "/v1/companies/" + company

    def category(self, cbase, name, status=201, **extra):
        body = dict({"name": name, "kind": "expense", "dre_group": "operating"}, **extra)
        return self.ok("POST", cbase + "/financial-categories", body, status=status)[1]

    def launch(self, ebase, category, amount, due, status=201, **extra):
        body = dict({"category_id": category, "description": "Aluguel", "due_date": due, "amount_cents": amount,
                     "idempotency_key": uuid.uuid4().hex}, **extra)
        return self.ok("POST", ebase + "/payables", body, status=status)[1]

    def settle(self, ebase, payable, status=200, code=None, **extra):
        body = dict({"idempotency_key": uuid.uuid4().hex}, **extra)
        if code:
            body["payment_method_id"] = self.pm[code]
        return self.ok("POST", f"{ebase}/payables/{payable}/payments", body, status=status)[1]

    def test_categories_have_two_levels(self):
        _, cbase = self.bases()
        url = cbase + "/financial-categories"
        self.assertEqual("required_field:dre_group",
                         self.ok("POST", url, {"name": "Sem grupo", "kind": "expense"}, status=422)[1]["error"])
        root = self.category(cbase, "Despesas fixas")
        child = self.category(cbase, "Energia", parent_id=root["id"], dre_group="tax")
        self.assertEqual((root["id"], None), (child["parent_id"], child["dre_group"]))  # herda da principal
        self.assertEqual("invalid_field:parent_id",
                         self.category(cbase, "Neta", status=422, parent_id=child["id"])["error"])
        self.assertEqual("invalid_field:kind",
                         self.category(cbase, "Receita filha", status=422, parent_id=root["id"],
                                       kind="income")["error"])
        self.category(cbase, "energia", status=409, parent_id=root["id"])
        # Principal com filhas não muda de tipo nem vira subcategoria.
        other = self.category(cbase, "Outra")
        for change, field in [({"kind": "income"}, "kind"), ({"parent_id": other["id"]}, "parent_id")]:
            body = dict({"name": "Despesas fixas", "kind": "expense", "dre_group": "operating", "active": True},
                        **change)
            self.assertEqual("invalid_field:" + field, self.ok(
                "PUT", f"{url}/{root['id']}", body, headers={"If-Match": '"1"'}, status=422)[1]["error"])
        self.ok("DELETE", f"{url}/{root['id']}", headers={"If-Match": '"1"'}, status=409)

    def test_installments_payment_cash_reversal_and_filters(self):
        ebase, cbase = self.bases()
        root = self.category(cbase, "Fornecedores do teste")
        child = self.category(cbase, "Bebidas", parent_id=root["id"])
        income = self.category(cbase, "Vendas", kind="income")
        supplier = self.ok("POST", cbase + "/suppliers", {"name": "Distribuidora Sul", "city": "Curitiba", "state": "PR", "zip_code": "80000000"}, status=201)[1]
        self.assertEqual(("Curitiba", "PR", "80000000"), (supplier["city"], supplier["state"], supplier["zip_code"]))
        self.ok("POST", cbase + "/suppliers", {"name": "UF errada", "state": "XX"}, status=422)
        self.assertEqual("invalid_reference:category_id",
                         self.launch(ebase, income["id"], 100, "2026-01-31", status=422)["error"])

        # Parcelas somam o total e caem no fim do mês quando o dia não existe.
        key = uuid.uuid4().hex
        extra = {"repetition": "installments", "count": 3, "supplier_id": supplier["id"], "idempotency_key": key}
        parts = self.launch(ebase, child["id"], 10000, "2026-01-31", **extra)["data"]
        self.assertEqual([(3334, "2026-01-31", 1), (3333, "2026-02-28", 2), (3333, "2026-03-31", 3)],
                         [(p["amount_cents"], p["due_date"], p["installment"]) for p in parts])
        self.assertEqual({"2026-01-31"}, {p["competence_date"] for p in parts})
        again = self.launch(ebase, child["id"], 10000, "2026-01-31", **extra)["data"]
        self.assertEqual([p["id"] for p in parts], [p["id"] for p in again])
        monthly = self.launch(ebase, root["id"], 5000, "2099-01-10", repetition="repeat", count=2)["data"]
        self.assertEqual([(5000, "2099-01-10"), (5000, "2099-02-10")],
                         [(p["amount_cents"], p["competence_date"]) for p in monthly])

        # Dinheiro exige caixa aberto; nada fica gravado quando falha.
        first = parts[0]["id"]
        self.assertEqual("cash_not_open",
                         self.settle(ebase, first, code="DIN", amount_cents=1000, status=409)["error"])
        self.assertEqual([], self.ok("GET", f"{ebase}/payables/{first}")[1]["payments"])
        cash = ebase + "/cash-sessions"
        session = self.ok("POST", cash, {"opening_cents": 10000}, status=201)[1]

        # Parcial com juros: pagou 1000, 100 de juros, quita 900 do título.
        paid = self.settle(ebase, first, code="DIN", amount_cents=1000, interest_cents=100)
        self.assertEqual((2434, 1000, "overdue"), (paid["open_cents"], paid["paid_cents"], paid["status"]))
        self.assertEqual("amount_exceeds_balance",
                         self.settle(ebase, first, code="PIX", amount_cents=2435, status=422)["error"])
        self.assertEqual("invalid_reference:payment_method_id",
                         self.settle(ebase, first, code="FIADO", amount_cents=10, status=422)["error"])
        key = uuid.uuid4().hex
        done = self.settle(ebase, first, code="PIX", amount_cents=2400, discount_cents=34, idempotency_key=key)
        self.assertEqual((0, 3400, "paid"), (done["open_cents"], done["paid_cents"], done["status"]))
        self.assertEqual(2, len(self.settle(ebase, first, code="PIX", amount_cents=2400, discount_cents=34,
                                            idempotency_key=key)["payments"]))

        # Com baixa não altera nem cancela.
        change = {"category_id": child["id"], "description": "Bebidas", "due_date": "2026-01-31",
                  "amount_cents": 4000}
        version = {"If-Match": '"%d"' % done["version"]}
        self.assertEqual("payable_has_payments", self.ok(
            "PUT", f"{ebase}/payables/{first}", change, headers=version, status=409)[1]["error"])
        self.ok("POST", f"{ebase}/payables/{first}/cancel", {"reason": "duplicada"}, status=409)

        # Estorno do pagamento em dinheiro devolve o saldo e o dinheiro ao caixa, uma vez só.
        cash_payment = done["payments"][0]["id"]
        url = f"{ebase}/payables/{first}/payments/{cash_payment}/reversal"
        reversed_ = self.ok("POST", url, {"reason": "pago em duplicidade"})[1]
        self.assertEqual((900, 2400), (reversed_["open_cents"], reversed_["paid_cents"]))
        self.assertEqual([True, False, False], [p["reversed"] for p in reversed_["payments"]])
        self.assertEqual(3, len(self.ok("POST", url, {"reason": "de novo"})[1]["payments"]))
        moves = self.ok("GET", f"{cash}/{session['id']}")[1]
        self.assertEqual([("withdrawal", 1000), ("supply", 1000)],
                         [(m["kind"], m["amount_cents"]) for m in moves["movements"]])
        self.assertEqual(10000, moves["expected_cents"])

        # Alteração e cancelamento de título sem baixa.
        second = parts[1]["id"]
        changed = self.ok("PUT", f"{ebase}/payables/{second}", dict(change, due_date="2099-03-05"),
                          headers={"If-Match": '"1"'})[1]
        self.assertEqual((4000, "open", 2), (changed["amount_cents"], changed["status"], changed["version"]))
        cancelled = self.ok("POST", f"{ebase}/payables/{second}/cancel", {"reason": "compra desfeita"})[1]
        self.assertEqual(("cancelled", 0), (cancelled["status"], cancelled["open_cents"]))
        self.assertEqual("payable_cancelled",
                         self.settle(ebase, second, code="PIX", amount_cents=10, status=409)["error"])

        # Filtros e totais (cancelados fora das somas).
        def listing(query):
            return self.ok("GET", f"{ebase}/payables?{query}")[1]
        everything = listing("")
        self.assertEqual(5, len(everything["data"]))
        self.assertEqual((3334 + 3333 + 10000, 900 + 3333), (everything["amount_cents"], everything["overdue_cents"]))
        self.assertEqual(2400, everything["paid_cents"])
        self.assertEqual(4, len(listing("status=open")["data"]))
        self.assertEqual(2, len(listing("status=overdue")["data"]))
        self.assertEqual([second], [p["id"] for p in listing("status=cancelled")["data"]])
        self.assertEqual(5, len(listing("category_id=" + root["id"])["data"]))  # inclui as subcategorias
        self.assertEqual(3, len(listing("category_id=" + child["id"])["data"]))
        # A alteração acima não informou o fornecedor, então restam duas parcelas dele.
        self.assertEqual(2, len(listing("supplier_id=" + supplier["id"] + "&q=sul")["data"])
                         + len(listing("q=inexistente")["data"]))
        self.assertEqual(2, len(listing("due_from=2099-01-01&due_until=2099-02-28")["data"]))
        self.ok("GET", f"{ebase}/payables?status=x", status=422)

        # Outra filial não enxerga; sem permissão não lê.
        other, _ = self.bases()
        self.ok("GET", f"{other}/payables/{first}", status=404)
        _, waiter = self.member(ebase.rsplit("/", 1)[1], ["orders.read"])
        self.as_user(waiter, "GET", ebase + "/payables", status=403)


if __name__ == "__main__":
    unittest.main()
