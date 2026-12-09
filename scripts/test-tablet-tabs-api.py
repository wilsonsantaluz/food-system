"""Várias comandas por mesa e tablet livre (Fase 9.10) contra a API real, em banco temporário.

Três grupos na mesma mesa: comandas nomeadas (nome único por mesa), troca no próprio tablet, conta
por comanda, contagem no mapa do salão, tablet que migra para outra comanda aberta ao fechar a atual,
PIN do garçom para abrir a mesa (uma vez) e para trocar de mesa, e PIN só para nova comanda quando a
filial não deixa o consumidor abrir.
"""
import importlib.util
from pathlib import Path
import unittest

_spec = importlib.util.spec_from_file_location("tablet_session_api", Path(__file__).with_name("test-tablet-session-api.py"))
session_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(session_api)

TABS = "/v1/tablet/tabs"
ATTENDANCE = "/v1/tablet/attendance"


class _Shared:
    cls = session_api.TabletSessionApiTests


class TabletTabsApiTests(unittest.TestCase):
    for _name in ("request", "sign_in", "ok", "tablet", "fixture", "terminal", "code", "pair", "identity", "db",
                  "setUp", "member", "free_terminal", "paired", "employee", "table_code", "start", "session"):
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

    def tabs(self, secret, method="GET", path=TABS, body=None, status=200):
        got, _, data = self.tablet(method, path, body, cookie=secret)
        self.assertEqual(status, got, data)
        return data

    def current(self, secret):
        return self.tablet("GET", ATTENDANCE, cookie=secret)[2]["attendance"]["id"]

    def test_three_groups_on_one_table(self):
        unit = self.fixture()[0]
        _, secret = self.paired(unit)
        self.employee(unit, "135790")
        first = self.start(secret, "135790", self.table_code(unit)["code"])["attendance_id"]
        self.assertEqual(1, len(self.tabs(secret)["data"]))
        self.tabs(secret, "POST", body={"name": "Familia"}, status=201)
        third = self.tabs(secret, "POST", body={"name": "Ana"}, status=201)
        self.assertEqual([None, "Familia", "Ana"], [t["name"] for t in third["data"]])
        ana = [t for t in third["data"] if t["current"]][0]["attendance_id"]
        self.assertEqual("tab_name_taken", self.tabs(secret, "POST", body={"name": "ana"}, status=409)["error"])
        self.assertEqual(ana, self.current(secret))
        # conta por comanda: a do tablet em uso; troca no próprio tablet e pede a outra
        def bill(order):
            got, _, data = self.tablet("POST", "/v1/tablet/service-requests",
                                       {"kind": "bill", "attendance_id": order}, cookie=secret)
            self.assertEqual(201, got, data)
        bill(ana)
        self.tabs(secret, "POST", f"{TABS}/{first}/select")
        self.assertEqual(first, self.current(secret))
        bill(first)
        listed = self.ok("GET", f"/v1/establishments/{unit['id']}/service-requests?open=true")[1]
        names = sorted((r["tab_name"] or "") for r in listed["data"] if r["kind"] == "bill")
        self.assertEqual(["", "Ana"], names, listed)
        # mapa do salão
        board = self.ok("GET", f"/v1/establishments/{unit['id']}/salon/board")[1]
        row = [t for t in board["data"] if t["table_id"] == unit["tables"][0]["id"]][0]
        self.assertEqual(3, row["tab_count"], row)
        # fechar a comanda em uso leva o tablet a outra aberta, sem pedir o garçom
        order = self.ok("GET", f"/v1/establishments/{unit['id']}/orders/{first}")[1]
        self.ok("POST", f"/v1/establishments/{unit['id']}/orders/{first}/cancel",
                {"reason": "teste de comanda"}, headers={"If-Match": f'"{order["version"]}"'})
        state = self.session(secret)
        self.assertFalse(state["required"], state)
        self.assertNotEqual(first, state["session"]["attendance_id"])

    def test_waiter_pin_opens_table_once_and_moves_it(self):
        unit = self.fixture()[0]
        _, secret = self.paired(unit)
        self.employee(unit, "246810")
        code = self.table_code(unit)["code"]
        # o cliente não escolhe a mesa: sem PIN não abre
        got, _, data = self.tablet("POST", "/v1/tablet/session", {"table_code": code}, cookie=secret)
        self.assertIn(got, (400, 422), data)
        first = self.start(secret, "246810", code)["attendance_id"]
        # depois de aberta, o cliente cria comanda sem PIN (consumidor abre a comanda)
        self.tabs(secret, "POST", body={"name": "Grupo 2"}, status=201)
        # PIN errado não troca a mesa
        other = self.table_code(unit, 1)["code"]
        self.start(secret, "000000", other, status=422)
        self.assertNotEqual(first, self.current(secret))
        # garçom troca a mesa do tablet com o PIN: outra comanda, outra mesa
        moved = self.start(secret, "246810", other)
        self.assertNotEqual(unit["tables"][0]["id"], self.session(secret)["session"]["table"]["id"])
        self.assertTrue(moved["attendance_id"])

    def test_new_tab_needs_pin_when_customer_cannot_open(self):
        unit = self.fixture()[0]
        _, secret = self.paired(unit)
        self.employee(unit, "579135")
        self.start(secret, "579135", self.table_code(unit)["code"])
        self.ok("PUT", f"/v1/establishments/{unit['id']}/tablet-settings", {"self_open": False})
        self.tabs(secret, "POST", body={"name": "Bia"}, status=422)
        self.tabs(secret, "POST", body={"name": "Bia", "pin": "579135"}, status=201)


if __name__ == "__main__":
    unittest.main(verbosity=2)
