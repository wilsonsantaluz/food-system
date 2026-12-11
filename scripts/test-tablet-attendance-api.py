"""Consumo, conta e chamados da mesa (Fase 9.5) contra a API real, em banco temporário.

Atendimento com itens e totais oficiais (desconto e taxa do fechamento, cancelados fora); chamados
garçom/conta/ajuda: um aberto por tipo e mesa (toques repetidos e simultâneos não duplicam),
atendimento obrigatório na escrita, conta só com comanda, cancelamento só do pendente e da própria
mesa; funcionário lista, confirma e resolve com permissões e isolamento entre filiais; revogação.
"""
import concurrent.futures
import importlib.util
import json
from pathlib import Path
import unittest
import uuid

_spec = importlib.util.spec_from_file_location("tablet_orders_api", Path(__file__).with_name("test-tablet-orders-api.py"))
tablet_orders = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(tablet_orders)

REQUESTS = "/v1/tablet/service-requests"


class _Shared:
    # Fora do namespace do módulo: o unittest não executa de novo os testes importados.
    cls = tablet_orders.TabletOrdersApiTests


class TabletAttendanceApiTests(unittest.TestCase):
    for _name in ("request", "sign_in", "ok", "tablet", "fixture", "terminal", "code", "pair", "identity", "db",
                  "setUp", "catalog", "setup_table", "employee", "attend", "open_order", "order", "submit",
                  "burger", "juice"):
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

    def state(self, secret):
        path = "/v1/tablet/attendance"
        if getattr(self, "last_code", None):  # comanda obrigatória: a conta vem do código do cartão
            path += "?tab_code=" + self.last_code
        code, _, body = self.tablet("GET", path, cookie=secret)
        self.assertEqual(200, code, body)
        return body

    def call(self, secret, kind, attendance_id=None, status=201, tab_code=None):
        payload = {"kind": kind, "attendance_id": attendance_id}
        if tab_code:
            payload["tab_code"] = tab_code
        code, _, body = self.tablet("POST", REQUESTS, payload, cookie=secret)
        self.assertEqual(status, code, body)
        return body

    def test_consumption_and_official_totals(self):
        units, unit, self.products, o, _, secret = self.setup_table()
        # Fase 9.7: terminal flutuante sem sessão iniciada não tem atendimento.
        initial = self.state(secret)
        self.assertEqual((None, []), (initial["attendance"], initial["requests"]))
        self.assertIsInstance(initial["self_open"], bool)
        order = self.open_order(unit)
        self.attend(secret, unit)
        self.ok("POST", f"{unit['base']}/orders/{order['id']}/items", {"product_id": self.products["SUCO"]}, status=201)
        cancelled = self.ok("POST", f"{unit['base']}/orders/{order['id']}/items", {"product_id": self.products["SUCO"]},
                            status=201)[1]["items"][-1]
        self.ok("POST", f"{unit['base']}/orders/{order['id']}/items/{cancelled['id']}/cancel", {})
        self.assertEqual(201, self.submit(secret, order["id"], [self.burger(o, ["Bacon"], note="sem cebola")])[0])
        attendance = self.state(secret)["attendance"]
        # Itens do atendente e do tablet, sem o cancelado; nada de usuários.
        main = [i for i in attendance["items"] if i["kind"] == "product"]
        self.assertEqual([("Suco", "staff", "pending"), ("Burger", "tablet", "sent")],
                         [(i["description"], i["origin"], i["status"]) for i in main])
        self.assertNotIn(cancelled["id"], [i["id"] for i in attendance["items"]])
        self.assertTrue(all("created_by" not in i for i in attendance["items"]))
        current = self.order(unit, order["id"])
        for key in ("subtotal_cents", "service_fee_cents", "discount_cents", "total_cents", "balance_cents"):
            self.assertEqual(current[key], attendance[key], key)
        self.assertEqual(900 + 3500, attendance["subtotal_cents"])
        self.assertEqual(0, attendance["paid_cents"])
        # Fechamento com desconto pelo funcionário: o tablet mostra os valores oficiais.
        closed = self.ok("POST", f"{unit['base']}/orders/{order['id']}/close",
                         {"discount_cents": 100, "discount_reason": "cortesia"},
                         headers={"If-Match": '"%d"' % current["version"]})[1]
        attendance = self.state(secret)["attendance"]
        self.assertEqual(("closing", 100, closed["total_cents"], closed["balance_cents"]),
                         (attendance["status"], attendance["discount_cents"], attendance["total_cents"],
                          attendance["balance_cents"]))

    def test_consumer_production_projection_and_partial_delivery(self):
        units, unit, self.products, o, _, secret = self.setup_table()
        order = self.open_order(unit)
        self.attend(secret, unit)
        # O produto passa a exigir preparo: a projeção do consumidor acompanha a cozinha.
        with self.db() as database:
            database.execute("UPDATE products SET requires_preparation=1 WHERE id=?", [self.products["BURGER"]])
        self.assertEqual(201, self.submit(secret, order["id"], [self.burger(o, quantity=2)])[0])

        state = self.state(secret)["attendance"]
        self.assertEqual("awaiting_preparation", state["production_status"])
        burger = next(item for item in state["items"] if item["description"] == "Burger")
        self.assertEqual(("awaiting_preparation", 0), (burger["production_status"], burger["delivered_quantity"]))
        for forbidden in ("actor", "reason", "sector", "terminal", "timeline", "events"):
            self.assertNotIn(forbidden, json.dumps(state).lower())

        board = self.ok("GET", f"{unit['base']}/production/board")[1]["data"]
        item = board[0]
        path = f"{unit['base']}/production/items/{item['id']}"
        started = self.ok("POST", path + "/start", headers={"If-Match": '"%d"' % item["version"]})[1]
        self.assertEqual("preparing", self.state(secret)["attendance"]["production_status"])
        ready = self.ok("POST", path + "/ready", headers={"If-Match": '"%d"' % started["version"]})[1]
        self.assertEqual("ready", self.state(secret)["attendance"]["production_status"])
        partial = self.ok("POST", path + "/deliver", {"quantity": 1},
                          headers={"If-Match": '"%d"' % ready["version"]})[1]
        state = self.state(secret)["attendance"]
        burger = next(item for item in state["items"] if item["description"] == "Burger")
        self.assertEqual(("partially_delivered", 1), (state["production_status"], burger["delivered_quantity"]))
        self.assertEqual("partially_delivered", burger["production_status"])
        self.ok("POST", path + "/deliver", {"quantity": 1},
                headers={"If-Match": '"%d"' % partial["version"]})
        state = self.state(secret)["attendance"]
        self.assertEqual("delivered", state["production_status"])
        self.assertEqual("delivered", next(item for item in state["items"]
                                           if item["description"] == "Burger")["production_status"])

    def test_service_requests_lifecycle(self):
        units, unit, self.products, o, _, secret = self.setup_table()
        base = unit["base"] + "/service-requests"
        # Sem sessão não há mesa associada: nenhum chamado é aberto pelo terminal flutuante.
        self.assertEqual("attendance_required", self.call(secret, "waiter", status=409)["error"])

        # O garçom inicia o atendimento; os chamados passam a usar a mesa da sessão.
        order = self.open_order(unit)
        self.attend(secret, unit)
        # Garçom e ajuda são da mesa (sem comanda); só a conta pede o código do cartão.
        waiter = self.call(secret, "waiter")
        self.assertEqual(("waiter", "pending", "1"),
                         (waiter["kind"], waiter["status"], waiter["table_identification"]))
        # Toque repetido devolve o mesmo chamado; toques simultâneos também.
        self.assertEqual(waiter["id"], self.call(secret, "waiter", status=200)["id"])
        with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
            codes = list(pool.map(lambda _: self.tablet("POST", REQUESTS,
                                                        {"kind": "help", "attendance_id": None},
                                                        cookie=secret)[0], range(6)))
        self.assertEqual(1, codes.count(201), codes)
        self.assertTrue(set(codes) <= {200, 201, 503}, codes)
        self.assertEqual(["waiter", "help"], [r["kind"] for r in self.state(secret)["requests"]])
        self.assertEqual(422, self.tablet("POST", REQUESTS, {"kind": "dance"}, cookie=secret)[0])
        self.assertEqual(400, self.tablet("POST", REQUESTS, {"kind": "waiter", "table_id": "x"}, cookie=secret)[0])

        # Atendimento de outra mesa/inexistente é recusado; a conta usa a comanda da sessão.
        self.assertEqual("required_field:tab_code", self.call(secret, "bill", status=422)["error"])
        self.assertEqual("tab_card_unknown", self.call(secret, "bill", tab_code="REST-099", status=422)["error"])
        bill = self.call(secret, "bill", tab_code=self.last_code)
        self.assertEqual((order["id"], order["number"]), (bill["attendance_id"], bill["order_number"]))

        # Funcionário: lista na ordem de chegada, confirma (visto) e resolve; a outra filial não vê.
        listed = self.ok("GET", base)[1]["data"]
        self.assertEqual(["waiter", "help", "bill"], [r["kind"] for r in listed])
        self.assertEqual("Salão Centro", listed[0]["room_name"])
        other = units[1]["base"] + "/service-requests"
        self.assertEqual([], self.ok("GET", other)[1]["data"])
        self.ok("POST", f"{other}/{waiter['id']}/acknowledge", status=404)
        seen = self.ok("POST", f"{base}/{waiter['id']}/acknowledge")[1]
        self.assertEqual("acknowledged", seen["status"])
        self.assertIsNotNone(seen["acknowledged_at"])
        self.assertTrue(seen["acknowledged_by_name"])
        self.assertEqual("service_request_closed", self.ok("POST", f"{base}/{waiter['id']}/acknowledge",
                                                           status=409)[1]["error"])
        # O consumidor desiste só do pendente (o visto já está com o atendente).
        code, _, body = self.tablet("POST", f"{REQUESTS}/{waiter['id']}/cancel", {}, cookie=secret)
        self.assertEqual((409, "service_request_not_pending"), (code, body["error"]))
        help_id = next(r["id"] for r in listed if r["kind"] == "help")
        code, _, body = self.tablet("POST", f"{REQUESTS}/{help_id}/cancel", {}, cookie=secret)
        self.assertEqual((200, "cancelled"), (code, body["status"]))
        # Tablet de outra mesa não cancela chamado alheio; sem CSRF, recusado.
        table2 = self.pair(self.code(unit, self.terminal(unit, 1))["code"])[0]
        self.assertEqual(404, self.tablet("POST", f"{REQUESTS}/{bill['id']}/cancel", {}, cookie=table2)[0])
        self.assertEqual([], self.state(table2)["requests"])
        resolved = self.ok("POST", f"{base}/{waiter['id']}/resolve")[1]
        self.assertEqual("resolved", resolved["status"])
        self.assertTrue(resolved["resolved_by_name"])
        self.assertEqual(["bill"], [r["kind"] for r in self.state(secret)["requests"]])
        self.assertEqual(["bill"], [r["kind"] for r in self.ok("GET", base)[1]["data"]])
        self.assertEqual(3, len(self.ok("GET", base + "?status=all")[1]["data"]))  # garçom, ajuda, conta
        self.ok("GET", base + "?status=x", status=400)
        # Resolvido: um novo chamado do mesmo tipo pode ser aberto.
        self.assertNotEqual(waiter["id"], self.call(secret, "waiter")["id"])
        with self.db() as connection:
            rows = connection.execute("SELECT action FROM audit_events WHERE action LIKE '%service_requests%' "
                                      "AND establishment_id = ?", [unit["id"]]).fetchall()
            actions = [r[0] for r in rows]
            for action in ("tablet.service_requests.waiter", "tablet.service_requests.bill",
                           "tablet.service_requests.cancel", "service_requests.acknowledge", "service_requests.resolve"):
                self.assertIn(action, actions)

        # Atendimento encerrado: o chamado da conta antiga não aparece para a próxima pessoa.
        current = self.order(unit, order["id"])
        self.ok("POST", f"{unit['base']}/orders/{order['id']}/cancel", {"reason": "mesa liberada"},
                headers={"If-Match": '"%d"' % current["version"]})
        self.assertEqual([], self.state(secret)["requests"])
        self.assertIn("bill", [r["kind"] for r in self.ok("GET", base)[1]["data"]])

        # Permissões: leitura não escreve; sem permissão não lista; revogação encerra o tablet.
        token = tablet_orders.terminals.TerminalsApiTests.member(self, unit["company"]["id"], unit["id"],
                                                                 ["service_requests.read"])
        self.assertEqual(200, self.request("GET", base, token=token)[0])
        self.assertEqual(403, self.request("POST", f"{base}/{bill['id']}/resolve", token=token)[0])
        nobody = tablet_orders.terminals.TerminalsApiTests.member(self, unit["company"]["id"], unit["id"],
                                                                  ["orders.read"])
        self.assertEqual(403, self.request("GET", base, token=nobody)[0])
        terminal_id = self.identity(secret)[1]["terminal_id"]
        self.ok("POST", f"{unit['terminals']}/{terminal_id}/revoke")
        self.assertEqual(401, self.tablet("GET", "/v1/tablet/attendance", cookie=secret)[0])
        self.assertEqual(401, self.tablet("POST", REQUESTS, {"kind": "waiter"}, cookie=secret)[0])


if __name__ == "__main__":
    unittest.main(verbosity=2)
