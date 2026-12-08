"""Clientes e fiado (Fase 3) contra a API real: cadastro, endereços, busca, venda no fiado com
limite, extrato e recebimento no caixa.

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

CPF = "52998224725"
CNPJ = "11222333000181"


class CustomersApiTests(unittest.TestCase):
    setUpClass = classmethod(cash_api.CashApiTests.setUpClass.__func__)
    tearDownClass = classmethod(cash_api.CashApiTests.tearDownClass.__func__)
    request = cash_api.CashApiTests.request
    sign_in = cash_api.CashApiTests.sign_in
    setUp = cash_api.CashApiTests.setUp
    ok = cash_api.CashApiTests.ok
    fixture = cash_api.CashApiTests.fixture
    pay = cash_api.CashApiTests.pay
    as_user = cash_api.CashApiTests.as_user
    counter_order = cash_api.CashApiTests.counter_order
    member = cash_api.CashApiTests.member

    def bases(self, orders):
        ebase = orders.rsplit("/orders", 1)[0]
        company = self.ok("GET", "/v1/establishments/" + ebase.rsplit("/", 1)[1])[1]["company_id"]
        return ebase, "/v1/companies/" + company

    def receipt(self, ebase, customer, code, amount, status=201, **extra):
        body = dict({"payment_method_id": self.pm[code], "amount_cents": amount,
                     "idempotency_key": uuid.uuid4().hex}, **extra)
        return self.ok("POST", f"{ebase}/customers/{customer}/receipts", body, status=status)[1]

    def test_customer_registry_search_and_addresses(self):
        orders, _, _ = self.fixture()
        ebase, cbase = self.bases(orders)
        customers = cbase + "/customers"
        maria = self.ok("POST", customers, {"name": "Maria Souza", "phone": "11999990000", "document": CPF,
                                            "email": "maria@example.com", "credit_limit_cents": 20000},
                        status=201)[1]
        self.assertEqual((CPF, 20000, True), (maria["document"], maria["credit_limit_cents"], maria["active"]))
        joao = self.ok("POST", customers, {"name": "João Lima", "phone2": "1133334444"}, status=201)[1]
        self.assertEqual(0, joao["credit_limit_cents"])  # sem limite: fiado bloqueado
        # Validações: CPF/CNPJ com dígitos verificadores e sem máscara, telefone só dígitos, e-mail.
        for body, field in [({"document": "52998224724"}, "document"), ({"document": "529.982.247-25"}, "document"),
                            ({"phone": "(11) 9999-0000"}, "phone"), ({"email": "maria"}, "email"),
                            ({"credit_limit_cents": -1}, "credit_limit_cents")]:
            self.assertEqual("invalid_field:" + field,
                             self.ok("POST", customers, dict({"name": "X"}, **body), status=422)[1]["error"])
        # Documento único na empresa.
        self.ok("POST", customers, {"name": "Outra Maria", "document": CPF}, status=409)
        self.ok("POST", customers, {"name": "Empresa X", "document": CNPJ}, status=201)

        # Busca por nome, telefone (qualquer um dos dois) ou documento.
        def search(q):
            return [c["name"] for c in self.ok("GET", customers + "?q=" + q)[1]["data"]]
        self.assertEqual(["Maria Souza"], search("souza"))
        self.assertEqual(["Maria Souza"], search("99999"))
        self.assertEqual(["João Lima"], search("33334444"))
        self.assertEqual(["Maria Souza"], search(CPF[:6]))
        self.assertEqual(["Empresa X"], [c["name"] for c in self.ok("GET", customers + "?document=" + CNPJ)[1]["data"]])

        # Endereços: vários por cliente, um principal ativo; UF e CEP validados.
        addresses = cbase + "/customer-addresses"
        home = self.ok("POST", addresses, {"customer_id": maria["id"], "zip_code": "01310100", "street": "Av. Paulista",
                                           "number": "1000", "district": "Bela Vista", "city": "São Paulo",
                                           "state": "SP", "is_primary": True}, status=201)[1]
        self.assertTrue(home["is_primary"])
        self.ok("POST", addresses, {"customer_id": maria["id"], "street": "Rua B", "city": "São Paulo",
                                    "state": "SP", "is_primary": True}, status=409)
        work = self.ok("POST", addresses, {"customer_id": maria["id"], "street": "Rua B", "number": "S/N",
                                           "city": "São Paulo", "state": "SP"}, status=201)[1]
        self.ok("POST", addresses, {"customer_id": maria["id"], "street": "Rua C", "city": "X", "state": "XX"},
                status=422)
        self.ok("POST", addresses, {"customer_id": maria["id"], "street": "Rua C", "city": "X", "state": "SP",
                                    "zip_code": "0131010"}, status=422)
        listed = self.ok("GET", addresses + "?customer_id=" + maria["id"])[1]["data"]
        self.assertEqual([home["id"], work["id"]], [a["id"] for a in listed])

        # Cliente de outra empresa não é visível nem serve de referência.
        other_orders, _, _ = self.fixture()
        _, other = self.bases(other_orders)
        self.ok("GET", f"{other}/customers/{maria['id']}", status=404)
        self.assertEqual("invalid_reference:customer_id", self.ok("POST", other + "/customer-addresses", {
            "customer_id": maria["id"], "street": "Rua", "city": "X", "state": "SP"}, status=422)[1]["error"])

        # Atendente vinculado só à filial cadastra clientes da empresa; sem a permissão, não.
        _, attendant = self.member(ebase.rsplit("/", 1)[1], ["customers.read", "customers.write"])
        created = self.as_user(attendant, "POST", customers, {"name": "Cliente do balcão"}, status=201)[1]
        self.as_user(attendant, "PUT", f"{customers}/{created['id']}", {"name": "Cliente do balcão 2", "active": True},
                     headers={"If-Match": '"1"'})
        self.as_user(attendant, "GET", f"{customers}/{maria['id']}/account")
        _, waiter = self.member(ebase.rsplit("/", 1)[1], ["orders.read"])
        self.as_user(waiter, "POST", customers, {"name": "Não pode"}, status=403)
        self.as_user(waiter, "GET", customers, status=403)

    def test_on_account_sale_limit_statement_and_receipt(self):
        orders, products, _ = self.fixture()
        ebase, cbase = self.bases(orders)
        customers = cbase + "/customers"
        maria = self.ok("POST", customers, {"name": "Maria", "credit_limit_cents": 5000}, status=201)[1]
        poor = self.ok("POST", customers, {"name": "Sem limite"}, status=201)[1]
        gone = self.ok("POST", customers, {"name": "Inativo", "credit_limit_cents": 9000, "active": False},
                       status=201)[1]
        account = self.ok("GET", f"{customers}/{maria['id']}/account")[1]
        self.assertEqual((0, 5000, 5000, []), (account["balance_cents"], account["credit_limit_cents"],
                                               account["available_cents"], account["entries"]))

        cash = ebase + "/cash-sessions"
        session = self.ok("POST", cash, {"opening_cents": 0}, status=201)[1]
        path, order = self.counter_order(orders, products["P1"])  # 45,90
        self.assertEqual("customer_required", self.pay(path, "FIADO", 4590, status=422)["error"])
        self.assertEqual("invalid_reference:customer_id",
                         self.pay(path, "FIADO", 4590, customer_id=str(uuid.uuid4()), status=422)["error"])
        self.assertEqual("invalid_field:customer_id",
                         self.pay(path, "PIX", 100, customer_id=maria["id"], status=422)["error"])
        self.assertEqual("credit_limit_exceeded",
                         self.pay(path, "FIADO", 4590, customer_id=poor["id"], status=422)["error"])
        self.assertEqual("customer_inactive",
                         self.pay(path, "FIADO", 4590, customer_id=gone["id"], status=422)["error"])
        order = self.pay(path, "FIADO", 4590, customer_id=maria["id"], note="paga sexta")
        self.assertEqual("paid", order["status"])
        self.assertEqual((maria["id"], "05"), (order["payments"][0]["customer_id"], order["payments"][0]["fiscal_code"]))

        account = self.ok("GET", f"{customers}/{maria['id']}/account")[1]
        self.assertEqual((4590, 410), (account["balance_cents"], account["available_cents"]))
        debit = account["entries"][0]
        self.assertEqual(("debit", 4590, 4590, order["id"], order["payments"][0]["id"], "FIADO", "paga sexta"),
                         (debit["kind"], debit["amount_cents"], debit["balance_cents"], debit["order_id"],
                          debit["payment_id"], debit["method_code"], debit["note"]))

        # Passaria do limite: 45,90 + 7,00 > 50,00. Parte no fiado e o resto em dinheiro vale.
        path2, _ = self.counter_order(orders, products["P2"])  # 7,00
        self.assertEqual("credit_limit_exceeded",
                         self.pay(path2, "FIADO", 700, customer_id=maria["id"], status=422)["error"])
        self.pay(path2, "FIADO", 410, customer_id=maria["id"])
        self.assertEqual("paid", self.pay(path2, "DIN", 290)["status"])

        # Recebimento: entra no caixa na forma usada e abate o saldo (50,00 → 30,00).
        self.assertEqual("invalid_field:payment_method_id",
                         self.receipt(ebase, maria["id"], "FIADO", 100, status=422)["error"])
        self.assertEqual("amount_exceeds_balance",
                         self.receipt(ebase, maria["id"], "DIN", 5001, status=422)["error"])
        self.receipt(ebase, maria["id"], "DIN", 0, status=422)
        key = uuid.uuid4().hex
        paid = self.receipt(ebase, maria["id"], "DIN", 2000, idempotency_key=key, note="parcial")
        self.assertEqual((3000, 2000), (paid["balance_cents"], paid["available_cents"]))
        credit = paid["entries"][0]
        self.assertEqual(("credit", 2000, 3000, "DIN", session["id"], None),
                         (credit["kind"], credit["amount_cents"], credit["balance_cents"], credit["method_code"],
                          credit["cash_session_id"], credit["order_id"]))
        # Reenvio do mesmo recebimento não duplica.
        again = self.receipt(ebase, maria["id"], "DIN", 2000, idempotency_key=key)
        self.assertEqual((3000, 3), (again["balance_cents"], len(again["entries"])))
        self.assertEqual(1, len(self.ok("GET", f"{customers}/{maria['id']}/account?limit=1")[1]["entries"]))
        self.ok("GET", f"{customers}/{maria['id']}/account?limit=0", status=422)

        # Saldos do fiado: quem deve ou tem limite, por nome, com o total a receber.
        balances = self.ok("GET", cbase + "/customer-accounts")[1]
        self.assertEqual(3000, balances["total_balance_cents"])
        self.assertEqual([("Inativo", 0, 9000), ("Maria", 3000, 2000)],
                         [(c["name"], c["balance_cents"], c["available_cents"]) for c in balances["data"]])
        _, waiter = self.member(ebase.rsplit("/", 1)[1], ["orders.read"])
        self.as_user(waiter, "GET", cbase + "/customer-accounts", status=403)

        # Fechamento: fiado não entra no caixa; o recebimento entra em dinheiro com o cliente.
        closed = self.ok("POST", f"{cash}/{session['id']}/close",
                         {"counted": [{"payment_method_id": self.pm["DIN"], "amount_cents": 2290}]},
                         headers={"If-Match": '"%d"' % self.ok("GET", f"{cash}/{session['id']}")[1]["version"]})[1]
        self.assertEqual([("DIN", 2290)], [(t["method_code"], t["expected_cents"]) for t in closed["totals"]])
        receipt_moves = [m for m in closed["movements"] if m["customer_id"]]
        self.assertEqual([("payment", 2000, maria["id"], None)],
                         [(m["kind"], m["amount_cents"], m["customer_id"], m["order_id"]) for m in receipt_moves])
        # Sem caixa aberto não recebe.
        self.assertEqual("cash_not_open", self.receipt(ebase, maria["id"], "DIN", 100, status=409)["error"])
        # Cliente de outra empresa: inexistente para esta filial.
        other_orders, _, _ = self.fixture()
        other_e, _ = self.bases(other_orders)
        self.receipt(other_e, maria["id"], "DIN", 100, status=404)


if __name__ == "__main__":
    unittest.main()
