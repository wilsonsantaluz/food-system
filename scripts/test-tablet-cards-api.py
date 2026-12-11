"""Cartão-comanda no tablet (código digitado ao confirmar) contra a API real, em banco temporário.

Com cartões cadastrados na filial: o envio do carrinho e o pedido de conta exigem o código; código
livre abre a comanda na mesa do tablet (nome = código), código com comanda aberta acrescenta nela e a
traz para a mesa atual; código inexistente ou inativo é recusado com sugestão do cadastrado parecido;
a conferência do tablet não revela dados de outras comandas; a conta só aparece com o código; o reenvio
com a mesma chave não duplica. Sem cartões o tablet não envia nada (não há mais fluxo pela comanda da sessão). Nunca usa o banco real.
"""
import importlib.util
from pathlib import Path
import unittest
import uuid

_spec = importlib.util.spec_from_file_location("test_tablet_orders_api", Path(__file__).with_name("test-tablet-orders-api.py"))
tablet_orders = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(tablet_orders)

SUBMIT = "/v1/tablet/orders/submissions"
REQUESTS = "/v1/tablet/service-requests"
CHECK = "/v1/tablet/tab-cards/check"


class _Shared:
    cls = tablet_orders.TabletOrdersApiTests


class TabletCardsApiTests(unittest.TestCase):
    for _name in ("request", "sign_in", "ok", "tablet", "tablet_raw", "fixture", "terminal", "code", "pair",
                  "identity", "db", "setUp", "catalog", "setup_table", "employee", "attend", "juice", "order"):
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

    # ---- auxiliares -------------------------------------------------------------------------

    def ready(self, cards=5):
        """Mesa atendida pelo garçom, cardápio e cartões REST-001..REST-00N cadastrados."""
        units, unit, self.products, _, _, secret = self.setup_table()
        self.attend(secret, unit)
        if cards:
            self.ok("POST", unit["base"] + "/tab-card-batches",
                    {"prefix": "REST-", "from_number": 1, "to_number": cards, "width": 3}, status=201)
        return unit, secret

    def submit(self, secret, code=None, items=None, key=None, attendance_id=None, status=201):
        body = {"idempotency_key": key or str(uuid.uuid4()), "attendance_id": attendance_id,
                "items": items or [self.juice()]}
        if code is not None:
            body["tab_code"] = code
        got, _, payload = self.tablet("POST", SUBMIT, body, cookie=secret)
        self.assertEqual(status, got, payload)
        return payload

    def open_orders(self, unit):
        got = self.ok("GET", unit["base"] + "/orders?status=active")[1]["data"]
        return {o["id"]: o for o in got}

    def check(self, secret, code):
        got, _, payload = self.tablet("POST", CHECK, {"code": code}, cookie=secret)
        self.assertEqual(200, got, payload)
        return payload

    def card_id(self, unit, code):
        return [c for c in self.ok("GET", unit["base"] + "/tab-cards")[1]["data"] if c["code"] == code][0]["id"]

    # ---- cenários ---------------------------------------------------------------------------

    def test_code_opens_comanda_then_adds_to_it(self):
        unit, secret = self.ready()
        base = len(self.open_orders(unit))
        first = self.submit(secret, "rest 1")
        order = self.order(unit, first["attendance_id"])
        # o código vira o nome da comanda e fica gravado o cartão; a mesa é a do tablet
        self.assertEqual(("REST-001", self.card_id(unit, "REST-001"), unit["tables"][0]["id"]),
                         (order["tab_name"], order["tab_card_id"], order["table_id"]))
        self.assertEqual(1, len(order["items"]))
        # outro cartão na mesma mesa: outra comanda, outra conta
        second = self.submit(secret, "REST-002")
        self.assertNotEqual(first["attendance_id"], second["attendance_id"])
        # o mesmo cartão escrito de outro jeito volta à comanda dele
        again = self.submit(secret, "Rest-001", [self.juice(2)])
        self.assertEqual(first["attendance_id"], again["attendance_id"])
        self.assertEqual(2, len(self.order(unit, first["attendance_id"])["items"]))
        self.assertEqual(base + 2, len(self.open_orders(unit)))

    def test_code_is_required_and_wrong_codes_are_refused_with_suggestions(self):
        unit, secret = self.ready()
        got = self.submit(secret, None, status=422)
        self.assertEqual("required_field:tab_code", got["error"])
        got = self.submit(secret, "REST-009", status=422)
        self.assertEqual(("tab_card_unknown", []), (got["error"], got["suggestions"]))
        for typed in ("RSET-001", "REXT-001", "REST-0011"):
            got = self.submit(secret, typed, status=422)
            self.assertEqual(("tab_card_unknown", ["REST-001"]), (got["error"], got["suggestions"]), typed)
        # cartão inativo não vale
        card = [c for c in self.ok("GET", unit["base"] + "/tab-cards")[1]["data"] if c["code"] == "REST-003"][0]
        self.ok("PUT", f"{unit['base']}/tab-cards/{card['id']}", {"code": "REST-003", "active": False},
                headers={"If-Match": '"%d"' % card["version"]})
        self.assertEqual("tab_card_inactive", self.submit(secret, "rest-3", status=422)["error"])
        # nada foi criado pelas recusas
        self.assertFalse([o for o in self.open_orders(unit).values() if o["tab_name"] in ("REST-009", "REST-003")])

    def test_without_cards_the_tablet_cannot_send(self):
        # Comanda obrigatória: não existe mais o fluxo antigo pela comanda da sessão da mesa.
        unit, secret = self.ready(cards=0)
        base = self.ok("GET", unit["base"] + "/orders?status=active")[1]["data"]
        # enviar pela comanda da sessão (attendance_id) sem código é recusado
        got, _, body = self.tablet("POST", SUBMIT, {
            "idempotency_key": str(uuid.uuid4()), "attendance_id": base[0]["id"] if base else None,
            "items": [self.juice()]}, cookie=secret)
        self.assertEqual((422, "required_field:tab_code"), (got, body["error"]))
        # com código, mas sem nenhum cartão cadastrado, também não passa
        self.assertEqual("tab_card_unknown", self.submit(secret, "REST-001", status=422)["error"])
        # o tablet avisa que o código é necessário mesmo sem cartões
        got, _, body = self.tablet("GET", "/v1/tablet/attendance", cookie=secret)
        self.assertEqual((200, True), (got, body["tab_code_required"]))

    def test_comanda_follows_the_card_to_another_table(self):
        unit, secret = self.ready()
        first = self.submit(secret, "REST-001")
        self.assertEqual(unit["tables"][0]["id"], self.order(unit, first["attendance_id"])["table_id"])
        # o cliente muda de mesa; o garçom assume a outra mesa no tablet e o cartão traz a comanda junto
        self.attend(secret, unit, table_index=1)
        moved = self.submit(secret, "rest-001")
        self.assertEqual(first["attendance_id"], moved["attendance_id"])
        order = self.order(unit, first["attendance_id"])
        self.assertEqual(unit["tables"][1]["id"], order["table_id"])
        self.assertEqual(2, len(order["items"]))

    def test_check_tells_state_without_leaking_other_comandas(self):
        unit, secret = self.ready()
        self.submit(secret, "REST-001")
        free = self.check(secret, "rest 2")
        self.assertEqual(("free", "REST-002"), (free["state"], free["code"]))
        used = self.check(secret, "REST-1")
        self.assertEqual(("in_use", "REST-001"), (used["state"], used["code"]))
        # só estado e código: nada da comanda (mesa, itens, valores)
        self.assertEqual({"state", "code", "suggestions"}, set(used))
        unknown = self.check(secret, "RSET-001")
        self.assertEqual(("unknown", ["REST-001"]), (unknown["state"], unknown["suggestions"]))
        self.assertEqual("unknown", self.check(secret, "")["state"])

    def test_bill_and_attendance_need_the_code(self):
        unit, secret = self.ready()
        first = self.submit(secret, "REST-001")
        # pedido de conta: sem código recusa; garçom/ajuda não precisam de comanda
        got, _, body = self.tablet("POST", REQUESTS, {"kind": "bill", "attendance_id": None}, cookie=secret)
        self.assertEqual((422, "required_field:tab_code"), (got, body["error"]))
        self.assertEqual(201, self.tablet("POST", REQUESTS, {"kind": "waiter", "attendance_id": None},
                                          cookie=secret)[0])
        # cartão livre não tem conta a pedir
        got, _, body = self.tablet("POST", REQUESTS, {"kind": "bill", "attendance_id": None, "tab_code": "REST-004"},
                                   cookie=secret)
        self.assertEqual((409, "attendance_required"), (got, body["error"]))
        got, _, body = self.tablet("POST", REQUESTS, {"kind": "bill", "attendance_id": None, "tab_code": "REST-000"},
                                   cookie=secret)
        self.assertEqual((422, "tab_card_unknown"), (got, body["error"]))
        got, _, body = self.tablet("POST", REQUESTS, {"kind": "bill", "attendance_id": None, "tab_code": "rest 1"},
                                   cookie=secret)
        self.assertEqual((201, first["attendance_id"]), (got, body["attendance_id"]))
        # a conta: sem código nada aparece e avisa que o código é necessário; com código vem a da comanda
        got, _, body = self.tablet("GET", "/v1/tablet/attendance", cookie=secret)
        self.assertEqual((200, None, True), (got, body["attendance"], body["tab_code_required"]))
        got, _, body = self.tablet("GET", "/v1/tablet/attendance?tab_code=REST-001", cookie=secret)
        self.assertEqual((200, first["attendance_id"]), (got, body["attendance"]["id"]))
        self.assertEqual(1, len(body["attendance"]["items"]))
        got, _, body = self.tablet("GET", "/v1/tablet/attendance?tab_code=REST-009", cookie=secret)
        self.assertEqual((422, "tab_card_unknown"), (got, body["error"]))

    def test_resend_is_idempotent_and_tied_to_the_code(self):
        unit, secret = self.ready()
        key = str(uuid.uuid4())
        first = self.submit(secret, "REST-001", key=key)
        again = self.submit(secret, "rest 1", key=key, status=200)
        self.assertEqual(first["attendance_id"], again["attendance_id"])
        self.assertEqual(1, len(self.order(unit, first["attendance_id"])["items"]))
        # a mesma chave com outro cartão é reaproveitamento indevido
        self.assertEqual("idempotency_key_reused", self.submit(secret, "REST-002", key=key, status=409)["error"])
        # código e comanda da sessão ao mesmo tempo não fazem sentido
        got = self.submit(secret, "REST-001", attendance_id=first["attendance_id"], status=422)
        self.assertEqual("invalid_field:tab_code", got["error"])


if __name__ == "__main__":
    unittest.main()
