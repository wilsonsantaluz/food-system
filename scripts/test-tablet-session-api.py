"""Início do atendimento pelo garçom (Fase 9.7) contra a API real, em banco temporário.

Terminal da filial sem mesa fixa; PIN individual do funcionário e código curto da mesa (só hashes no
banco); abertura/assunção transacional da comanda de salão com o atendente registrado; sessão
temporária do terminal (troca autorizada, reenvio idempotente, liberação ao encerrar a comanda);
limite de tentativas por IP, CSRF/HTTPS, permissões e isolamento entre filiais.
"""
import concurrent.futures
import hashlib
import importlib.util
from pathlib import Path
import unittest
import uuid

_spec = importlib.util.spec_from_file_location("terminals_api", Path(__file__).with_name("test-terminals-api.py"))
terminals = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(terminals)

SESSION = "/v1/tablet/session"


class _Shared:
    cls = terminals.TerminalsApiTests


class TabletSessionApiTests(unittest.TestCase):
    for _name in ("request", "sign_in", "ok", "tablet", "fixture", "terminal", "code", "pair", "identity", "db",
                  "setUp", "member"):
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

    # ---- auxiliares da Fase 9.7 -------------------------------------------------------------

    def free_terminal(self, unit):
        """Terminal da filial, sem mesa fixa: a mesa vem da sessão iniciada pelo garçom."""
        terminal = self.ok("POST", unit["terminals"], {"name": "Tablet " + uuid.uuid4().hex[:6]}, status=201)[1]
        self.assertEqual("", terminal["table_id"])
        return terminal

    def paired(self, unit, **kwargs):
        terminal = self.free_terminal(unit)
        secret = self.pair(self.code(unit, terminal)["code"], **kwargs)[0]
        return terminal, secret

    def employee(self, unit, pin, permissions=("orders.read",)):
        user = self.ok("POST", "/v1/users", {"login": "garcom." + uuid.uuid4().hex[:8],
                                             "display_name": "Garçom " + uuid.uuid4().hex[:4],
                                             "password": "RhemAliceFood employee fixture 2026!"}, status=201)[1]
        role = self.ok("POST", "/v1/roles", {"name": "Garçom " + uuid.uuid4().hex[:6],
                                             "scope_kind": "establishment",
                                             "company_id": unit["company"]["id"],
                                             "permissions": list(permissions)}, status=201)[1]
        self.ok("POST", "/v1/role-bindings", {"user_id": user["id"], "role_id": role["id"],
                                              "establishment_id": unit["id"]}, status=201)
        self.ok("PUT", f"/v1/users/{user['id']}/pin", {"pin": pin}, status=204)
        return user

    def table_code(self, unit, table_index=0, status=201):
        return self.ok("POST", f"{unit['base']}/tables/{unit['tables'][table_index]['id']}/access-code",
                       status=status)[1]

    def start(self, secret, pin, code, status=201, **kwargs):
        code_, _, body = self.tablet("POST", SESSION, {"pin": pin, "table_code": code}, cookie=secret, **kwargs)
        self.assertEqual(status, code_, body)
        return body.get("session")

    def session(self, secret, status=200):
        code, _, body = self.tablet("GET", SESSION, cookie=secret)
        self.assertEqual(status, code, body)
        return body

    def order_row(self, unit, order_id):
        with self.db() as database:
            return database.execute("SELECT channel, table_id, opened_by, attendant_id, status FROM orders "
                                    "WHERE id=?", [order_id]).fetchone()

    # ---- cenários ---------------------------------------------------------------------------

    def test_start_attendance_with_pin_and_table_code(self):
        unit = self.fixture()[0]
        terminal, secret = self.paired(unit)
        self.assertIsNone(self.identity(secret)[1]["table"])
        self.assertEqual({"session": None, "required": True}, self.session(secret))

        user = self.employee(unit, "246810")
        generated = self.table_code(unit)
        self.assertRegex(generated["code_display"], r"^[A-Z0-9]{3}-[A-Z0-9]{3}$")
        with self.db() as database:
            stored = database.execute("SELECT access_code_hash FROM dining_tables WHERE id=?",
                                      [unit["tables"][0]["id"]]).fetchone()[0]
            self.assertEqual(hashlib.sha256(generated["code"].encode()).hexdigest(), stored)
            self.assertEqual(0, database.execute("SELECT COUNT(*) FROM orders WHERE establishment_id=?",
                                                [unit["id"]]).fetchone()[0])

        # PIN ou código errados: resposta única, nada é aberto.
        self.assertEqual("invalid_credentials", self.tablet("POST", SESSION,
                                                             {"pin": "111111", "table_code": generated["code"]},
                                                             cookie=secret)[2]["error"])
        self.assertEqual("invalid_credentials", self.tablet("POST", SESSION,
                                                             {"pin": "246810", "table_code": "AAAAAA"},
                                                             cookie=secret)[2]["error"])
        with self.db() as database:
            self.assertEqual(0, database.execute("SELECT COUNT(*) FROM orders WHERE establishment_id=?",
                                                [unit["id"]]).fetchone()[0])
        self.assertEqual(422, self.tablet("POST", SESSION, {"pin": "12345", "table_code": generated["code"]},
                                          cookie=secret)[0])
        self.assertEqual(422, self.tablet("POST", SESSION, {"pin": "246810", "table_code": "x"},
                                          cookie=secret)[0])

        session = self.start(secret, "246810", generated["code_display"])
        self.assertEqual((user["display_name"], unit["tables"][0]["identification"], "open"),
                         (session["employee"]["name"], session["table"]["identification"], session["status"]))
        row = self.order_row(unit, session["attendance_id"])
        self.assertEqual(("salon", unit["tables"][0]["id"], user["id"], user["id"], "open"),
                         (row[0], row[1], row[2], row[3], row[4]))
        # Identidade e sessão passam a informar a mesa; o atendimento existe para o tablet.
        identity = self.identity(secret)[1]
        self.assertEqual(unit["tables"][0]["identification"], identity["table"]["identification"])
        self.assertEqual(user["display_name"], identity["employee_name"])
        self.assertEqual(session["id"], self.session(secret)["session"]["id"])
        attendance = self.tablet("GET", "/v1/tablet/attendance", cookie=secret)[2]
        self.assertEqual(session["attendance_id"], attendance["attendance"]["id"])

        # Reenvio idempotente: mesma sessão e uma única comanda.
        again = self.start(secret, "246810", generated["code_display"], status=200)
        self.assertEqual(session["id"], again["id"])
        with self.db() as database:
            self.assertEqual(1, database.execute("SELECT COUNT(*) FROM orders WHERE establishment_id=?",
                                                [unit["id"]]).fetchone()[0])
            self.assertEqual(1, database.execute("SELECT COUNT(*) FROM table_attendance_sessions "
                                                "WHERE terminal_id=? AND ended_at IS NULL",
                                                [terminal["id"]]).fetchone()[0])

        # Encerrar a comanda libera o terminal e volta ao início do garçom.
        order = self.ok("GET", f"{unit['base']}/orders/{session['attendance_id']}")[1]
        self.ok("POST", f"{unit['base']}/orders/{session['attendance_id']}/cancel", {"reason": "teste"},
                headers={"If-Match": '"%d"' % order["version"]})
        self.assertEqual({"session": None, "required": True}, self.session(secret))
        self.assertIsNone(self.identity(secret)[1]["table"])
        with self.db() as database:
            ended = database.execute("SELECT ended_at, end_reason FROM table_attendance_sessions WHERE id=?",
                                     [session["id"]]).fetchone()
        self.assertTrue(ended[0] and ended[1] == "order_closed", ended)
        # O código da mesa continua valendo: a próxima pessoa abre outra comanda.
        self.start(secret, "246810", generated["code_display"])
        # Mesa inativada no Desktop libera a sessão na próxima consulta e recusa o novo início.
        table = self.ok("GET", f"{unit['base']}/tables/{unit['tables'][0]['id']}")[1]
        self.ok("PUT", f"{unit['base']}/tables/{unit['tables'][0]['id']}",
                {"room_id": table["room_id"], "identification": table["identification"], "active": False},
                headers={"If-Match": '"%d"' % table["version"]})
        self.assertEqual({"session": None, "required": True}, self.session(secret))
        self.assertEqual("table_inactive", self.tablet("POST", SESSION, {"pin": "246810",
                                                                          "table_code": generated["code"]},
                                                       cookie=secret)[2]["error"])

    def test_switching_tables_and_assuming_open_order(self):
        unit = self.fixture()[0]
        terminal, secret = self.paired(unit)
        first = self.employee(unit, "135790")
        second = self.employee(unit, "975310")
        code1, code2 = self.table_code(unit, 0), self.table_code(unit, 1)

        session1 = self.start(secret, "135790", code1["code_display"])
        # Mesma mesa, outro garçom: assume a comanda aberta (atendente atualizado, mesma comanda).
        session2 = self.start(secret, "975310", code1["code_display"])
        self.assertEqual(session1["attendance_id"], session2["attendance_id"])
        self.assertEqual(second["id"], self.order_row(unit, session1["attendance_id"])[3])
        with self.db() as database:
            self.assertEqual("assumed", database.execute(
                "SELECT end_reason FROM table_attendance_sessions WHERE id=?", [session1["id"]]).fetchone()[0])
        # Trocar de mesa encerra a sessão anterior; a comanda da primeira mesa continua aberta.
        session3 = self.start(secret, "975310", code2["code_display"])
        self.assertNotEqual(session2["id"], session3["id"])
        with self.db() as database:
            self.assertEqual("switched", database.execute(
                "SELECT end_reason FROM table_attendance_sessions WHERE id=?", [session2["id"]]).fetchone()[0])
        self.assertEqual("open", self.order_row(unit, session1["attendance_id"])[4])
        self.assertEqual(unit["tables"][1]["id"], self.order_row(unit, session3["attendance_id"])[1])

        # Funcionário de outra filial (mesmo PIN global) não inicia nesta filial.
        other = self.fixture()[1]
        foreign_pin = "864209"
        self.employee(other, foreign_pin)
        self.assertEqual("invalid_credentials", self.tablet("POST", SESSION,
                                                             {"pin": foreign_pin, "table_code": code2["code"]},
                                                             cookie=secret)[2]["error"])

        # PIN de um funcionário vale em outro terminal da mesma filial (aparelho da filial).
        _, secret2 = self.paired(unit)
        self.start(secret2, "135790", code2["code_display"])
        # A comanda da mesa 2 é assumida e o atendente muda para o novo garçom.
        self.assertEqual(first["id"], self.order_row(unit, session3["attendance_id"])[3])

    def test_attempt_limit_csrf_transport_and_permissions(self):
        unit = self.fixture()[0]
        terminal, secret = self.paired(unit)
        self.employee(unit, "112233")
        generated = self.table_code(unit)
        # CSRF e transporte da escrita do tablet.
        code = self.request("POST", SESSION, {"pin": "112233", "table_code": generated["code"]},
                            headers={"Cookie": "rf_terminal=" + secret, "X-Forwarded-Proto": "https"})[0]
        self.assertEqual(403, code)
        self.assertEqual("https_required", self.tablet("POST", SESSION,
                                                       {"pin": "112233", "table_code": generated["code"]},
                                                       cookie=secret, https=False,
                                                       ip="40.40.40.40")[2]["error"])
        # Dez falhas do mesmo IP bloqueiam o IP (429 com Retry-After) sem afetar outro.
        ip = "50.50.50.%d" % (uuid.uuid4().int % 200 + 1)
        codes = [self.tablet("POST", SESSION, {"pin": "%06d" % n, "table_code": generated["code"]},
                             cookie=secret, ip=ip)[0] for n in range(10)]
        self.assertTrue(set(codes) <= {422, 429}, codes)
        code, headers, body = self.tablet("POST", SESSION, {"pin": "112233", "table_code": generated["code"]},
                                          cookie=secret, ip=ip)
        self.assertEqual((429, "attendance_temporarily_limited"), (code, body["error"]))
        self.assertTrue(headers.get("Retry-After"))
        self.start(secret, "112233", generated["code_display"], ip="60.60.60." + str(uuid.uuid4().int % 200 + 1))

        # Código da mesa exige floor.write; PIN exige users.write; mesa de outra filial não existe.
        reader = self.member(unit["company"]["id"], unit["id"], ["floor.read", "terminals.read"])
        other = self.fixture()[1]
        self.assertEqual(403, self.request("POST", f"{unit['base']}/tables/{unit['tables'][0]['id']}/access-code",
                                           token=reader)[0])
        self.assertEqual(403, self.request("PUT", f"/v1/users/{uuid.uuid4()}/pin", {"pin": "445566"},
                                           token=reader)[0])
        self.assertEqual(404, self.request("POST", f"{unit['base']}/tables/{other['tables'][0]['id']}"
                                           "/access-code", token=self.token)[0])
        # PIN: formato, duplicidade na instalação e revogação.
        user = self.employee(unit, "778899")
        self.assertEqual("invalid_field:pin", self.ok("PUT", f"/v1/users/{user['id']}/pin", {"pin": "123"},
                                                      status=422)[1]["error"])
        other_user = self.ok("POST", "/v1/users", {"login": "pinduplicado." + uuid.uuid4().hex[:8],
                                                   "display_name": "Outro",
                                                   "password": "RhemAliceFood employee fixture 2026!"}, status=201)[1]
        self.assertEqual("pin_in_use", self.ok("PUT", f"/v1/users/{other_user['id']}/pin", {"pin": "778899"},
                                               status=422)[1]["error"])
        self.assertTrue(self.ok("GET", f"/v1/users/{user['id']}")[1]["has_pin"])
        self.ok("DELETE", f"/v1/users/{user['id']}/pin", status=204)
        self.assertFalse(self.ok("GET", f"/v1/users/{user['id']}")[1]["has_pin"])
        self.start(secret, "778899", generated["code_display"], status=422)


    def test_concurrent_start_is_idempotent(self):
        unit = self.fixture()[0]
        terminal, secret = self.paired(unit)
        self.employee(unit, "314159")
        generated = self.table_code(unit)

        def start(index):
            ip = "70.70.70.%d" % (index + 1)
            return self.tablet("POST", SESSION, {"pin": "314159", "table_code": generated["code"]},
                               cookie=secret, ip=ip)[0]

        with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
            codes = list(pool.map(start, range(6)))
        # Um atendimento criado; os demais (após a trava do terminal) devolvem a mesma sessão.
        self.assertEqual(1, codes.count(201), codes)
        self.assertTrue(set(codes) <= {200, 201, 503}, codes)
        with self.db() as database:
            self.assertEqual(1, database.execute("SELECT COUNT(*) FROM orders WHERE establishment_id=?",
                                                [unit["id"]]).fetchone()[0])
            self.assertEqual(1, database.execute("SELECT COUNT(*) FROM table_attendance_sessions "
                                                "WHERE terminal_id=? AND ended_at IS NULL",
                                                [terminal["id"]]).fetchone()[0])


if __name__ == "__main__":
    unittest.main(verbosity=2)
