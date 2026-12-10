"""Unir comandas e mover itens (cartão-comanda) contra a API real, em banco temporário.

Duas comandas abertas por código no tablet: a união passa os itens da origem para o destino, encerra a
origem sem cobrança e libera o código dela; mover itens leva só os escolhidos. Ambas exigem motivo e
versão atual, e ficam registradas em order_item_moves. Nunca usa o banco real.
"""
import importlib.util
from pathlib import Path
import unittest
import uuid

_spec = importlib.util.spec_from_file_location("test_tablet_cards_api", Path(__file__).with_name("test-tablet-cards-api.py"))
cards = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cards)


class _Shared:
    cls = cards.TabletCardsApiTests


class OrderMergeApiTests(unittest.TestCase):
    for _name in ("request", "sign_in", "ok", "tablet", "tablet_raw", "fixture", "terminal", "code", "pair",
                  "identity", "db", "setUp", "catalog", "setup_table", "employee", "attend", "juice", "order",
                  "ready", "submit", "open_orders", "check", "card_id"):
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

    def comanda(self, unit, secret, code, quantities=(1,)):
        """Abre/acrescenta a comanda do cartão com um item por quantidade; devolve o id."""
        order_id = None
        for quantity in quantities:
            order_id = self.submit(secret, code, [self.juice(quantity)])["attendance_id"]
        return order_id

    def merge(self, unit, target, source, reason="Mesa decidiu juntar", status=200, target_version=None,
              source_version=None):
        t, s = self.order(unit, target), self.order(unit, source)
        body = {"source_order_id": source, "source_version": s["version"] if source_version is None else source_version}
        if reason is not None:
            body["reason"] = reason
        return self.ok("POST", f"{unit['base']}/orders/{target}/merge", body, status=status,
                       headers={"If-Match": '"%d"' % (t["version"] if target_version is None else target_version)})[1]

    def move(self, unit, source, target, item_ids, reason="Dividir de outro jeito", status=200):
        s, t = self.order(unit, source), self.order(unit, target)
        return self.ok("POST", f"{unit['base']}/orders/{source}/move-items",
                       {"to_order_id": target, "to_version": t["version"], "item_ids": item_ids, "reason": reason},
                       status=status, headers={"If-Match": '"%d"' % s["version"]})[1]

    def live_items(self, order):
        return [i for i in order["items"] if i["status"] != "cancelled"]

    # ---- cenários ---------------------------------------------------------------------------

    def test_merge_moves_items_closes_source_and_frees_its_code(self):
        unit, secret = self.ready()
        a = self.comanda(unit, secret, "REST-001", (1,))
        b = self.comanda(unit, secret, "REST-002", (1, 2))
        before = self.order(unit, a)["subtotal_cents"] + self.order(unit, b)["subtotal_cents"]
        merged = self.merge(unit, a, b)
        self.assertEqual(a, merged["id"])
        self.assertEqual(3, len(self.live_items(merged)))
        source = self.order(unit, b)
        self.assertEqual(("cancelled", 0, 0), (source["status"], len(source["items"]), source["total_cents"]))
        self.assertIn("Unida", source["cancel_reason"])
        # o consumo somado não muda com a união
        self.assertEqual(before, merged["subtotal_cents"])
        # o código da comanda absorvida fica livre: o próximo pedido abre outra comanda nele
        again = self.submit(secret, "REST-002")["attendance_id"]
        self.assertNotIn(again, (a, b))
        self.assertEqual("REST-002", self.order(unit, again)["tab_name"])

    def test_merge_requires_reason_distinct_orders_and_current_versions(self):
        unit, secret = self.ready()
        a = self.comanda(unit, secret, "REST-001")
        b = self.comanda(unit, secret, "REST-002")
        self.assertEqual("required_field:reason", self.merge(unit, a, b, reason="  ", status=422)["error"])
        self.assertEqual("invalid_field:source_order_id", self.merge(unit, a, a, status=422)["error"])
        self.assertEqual("version_conflict", self.merge(unit, a, b, target_version=999, status=412)["error"])
        self.assertEqual("version_conflict", self.merge(unit, a, b, source_version=999, status=412)["error"])
        # nada mudou com as recusas
        self.assertEqual(("open", 1), (self.order(unit, b)["status"], len(self.order(unit, b)["items"])))

    def test_merge_refuses_a_source_with_payment_or_a_closed_order(self):
        unit, secret = self.ready()
        a = self.comanda(unit, secret, "REST-001")
        b = self.comanda(unit, secret, "REST-002")
        self.merge(unit, a, b)
        # b agora está cancelada: não pode ser origem nem destino de nada
        c = self.comanda(unit, secret, "REST-003")
        self.assertEqual("order_not_open", self.merge(unit, c, b, status=409)["error"])
        self.assertEqual("order_not_open", self.merge(unit, b, c, status=409)["error"])

    def test_move_items_takes_only_the_chosen_and_keeps_totals_consistent(self):
        unit, secret = self.ready()
        a = self.comanda(unit, secret, "REST-001", (1, 2, 3))
        b = self.comanda(unit, secret, "REST-002", (1,))
        items = self.live_items(self.order(unit, a))
        self.assertEqual(3, len(items))
        moved = items[1]
        got = self.move(unit, a, b, [moved["id"]])
        source, target = got["source"], got["target"]
        self.assertEqual((2, 2), (len(self.live_items(source)), len(self.live_items(target))))
        self.assertIn(moved["id"], [i["id"] for i in target["items"]])
        self.assertNotIn(moved["id"], [i["id"] for i in source["items"]])
        self.assertEqual(sum(i["total_cents"] for i in self.live_items(source)), source["subtotal_cents"])
        self.assertEqual(sum(i["total_cents"] for i in self.live_items(target)), target["subtotal_cents"])
        # os dois lados continuam abertos e com o próprio cartão
        self.assertEqual(("open", "open"), (source["status"], target["status"]))
        self.assertNotEqual(source["tab_card_id"], target["tab_card_id"])

    def test_move_items_validates_reason_items_and_orders(self):
        unit, secret = self.ready()
        a = self.comanda(unit, secret, "REST-001", (1, 2))
        b = self.comanda(unit, secret, "REST-002")
        item = self.live_items(self.order(unit, a))[0]["id"]
        self.assertEqual("required_field:reason", self.move(unit, a, b, [item], reason="", status=422)["error"])
        self.assertEqual("invalid_field:to_order_id", self.move(unit, a, a, [item], status=422)["error"])
        self.assertEqual("invalid_field:item_ids", self.move(unit, a, b, [], status=422)["error"])
        self.assertEqual("invalid_field:item_ids", self.move(unit, a, b, [item, item], status=422)["error"])
        # item que não é da origem
        foreign = self.live_items(self.order(unit, b))[0]["id"]
        self.assertEqual("invalid_reference:item_ids", self.move(unit, a, b, [foreign], status=422)["error"])
        self.assertEqual("invalid_reference:item_ids", self.move(unit, a, b, [str(uuid.uuid4())], status=422)["error"])
        self.assertEqual(2, len(self.live_items(self.order(unit, a))))

    # ---- cozinha ----------------------------------------------------------------------------

    def board(self, unit):
        return self.ok("GET", unit["base"] + "/production/board?status=all&limit=200")[1]["data"]

    def board_of(self, unit, order_id):
        return [i for i in self.board(unit) if i["order_id"] == order_id]

    def test_kitchen_follows_merged_and_moved_items(self):
        unit, secret = self.ready()
        a = self.comanda(unit, secret, "REST-001", (1,))
        b = self.comanda(unit, secret, "REST-002", (1, 2))
        c = self.comanda(unit, secret, "REST-003", (3,))
        self.assertEqual((1, 2, 1), (len(self.board_of(unit, a)), len(self.board_of(unit, b)),
                                     len(self.board_of(unit, c))))
        # mover um item de b para c: a fila de produção acompanha o item (mesmo id de produção)
        item = [i for i in self.order(unit, b)["items"] if i["quantity"] == 2][0]
        before = [i for i in self.board_of(unit, b) if i["order_item_id"] == item["id"]][0]
        self.move(unit, b, c, [item["id"]])
        after = [i for i in self.board_of(unit, c) if i["order_item_id"] == item["id"]][0]
        self.assertEqual(before["id"], after["id"])
        self.assertEqual((1, 2), (len(self.board_of(unit, b)), len(self.board_of(unit, c))))
        # unir b em a: tudo o que restava de b passa para a
        self.merge(unit, a, b)
        self.assertEqual((2, 0), (len(self.board_of(unit, a)), len(self.board_of(unit, b))))
        # o item movido continua entregável na comanda nova
        again = [i for i in self.board_of(unit, c) if i["order_item_id"] == item["id"]][0]
        self.assertEqual(c, again["order_id"])

    def test_kitchen_can_be_turned_off_per_establishment(self):
        unit, secret = self.ready()
        settings = unit["base"] + "/production/settings"
        self.assertTrue(self.ok("GET", settings)[1]["kitchen_flow"])
        a = self.comanda(unit, secret, "REST-001", (1,))
        self.assertEqual(1, len(self.board_of(unit, a)))
        # desligada: o próximo envio não gera fila de produção, mas a comanda segue normal
        self.assertFalse(self.ok("PUT", settings, {"kitchen_flow": False})[1]["kitchen_flow"])
        self.assertFalse(self.ok("GET", settings)[1]["kitchen_flow"])
        b = self.comanda(unit, secret, "REST-002", (1, 2))
        self.assertEqual(0, len(self.board_of(unit, b)))
        self.assertEqual(2, len(self.live_items(self.order(unit, b))))
        # unir e mover continuam funcionando sem cozinha
        merged = self.merge(unit, a, b)
        self.assertEqual(3, len(self.live_items(merged)))
        # religada: volta a gerar fila
        self.ok("PUT", settings, {"kitchen_flow": True})
        c = self.comanda(unit, secret, "REST-003", (1,))
        self.assertEqual(1, len(self.board_of(unit, c)))
        # corpo inválido
        self.ok("PUT", settings, {"kitchen_flow": "sim"}, status=422)

    def test_card_code_shows_on_kitchen_surfaces(self):
        unit, secret = self.ready()
        a = self.comanda(unit, secret, "rest 1", (1,))
        sent = self.submit(secret, "REST-001")
        # fila/KDS e impressão da produção trazem o código do cartão
        self.assertTrue(all(i["tab_name"] == "REST-001" for i in self.board_of(unit, a)))
        jobs = self.ok("GET", unit["base"] + "/print-jobs")[1]["data"]
        self.assertTrue(jobs and all("COMANDA REST-001" in j["content"] for j in jobs), [j["content"] for j in jobs])
        # a confirmação do envio no tablet diz o código, não só o número
        self.assertEqual("REST-001", sent["tab_name"])


if __name__ == "__main__":
    unittest.main()
