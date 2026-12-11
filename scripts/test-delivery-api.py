"""Delivery e retirada (Fase 4) contra a API real: regiões de entrega, pedido de entrega com
cliente, endereço copiado e taxa no total, etapas com entregador, retirada com "finalizar ao pagar".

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


class DeliveryApiTests(unittest.TestCase):
    setUpClass = classmethod(cash_api.CashApiTests.setUpClass.__func__)
    tearDownClass = classmethod(cash_api.CashApiTests.tearDownClass.__func__)
    request = cash_api.CashApiTests.request
    sign_in = cash_api.CashApiTests.sign_in
    setUp = cash_api.CashApiTests.setUp
    ok = cash_api.CashApiTests.ok
    fixture = cash_api.CashApiTests.fixture
    pay = cash_api.CashApiTests.pay
    member = cash_api.CashApiTests.member

    def delivery_fixture(self):
        """Fixture de pedidos + cardápio e preços do delivery, regiões e clientes com endereço."""
        orders, products, tables = self.fixture()
        ebase = orders.rsplit("/orders", 1)[0]
        company = self.ok("GET", "/v1/establishments/" + ebase.rsplit("/", 1)[1])[1]["company_id"]
        cbase = "/v1/companies/" + company
        menu = self.ok("POST", ebase + "/menus", {"name": "Delivery", "channel": "delivery"}, status=201)[1]
        for code, cents in [("P1", 4990), ("P2", 800)]:
            self.ok("POST", ebase + "/menu-items", {"menu_id": menu["id"], "product_id": products[code]}, status=201)
            self.ok("POST", ebase + "/prices", {"product_id": products[code], "channel": "delivery",
                                                 "valid_from": "2020-01-01T00:00:00Z", "amount_cents": cents},
                    status=201)
        zones = ebase + "/delivery-zones"
        z = {"centro": self.ok("POST", zones, {"description": "Centro", "fee_cents": 800, "estimated_minutes": 40},
                               status=201)[1],
             "bairro": self.ok("POST", zones, {"description": "Bairro", "fee_cents": 1200}, status=201)[1],
             "longe": self.ok("POST", zones, {"description": "Longe", "fee_cents": 1500, "active": False},
                              status=201)[1]}
        customers = cbase + "/customers"
        maria = self.ok("POST", customers, {"name": "Maria Souza", "phone": "11999990000"}, status=201)[1]
        joao = self.ok("POST", customers, {"name": "João Lima"}, status=201)[1]
        addresses = cbase + "/customer-addresses"
        home = self.ok("POST", addresses, {"customer_id": maria["id"], "street": "Rua A", "number": "10",
                                           "district": "Centro", "city": "São Paulo", "state": "SP",
                                           "reference": "portão azul", "is_primary": True}, status=201)[1]
        other = self.ok("POST", addresses, {"customer_id": joao["id"], "street": "Rua B", "city": "São Paulo",
                                            "state": "SP"}, status=201)[1]
        return dict(orders=orders, products=products, tables=tables, ebase=ebase, cbase=cbase, zones=z,
                    maria=maria, joao=joao, home=home, other=other, addresses=addresses)

    def test_delivery_zones_resource(self):
        f = self.delivery_fixture()
        zones = f["ebase"] + "/delivery-zones"
        self.assertEqual((800, 40, True), (f["zones"]["centro"]["fee_cents"], f["zones"]["centro"]["estimated_minutes"],
                                          f["zones"]["centro"]["active"]))
        self.assertEqual(0, f["zones"]["bairro"]["estimated_minutes"])
        self.ok("POST", zones, {"description": "centro", "fee_cents": 100}, status=409)  # nome único na filial
        for body, field in [({"description": "X", "fee_cents": -1}, "fee_cents"),
                            ({"description": "X", "fee_cents": 1000000}, "fee_cents"),
                            ({"description": "X", "fee_cents": 1, "estimated_minutes": 1441}, "estimated_minutes")]:
            self.assertEqual("invalid_field:" + field, self.ok("POST", zones, body, status=422)[1]["error"])
        listed = self.ok("GET", zones + "?q=bai")[1]["data"]
        self.assertEqual(["Bairro"], [z["description"] for z in listed])

    def test_delivery_order_cycle(self):
        f = self.delivery_fixture()
        orders, z = f["orders"], f["zones"]
        courier, _ = self.member(f["ebase"].rsplit("/", 1)[1], ["orders.read"])
        base = {"channel": "delivery", "customer_id": f["maria"]["id"], "address_id": f["home"]["id"],
                "delivery_zone_id": z["centro"]["id"]}
        # Entrega exige cliente, endereço do próprio cliente e região ativa da filial.
        for drop, error in [("customer_id", "required_field:customer_id"), ("address_id", "required_field:address_id"),
                            ("delivery_zone_id", "required_field:delivery_zone_id")]:
            body = {k: v for k, v in base.items() if k != drop}
            self.assertEqual(error, self.ok("POST", orders, body, status=422)[1]["error"])
        for change, error in [({"address_id": f["other"]["id"]}, "invalid_reference:address_id"),
                              ({"delivery_zone_id": z["longe"]["id"]}, "delivery_zone_inactive"),
                              ({"delivery_zone_id": str(uuid.uuid4())}, "invalid_reference:delivery_zone_id"),
                              ({"table_id": f["tables"][0]}, "invalid_field:table_id"),
                              ({"scheduled_for": "amanhã"}, "invalid_field:scheduled_for"),
                              ({"courier_id": str(uuid.uuid4())}, "invalid_reference:courier_id")]:
            self.assertEqual(error, self.ok("POST", orders, dict(base, **change), status=422)[1]["error"])
        order = self.ok("POST", orders, dict(base, scheduled_for="2030-05-01T19:30:00-03:00", note="sem cebola",
                                             attendant_id=courier["id"]), status=201)[1]
        self.assertEqual(("delivery", "open", "started", 0), (order["channel"], order["status"], order["stage"],
                                                              order["service_fee_bps"]))
        self.assertEqual((800, 800, 40), (order["delivery_fee_cents"], order["total_cents"], order["estimated_minutes"]))
        self.assertEqual(("Maria Souza", "11999990000"), (order["customer_name"], order["customer_phone"]))
        self.assertEqual(("Rua A", "10", "portão azul", "SP"),
                         tuple(order["delivery_address"][k] for k in ("street", "number", "reference", "state")))
        self.assertEqual(("2030-05-01T22:30:00Z", "sem cebola", courier["id"], "Centro"),
                         (order["scheduled_for"], order["note"], order["attendant_id"], order["delivery_zone_description"]))
        self.assertEqual(["started"], [s["stage"] for s in order["stages"]])
        path = f"{orders}/{order['id']}"
        # O endereço fica copiado: mudar o cadastro depois não altera o pedido.
        self.ok("PUT", f"{f['addresses']}/{f['home']['id']}", {"customer_id": f["maria"]["id"], "street": "Rua Nova",
                                                               "city": "São Paulo", "state": "SP", "active": True},
                headers={"If-Match": '"1"'})
        self.assertEqual("Rua A", self.ok("GET", path)[1]["delivery_address"]["street"])
        # Itens com o cardápio e os preços do delivery; sem taxa de serviço.
        order = self.ok("POST", path + "/items", {"product_id": f["products"]["P1"]}, status=201)[1]
        self.assertEqual((4990, 0, 5790), (order["subtotal_cents"], order["service_fee_cents"], order["total_cents"]))
        self.assertEqual("product_not_in_menu",
                         self.ok("POST", path + "/items", {"product_id": f["products"]["P3"]}, status=422)[1]["error"])
        # Trocar a região atualiza a taxa (If-Match obrigatório).
        self.ok("POST", path + "/details", {"delivery_zone_id": z["bairro"]["id"]}, status=428)
        order = self.ok("POST", path + "/details", {"delivery_zone_id": z["bairro"]["id"], "note": None},
                        headers={"If-Match": '"%d"' % order["version"]})[1]
        self.assertEqual((1200, 6190, 0, None), (order["delivery_fee_cents"], order["total_cents"],
                                                 order["estimated_minutes"], order["note"]))
        self.assertEqual("Rua A", order["delivery_address"]["street"])  # campo ausente mantém o valor
        # Trocar o cliente exige o endereço do novo cliente.
        self.assertEqual("required_field:address_id",
                         self.ok("POST", path + "/details", {"customer_id": f["joao"]["id"]}, status=422,
                                 headers={"If-Match": '"%d"' % order["version"]})[1]["error"])
        # Etapas: só avançam; em rota com entregador.
        order = self.ok("POST", path + "/stage", {"stage": "preparing"})[1]
        self.assertEqual("invalid_stage_transition",
                         self.ok("POST", path + "/stage", {"stage": "started"}, status=409)[1]["error"])
        self.assertEqual("invalid_field:stage",
                         self.ok("POST", path + "/stage", {"stage": "picked_up"}, status=422)[1]["error"])
        self.assertEqual("invalid_field:stage", self.ok("POST", path + "/stage", {"stage": "x"}, status=422)[1]["error"])
        order = self.ok("POST", path + "/stage", {"stage": "dispatched", "courier_id": courier["id"]})[1]
        self.assertEqual(("dispatched", courier["id"]), (order["stage"], order["courier_id"]))
        self.assertEqual([("started", None), ("preparing", None), ("dispatched", courier["id"])],
                         [(s["stage"], s["courier_id"]) for s in order["stages"]])
        # Fechamento: o desconto pode cobrir a taxa de entrega, nunca passar do total.
        tag = {"If-Match": '"%d"' % order["version"]}
        self.assertEqual("discount_exceeds_total",
                         self.ok("POST", path + "/close", {"discount_cents": 6191, "discount_reason": "teste"},
                                 status=422, headers=tag)[1]["error"])
        order = self.ok("POST", path + "/close", {"discount_cents": 190, "discount_reason": "cupom"}, headers=tag)[1]
        self.assertEqual(("closing", 6000), (order["status"], order["total_cents"]))
        self.assertEqual("order_not_open",
                         self.ok("POST", path + "/details", {"note": "x"}, status=409,
                                 headers={"If-Match": '"%d"' % order["version"]})[1]["error"])
        # O entregador volta com o dinheiro: pago sem "finalizar ao pagar" continua em rota.
        self.ok("POST", f["ebase"] + "/cash-sessions", {"opening_cents": 0}, status=201)
        order = self.pay(path, "DIN", 6000)
        self.assertEqual(("paid", "dispatched"), (order["status"], order["stage"]))
        order = self.ok("POST", path + "/stage", {"stage": "delivered"})[1]
        self.assertEqual("delivered", order["stage"])
        self.assertEqual("invalid_stage_transition",
                         self.ok("POST", path + "/stage", {"stage": "delivered"}, status=409)[1]["error"])
        # Filtro por canal na lista.
        self.ok("POST", orders, {"channel": "counter"}, status=201)
        listed = self.ok("GET", orders + "?channel=delivery")[1]["data"]
        self.assertEqual([order["id"]], [o["id"] for o in listed])
        self.assertEqual(("delivery", 1200, "delivered"), (listed[0]["channel"], listed[0]["delivery_fee_cents"],
                                                           listed[0]["stage"]))
        self.assertEqual("invalid_field:channel", self.ok("GET", orders + "?channel=ifood", status=422)[1]["error"])

    def test_pickup_finish_on_payment(self):
        f = self.delivery_fixture()
        orders = f["orders"]
        # Retirada: cliente opcional; endereço, região e entregador só na entrega.
        for change, field in [({"address_id": f["home"]["id"]}, "address_id"),
                              ({"delivery_zone_id": f["zones"]["centro"]["id"]}, "delivery_zone_id"),
                              ({"courier_id": str(uuid.uuid4())}, "courier_id")]:
            self.assertEqual("invalid_field:" + field,
                             self.ok("POST", orders, dict({"channel": "pickup"}, **change), status=422)[1]["error"])
        order = self.ok("POST", orders, {"channel": "pickup", "customer_id": f["joao"]["id"],
                                         "finish_on_payment": True}, status=201)[1]
        self.assertEqual(("started", True, 0, None, None),
                         (order["stage"], order["finish_on_payment"], order["delivery_fee_cents"],
                          order["delivery_address"], order["estimated_minutes"]))
        path = f"{orders}/{order['id']}"
        self.ok("POST", path + "/items", {"product_id": f["products"]["P2"], "quantity": 2}, status=201)
        self.assertEqual("invalid_field:stage",
                         self.ok("POST", path + "/stage", {"stage": "dispatched"}, status=422)[1]["error"])
        order = self.ok("POST", path + "/stage", {"stage": "ready"})[1]
        order = self.ok("POST", path + "/close", {}, headers={"If-Match": '"%d"' % order["version"]})[1]
        self.assertEqual((1600, 0), (order["total_cents"], order["service_fee_cents"]))
        # Reabrir não liga a taxa de serviço (só o salão tem).
        order = self.ok("POST", path + "/reopen", headers={"If-Match": '"%d"' % order["version"]})[1]
        self.assertEqual(0, order["service_fee_bps"])
        order = self.ok("POST", path + "/close", {}, headers={"If-Match": '"%d"' % order["version"]})[1]
        self.ok("POST", f["ebase"] + "/cash-sessions", {"opening_cents": 0}, status=201)
        order = self.pay(path, "PIX", 1600)
        self.assertEqual(("paid", "picked_up"), (order["status"], order["stage"]))
        self.assertEqual(["started", "ready", "picked_up"], [s["stage"] for s in order["stages"]])
        # Salão e balcão não têm etapas, agendamento nem "finalizar ao pagar".
        counter = self.ok("POST", orders, {"channel": "counter", "note": "viagem"}, status=201)[1]
        self.assertEqual((None, "viagem", []), (counter["stage"], counter["note"], counter["stages"]))
        self.assertEqual("stage_not_applicable",
                         self.ok("POST", f"{orders}/{counter['id']}/stage", {"stage": "ready"}, status=409)[1]["error"])
        for change, field in [({"finish_on_payment": True}, "finish_on_payment"),
                              ({"scheduled_for": "2030-01-01T10:00:00Z"}, "scheduled_for")]:
            self.assertEqual("invalid_field:" + field,
                             self.ok("POST", orders, dict({"channel": "counter"}, **change), status=422)[1]["error"])
        # Pedido cancelado não muda de etapa.
        other = self.ok("POST", orders, {"channel": "pickup"}, status=201)[1]
        self.ok("POST", f"{orders}/{other['id']}/cancel", {"reason": "desistiu"},
                headers={"If-Match": '"%d"' % other["version"]})
        self.assertEqual("order_cancelled",
                         self.ok("POST", f"{orders}/{other['id']}/stage", {"stage": "ready"}, status=409)[1]["error"])

    def board_of(self, f, order_id):
        board = self.ok("GET", f["ebase"] + "/production/board?status=all&limit=200")[1]["data"]
        return [i for i in board if i["order_id"] == order_id]

    def test_delivery_pickup_and_counter_work_with_the_kitchen_off(self):
        """Sem cozinha (kitchen_flow desligado): o envio não gera fila, mas as etapas manuais da entrega e da
        retirada, o fechamento e o pagamento seguem normais; religada, a fila volta."""
        f = self.delivery_fixture()
        orders, ebase = f["orders"], f["ebase"]
        category = self.ok("GET", f["cbase"] + "/categories")[1]["data"][0]["id"]
        sector = self.ok("POST", ebase + "/production-sectors", {"name": "Cozinha"}, status=201)[1]
        self.ok("POST", ebase + "/sector-categories", {"category_id": category,
                                                       "production_sector_id": sector["id"]}, status=201)
        courier, _ = self.member(ebase.rsplit("/", 1)[1], ["orders.read"])
        self.ok("POST", ebase + "/cash-sessions", {"opening_cents": 0}, status=201)
        settings = ebase + "/production/settings"

        def delivery_order():
            order = self.ok("POST", orders, {"channel": "delivery", "customer_id": f["maria"]["id"],
                                             "address_id": f["home"]["id"],
                                             "delivery_zone_id": f["zones"]["centro"]["id"]}, status=201)[1]
            self.ok("POST", f"{orders}/{order['id']}/items", {"product_id": f["products"]["P1"]}, status=201)
            return order["id"], f"{orders}/{order['id']}"

        # Referência: com a cozinha ligada o envio gera a fila.
        self.assertTrue(self.ok("GET", settings)[1]["kitchen_flow"])
        with_kitchen, path = delivery_order()
        self.ok("POST", path + "/send")
        self.assertEqual(1, len(self.board_of(f, with_kitchen)))

        # Desligada: entrega completa, etapa por etapa, sem item de produção.
        self.assertFalse(self.ok("PUT", settings, {"kitchen_flow": False})[1]["kitchen_flow"])
        order_id, path = delivery_order()
        sent = self.ok("POST", path + "/send")[1]
        self.assertEqual({"sent"}, {i["status"] for i in sent["items"]})
        self.assertEqual([], self.board_of(f, order_id))
        for stage in ("preparing", "ready"):
            self.assertEqual(stage, self.ok("POST", path + "/stage", {"stage": stage})[1]["stage"])
        order = self.ok("POST", path + "/stage", {"stage": "dispatched", "courier_id": courier["id"]})[1]
        self.assertEqual("dispatched", order["stage"])
        order = self.ok("POST", path + "/close", {}, headers={"If-Match": '"%d"' % order["version"]})[1]
        self.assertEqual(("closing", 4990 + 800), (order["status"], order["total_cents"]))
        order = self.pay(path, "DIN", 4990 + 800)
        self.assertEqual(("paid", "dispatched"), (order["status"], order["stage"]))
        order = self.ok("POST", path + "/stage", {"stage": "delivered"})[1]
        self.assertEqual(["started", "preparing", "ready", "dispatched", "delivered"],
                         [x["stage"] for x in order["stages"]])
        self.assertEqual([], self.board_of(f, order_id))

        # Retirada com "finalizar ao pagar": o pagamento conclui sem passar pela cozinha.
        pickup = self.ok("POST", orders, {"channel": "pickup", "finish_on_payment": True}, status=201)[1]
        ppath = f"{orders}/{pickup['id']}"
        self.ok("POST", ppath + "/items", {"product_id": f["products"]["P2"], "quantity": 2}, status=201)
        self.ok("POST", ppath + "/send")
        self.assertEqual([], self.board_of(f, pickup["id"]))
        order = self.ok("POST", ppath + "/stage", {"stage": "ready"})[1]
        order = self.ok("POST", ppath + "/close", {}, headers={"If-Match": '"%d"' % order["version"]})[1]
        order = self.pay(ppath, "PIX", 1600)
        self.assertEqual(("paid", "picked_up"), (order["status"], order["stage"]))

        # Balcão: envia, fecha e paga normalmente.
        counter = self.ok("POST", orders, {"channel": "counter"}, status=201)[1]
        cpath = f"{orders}/{counter['id']}"
        self.ok("POST", cpath + "/items", {"product_id": f["products"]["P1"]}, status=201)
        self.ok("POST", cpath + "/send")
        self.assertEqual([], self.board_of(f, counter["id"]))
        order = self.ok("POST", cpath + "/close", {}, headers={"If-Match": '"%d"' % self.ok("GET", cpath)[1]["version"]})[1]
        self.assertEqual("paid", self.pay(cpath, "DIN", order["total_cents"])["status"])

        # Religada: a fila volta no próximo envio.
        self.ok("PUT", settings, {"kitchen_flow": True})
        again, path = delivery_order()
        self.ok("POST", path + "/send")
        self.assertEqual(1, len(self.board_of(f, again)))


if __name__ == "__main__":
    unittest.main()
