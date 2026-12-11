"""Cartão-comanda (código impresso, ex.: REST-001) contra a API real, em banco temporário.

Cadastro com código normalizado e chave comparável (sem separadores nem zeros à esquerda), recusa de
duplicado, cadastro em faixa idempotente, conferência do código digitado (livre, inativo, desconhecido
com sugestão de código parecido) e permissão. O estado "em uso" depende da comanda gravar o cartão
(próxima fatia) e ainda não é coberto aqui.

Reaproveita a fixture de test-orders-api.py e test-cash-api.py. Nunca usa o banco real.
"""
import importlib.util
from pathlib import Path
import unittest
from urllib.parse import quote

_spec = importlib.util.spec_from_file_location("test_cash_api", Path(__file__).with_name("test-cash-api.py"))
cash_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cash_api)


class TabCardsApiTests(unittest.TestCase):
    setUpClass = classmethod(cash_api.CashApiTests.setUpClass.__func__)
    tearDownClass = classmethod(cash_api.CashApiTests.tearDownClass.__func__)
    request = cash_api.CashApiTests.request
    sign_in = cash_api.CashApiTests.sign_in
    setUp = cash_api.CashApiTests.setUp
    ok = cash_api.CashApiTests.ok
    fixture = cash_api.CashApiTests.fixture
    as_user = cash_api.CashApiTests.as_user
    member = cash_api.CashApiTests.member

    def base(self):
        orders, _, _ = self.fixture()
        return orders.rsplit("/orders", 1)[0]

    def card(self, ebase, code, status=201):
        return self.ok("POST", ebase + "/tab-cards", {"code": code}, status=status)[1]

    def check(self, ebase, code):
        return self.ok("GET", f"{ebase}/tab-card-check?code={quote(code)}")[1]

    def test_register_normalizes_and_blocks_the_same_card_twice(self):
        ebase = self.base()
        saved = self.card(ebase, "  rest-001 ")
        self.assertEqual(("REST-001", "REST1"), (saved["code"], saved["code_key"]))
        # o mesmo cartão escrito de outro jeito é duplicado
        for again in ("REST-1", "rest-01", "Rest001"):
            self.assertEqual("duplicate_record", self.card(ebase, again, status=409)["error"], again)
        # só números diferentes são cartões diferentes
        self.card(ebase, "REST-010")
        self.card(ebase, "REST-100")
        # sem letra nem dígito não dá para conferir o que o cliente digita
        self.assertEqual("invalid_field:code", self.card(ebase, " - ", status=422)["error"])
        self.assertEqual("invalid_field:code", self.card(ebase, "REST 001", status=422)["error"])
        self.assertIn(self.card(ebase, "", status=422)["error"], ("required_field:code", "invalid_field:code"))
        listed = self.ok("GET", ebase + "/tab-cards")[1]
        self.assertEqual(["REST-001", "REST-010", "REST-100"], [c["code"] for c in listed["data"]])
        found = self.ok("GET", ebase + "/tab-cards?q=rest-01")[1]
        self.assertEqual(["REST-010"], [c["code"] for c in found["data"]])

    def test_change_recomputes_key_and_delete_frees_the_code(self):
        ebase = self.base()
        saved = self.card(ebase, "MESA-5")
        url = f"{ebase}/tab-cards/{saved['id']}"
        changed = self.ok("PUT", url, {"code": "mesa-05b", "active": True},
                          headers={"If-Match": '"%d"' % saved["version"]})[1]
        self.assertEqual(("MESA-05B", "MESA05B"), (changed["code"], changed["code_key"]))
        self.ok("DELETE", url, headers={"If-Match": '"%d"' % changed["version"]}, status=204)
        self.card(ebase, "MESA-05B")

    def test_batch_is_idempotent_and_validates_the_range(self):
        ebase = self.base()
        url = ebase + "/tab-card-batches"
        first = self.ok("POST", url, {"prefix": "mesa-", "from_number": 1, "to_number": 20, "width": 3}, status=201)[1]
        self.assertEqual({"created": 20, "skipped": 0}, first)
        again = self.ok("POST", url, {"prefix": "MESA-", "from_number": 10, "to_number": 25, "width": 3}, status=201)[1]
        self.assertEqual({"created": 5, "skipped": 11}, again)
        self.assertEqual(25, self.ok("GET", ebase + "/tab-cards?page_size=5")[1]["meta"]["total"])
        self.assertEqual("invalid_field:to", self.ok(
            "POST", url, {"prefix": "X", "from_number": 5, "to_number": 4}, status=422)[1]["error"])
        self.assertEqual("invalid_field:to", self.ok(
            "POST", url, {"prefix": "X", "from_number": 1, "to_number": 501}, status=422)[1]["error"])
        self.assertEqual("invalid_field:prefix", self.ok(
            "POST", url, {"prefix": "A B", "from_number": 1, "to_number": 2}, status=422)[1]["error"])
        self.assertEqual("required_field:to_number", self.ok(
            "POST", url, {"prefix": "X", "from_number": 1}, status=422)[1]["error"])

    def test_check_tells_free_inactive_and_unknown_with_suggestions(self):
        ebase = self.base()
        self.ok("POST", ebase + "/tab-card-batches", {"prefix": "REST-", "from_number": 1, "to_number": 5}, status=201)
        # o cliente escreve de outro jeito e ainda assim acha o cartão
        for typed in ("REST-001", "rest 1", "rest001", " Rest-01 "):
            got = self.check(ebase, typed)
            self.assertEqual(("free", "REST-001"), (got["state"], got["code"]), typed)
        # engano de uma letra ou de uma posição: não existe, mas sugere o parecido
        for typed in ("RSET-001", "REXT-001", "REST-0011"):
            got = self.check(ebase, typed)
            self.assertEqual("unknown", got["state"], typed)
            self.assertEqual(["REST-001"], got["suggestions"], typed)
        far = self.check(ebase, "ZZZZ-9")
        self.assertEqual(("unknown", []), (far["state"], far["suggestions"]))
        self.assertEqual("unknown", self.check(ebase, "")["state"])
        # cartão inativo não vale e não é sugerido
        card = [c for c in self.ok("GET", ebase + "/tab-cards")[1]["data"] if c["code"] == "REST-002"][0]
        self.ok("PUT", f"{ebase}/tab-cards/{card['id']}", {"code": "REST-002", "active": False},
                headers={"If-Match": '"%d"' % card["version"]})
        self.assertEqual("inactive", self.check(ebase, "rest-2")["state"])
        self.assertEqual([], self.check(ebase, "RSET-002")["suggestions"])

    def test_other_branch_cards_and_missing_permission(self):
        ebase = self.base()
        other = self.base()
        self.card(ebase, "UNICO-1")
        # a mesma chave em outra filial é outro cartão
        self.card(other, "UNICO-1")
        self.assertEqual("unknown", self.check(other, "UNICO-2")["state"])
        # quem só lê (sem floor.write) consulta e confere, mas não cadastra nem gera faixa
        establishment = ebase.rsplit("/", 1)[1]
        _, reader = self.member(establishment, ["floor.read"])
        self.as_user(reader, "GET", f"{ebase}/tab-cards")
        self.assertEqual("free", self.as_user(reader, "GET", f"{ebase}/tab-card-check?code=unico1")[1]["state"])
        self.as_user(reader, "POST", ebase + "/tab-cards", {"code": "NOVO-1"}, status=403)
        self.as_user(reader, "POST", ebase + "/tab-card-batches",
                     {"prefix": "N", "from_number": 1, "to_number": 3}, status=403)

    def test_pdv_opens_the_comanda_by_card_code(self):
        """PDV: POST /orders com tab_code abre (ou retoma) a comanda do cartão; mesa é opcional."""
        orders, products, tables = self.fixture()
        ebase = orders.rsplit("/orders", 1)[0]
        self.ok("POST", ebase + "/tab-card-batches", {"prefix": "REST-", "from_number": 1, "to_number": 4,
                                                      "width": 3}, status=201)
        # sem mesa: venda de balcão com o código (nome da comanda = código)
        counter = self.ok("POST", orders, {"channel": "counter", "tab_code": "rest 1"}, status=201)[1]
        self.assertEqual(("REST-001", "counter", None), (counter["tab_name"], counter["channel"],
                                                         counter["table_id"]))
        self.assertTrue(counter["tab_card_id"])
        # o mesmo cartão escrito de outro jeito retoma a comanda aberta, sem duplicar
        again = self.ok("POST", orders, {"channel": "counter", "tab_code": "REST-1"}, status=201)[1]
        self.assertEqual(counter["id"], again["id"])
        # no salão, com mesa: a comanda nasce na mesa; o cartão em uso vai para a mesa pedida
        salon = self.ok("POST", orders, {"channel": "salon", "table_id": tables[0], "tab_code": "REST-002"},
                        status=201)[1]
        self.assertEqual((tables[0], "REST-002"), (salon["table_id"], salon["tab_name"]))
        moved = self.ok("POST", orders, {"channel": "salon", "table_id": tables[1], "tab_code": "REST-002"},
                         status=201)[1]
        self.assertEqual((salon["id"], tables[1]), (moved["id"], moved["table_id"]))
        # recusas: cartão inexistente (com sugestão), inativo, e entrega não usa cartão
        got = self.ok("POST", orders, {"channel": "counter", "tab_code": "RSET-001"}, status=422)[1]
        self.assertEqual(("tab_card_unknown", ["REST-001"]), (got["error"], got["suggestions"]))
        card = [c for c in self.ok("GET", ebase + "/tab-cards")[1]["data"] if c["code"] == "REST-003"][0]
        self.ok("PUT", f"{ebase}/tab-cards/{card['id']}", {"code": "REST-003", "active": False},
                headers={"If-Match": '"%d"' % card["version"]})
        self.assertEqual("tab_card_inactive",
                         self.ok("POST", orders, {"channel": "counter", "tab_code": "REST-003"}, status=422)[1]["error"])
        self.assertEqual("invalid_field:tab_code",
                         self.ok("POST", orders, {"channel": "delivery", "tab_code": "REST-004"}, status=422)[1]["error"])
        # as recusas não criaram nada: só as duas comandas por cartão estão abertas
        active = self.ok("GET", orders + "?status=active")[1]["data"]
        self.assertEqual({"REST-001", "REST-002"}, {o["tab_name"] for o in active})


if __name__ == "__main__":
    unittest.main()
