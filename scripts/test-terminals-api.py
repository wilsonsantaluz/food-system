"""Terminais de autoatendimento (Fase 9.2) contra a API real, em banco temporário.

Pareamento por código (uso único, validade, tentativas), credencial HttpOnly do tablet,
revogação, terminal/mesa inativos, isolamento entre filiais e permissões, CSRF e origem,
persistência após reiniciar o servidor. O servidor sobe com TrustProxy=true para simular o
proxy HTTPS (X-Forwarded-Proto) e tablets em IPs da rede (X-Forwarded-For). Nunca usa o banco real.
"""
import concurrent.futures
from contextlib import closing
import hashlib
import importlib.util
import json
from pathlib import Path
import subprocess
import time
import unittest
import urllib.error
import urllib.request
import uuid

import fbdb

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)

MEMBER_PASSWORD = "RhemAliceFood public member fixture 2026!"
CSRF = {"X-RhemAlice-Terminal": "1"}


class TerminalsApiTests(unittest.TestCase):
    request = security.SecurityApiTests.request
    sign_in = security.SecurityApiTests.sign_in

    @classmethod
    def setUpClass(cls):
        security.SecurityApiTests.setUpClass.__func__(cls)
        # Reinicia já com o proxy confiável (o bootstrap do administrador foi feito acima).
        cls.stop_server()
        cls.env["RHEMALICE_FOOD_TRUST_PROXY"] = "true"
        cls.start_server()

    @classmethod
    def tearDownClass(cls):
        security.SecurityApiTests.tearDownClass.__func__(cls)

    @classmethod
    def stop_server(cls):
        if cls.process.poll() is None:
            cls.process.communicate(input="\n", timeout=10)

    @classmethod
    def start_server(cls):
        cls.process = subprocess.Popen([str(security.BIN / "RhemAliceFood.Server.exe")],
                                       stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                       text=True, encoding="utf-8", errors="replace", env=cls.env)
        for _ in range(100):
            try:
                with cls.opener.open(cls.url + "/health", timeout=1) as response:
                    if response.status == 200:
                        return
            except (OSError, urllib.error.URLError):
                time.sleep(0.1)
        raise RuntimeError("Servidor não iniciou")

    def setUp(self):
        self.token = self.sign_in()
        self.ip = "10.20.%d.%d" % (uuid.uuid4().int % 250, uuid.uuid4().int % 250 + 1)

    # ---- auxiliares -------------------------------------------------------------------------

    def ok(self, method, path, body=None, status=200, headers=None, token="admin"):
        code, response_headers, payload = self.request(method, path, body,
                                                       token=self.token if token == "admin" else token,
                                                       headers=headers)
        self.assertEqual(status, code, (method, path, payload))
        return response_headers, payload

    def tablet(self, method, path, body=None, cookie=None, https=True, ip=None, extra=None):
        """Requisição do tablet: sem token; pelo proxy HTTPS, com o IP do aparelho."""
        headers = {"X-Forwarded-For": ip or self.ip}
        if https:
            headers["X-Forwarded-Proto"] = "https"
        if method != "GET":
            headers.update(CSRF)
        if cookie:
            headers["Cookie"] = "rf_terminal=" + cookie
        headers.update(extra or {})
        return self.request(method, path, body, headers=headers)

    def fixture(self):
        suffix = uuid.uuid4().hex[:6]
        group = self.ok("POST", "/v1/economic-groups", {"name": "Terminais " + suffix}, status=201)[1]
        company = self.ok("POST", "/v1/companies", {"name": "Empresa " + suffix, "economic_group_id": group["id"]},
                          status=201)[1]
        units = []
        for name in ("Centro", "Praia"):
            unit = self.ok("POST", "/v1/establishments", {"name": name, "company_id": company["id"]}, status=201)[1]
            base = f"/v1/establishments/{unit['id']}"
            room = self.ok("POST", base + "/rooms", {"name": "Salão " + name}, status=201)[1]
            tables = [self.ok("POST", base + "/tables", {"room_id": room["id"], "identification": str(n)},
                              status=201)[1] for n in (1, 2)]
            units.append({"id": unit["id"], "base": base, "terminals": base + "/table-terminals",
                          "room": room, "tables": tables, "company": company})
        return units

    def terminal(self, unit, table_index=0, name=None):
        return self.ok("POST", unit["terminals"], {"name": name or "Tablet " + uuid.uuid4().hex[:6],
                                                   "table_id": unit["tables"][table_index]["id"]}, status=201)[1]

    def code(self, unit, terminal):
        return self.ok("POST", f"{unit['terminals']}/{terminal['id']}/pairing-code", status=201)[1]

    def pair(self, code, status=201, **kwargs):
        code_, headers, body = self.tablet("POST", "/v1/tablet/pairing", {"code": code}, **kwargs)
        self.assertEqual(status, code_, body)
        if status == 201:
            cookie = headers["Set-Cookie"]
            return cookie.split(";", 1)[0].split("=", 1)[1], cookie, body
        return None, headers, body

    def identity(self, cookie, status=200, **kwargs):
        code, headers, body = self.tablet("GET", "/v1/tablet/terminal", cookie=cookie, **kwargs)
        self.assertEqual(status, code, body)
        return headers, body

    def member(self, company_id, establishment_id, permissions):
        login = "public.term." + uuid.uuid4().hex[:8]
        user = self.ok("POST", "/v1/users", {"login": login, "display_name": "Membro " + login[-4:],
                                             "password": MEMBER_PASSWORD}, status=201)[1]
        role = self.ok("POST", "/v1/roles", {"name": "Perfil " + uuid.uuid4().hex[:6], "scope_kind": "establishment",
                                             "company_id": company_id, "permissions": permissions}, status=201)[1]
        self.ok("POST", "/v1/role-bindings", {"user_id": user["id"], "role_id": role["id"],
                                              "establishment_id": establishment_id}, status=201)
        status, _, session = self.request("POST", "/v1/sessions", {"login": login, "password": MEMBER_PASSWORD})
        self.assertEqual(201, status)
        return session["token"]

    def db(self):
        return closing(fbdb.connect(Path(self.directory.name)))

    # ---- cenários ---------------------------------------------------------------------------

    def test_register_pair_identify_and_revoke(self):
        unit = self.fixture()[0]
        headers, terminal = self.ok("POST", unit["terminals"], {"name": "Tablet mesa 1",
                                                                 "table_id": unit["tables"][0]["id"]}, status=201)
        self.assertEqual('"1"', headers["ETag"])
        self.assertEqual(("unpaired", "1", unit["room"]["name"]),
                         (terminal["status"], terminal["table_identification"], terminal["room_name"]))
        # Um terminal ativo por mesa; mesa de outra filial é referência inválida.
        self.assertEqual("table_terminal_exists", self.ok("POST", unit["terminals"], {
            "name": "Outro", "table_id": unit["tables"][0]["id"]}, status=409)[1]["error"])
        self.ok("POST", unit["terminals"], {"name": "Sem mesa"}, status=422)
        listed = self.ok("GET", unit["terminals"] + "?q=mesa%201")[1]
        self.assertEqual([terminal["id"]], [t["id"] for t in listed["data"]])
        self.assertEqual(1, listed["meta"]["total"])
        self.assertEqual([], self.ok("GET", unit["terminals"] + "?active=false")[1]["data"])

        # Sem credencial: não pareado.
        self.assertEqual("invalid_terminal", self.identity(None, status=401)[1]["error"])
        generated = self.code(unit, terminal)
        self.assertRegex(generated["code"], "^[A-HJ-NP-Z2-9]{8}$")
        self.assertEqual(generated["code"][:4] + "-" + generated["code"][4:], generated["code_display"])
        self.assertEqual("pending", generated["terminal"]["status"])
        self.assertEqual(generated["expires_at"], generated["terminal"]["code_expires_at"])

        # Código digitado em minúsculas e com hífen; resposta grava o cookie HttpOnly.
        secret, set_cookie, identity = self.pair(generated["code_display"].lower())
        self.assertRegex(secret, "^[0-9a-f]{64}$")
        for flag in ("HttpOnly", "SameSite=Strict", "Path=/v1/tablet", "Secure", "Max-Age=34560000"):
            self.assertIn(flag, set_cookie)
        self.assertEqual({"terminal_id": terminal["id"], "name": "Tablet mesa 1",
                          "company": {"id": unit["company"]["id"], "name": unit["company"]["name"], "logo_url": None},
                          "establishment": {"id": unit["id"], "name": "Centro"},
                          "table": {"id": unit["tables"][0]["id"], "identification": "1",
                                    "room_name": unit["room"]["name"]}}, identity)
        # Uso único.
        self.assertEqual("pairing_code_used", self.pair(generated["code"], status=422)[2]["error"])

        headers, body = self.identity(secret)
        self.assertEqual(terminal["id"], body["terminal_id"])
        self.assertIn("rf_terminal=" + secret, headers["Set-Cookie"])  # validade renovada
        current = self.ok("GET", f"{unit['terminals']}/{terminal['id']}")[1]
        self.assertEqual("paired", current["status"])
        self.assertIsNotNone(current["last_seen_at"])
        self.assertIsNone(current["code_expires_at"])

        # No banco: só o hash do segredo e do código; auditoria do pareamento sem usuário.
        with self.db() as database:
            stored = database.execute("SELECT secret_hash FROM table_terminal_credentials WHERE terminal_id=? "
                                      "AND revoked_at IS NULL", [terminal["id"]]).fetchall()
            self.assertEqual([(hashlib.sha256(secret.encode()).hexdigest(),)], stored)
            codes = database.execute("SELECT code_hash FROM table_terminal_pairing_codes WHERE terminal_id=?",
                                     [terminal["id"]]).fetchall()
            self.assertEqual([(hashlib.sha256(generated["code"].encode()).hexdigest(),)], codes)
            audit = database.execute("SELECT actor_id, outcome FROM audit_events WHERE action='tablet.pair' "
                                     "AND resource_id=? ORDER BY id", [terminal["id"]]).fetchall()
            self.assertIn((None, "success"), audit)

        # Revogação vale na próxima requisição (sem depender do polling) e apaga o cookie.
        self.assertEqual("unpaired", self.ok("POST", f"{unit['terminals']}/{terminal['id']}/revoke")[1]["status"])
        headers, body = self.identity(secret, status=401)
        self.assertEqual("invalid_terminal", body["error"])
        self.assertIn("Max-Age=0", headers["Set-Cookie"])

        # Reparear: novo código, nova credencial; um segundo aparelho derruba o primeiro.
        first = self.pair(self.code(unit, terminal)["code"])[0]
        second = self.pair(self.code(unit, terminal)["code"])[0]
        self.identity(first, status=401)
        self.identity(second)
        # Código novo substitui o anterior ainda não usado.
        old = self.code(unit, terminal)["code"]
        new = self.code(unit, terminal)["code"]
        self.assertEqual("pairing_code_invalid", self.pair(old, status=422)[2]["error"])
        self.pair(new)

    def test_invalid_expired_and_concurrent_codes(self):
        unit = self.fixture()[0]
        terminal = self.terminal(unit)
        for code in ("", "ABC", "0000-0000", "ZZZZ-ZZZZ"):
            self.assertEqual("pairing_code_invalid", self.pair(code, status=422)[2]["error"])
        # O tablet não informa mesa nem filial: campo extra é recusado.
        self.assertEqual(400, self.tablet("POST", "/v1/tablet/pairing",
                                          {"code": "ABCDEFGH", "table_id": unit["tables"][0]["id"]})[0])

        expired = self.code(unit, terminal)
        with self.db() as database:
            database.execute("UPDATE table_terminal_pairing_codes SET expires_at='2020-01-01T00:00:00Z' "
                             "WHERE terminal_id=? AND consumed_at IS NULL", [terminal["id"]])
        self.assertEqual("pairing_code_expired", self.pair(expired["code"], status=422)[2]["error"])

        # Dez tablets com o mesmo código ao mesmo tempo: exatamente um pareia.
        code = self.code(unit, terminal)["code"]
        with concurrent.futures.ThreadPoolExecutor(max_workers=10) as pool:
            results = list(pool.map(lambda n: self.tablet("POST", "/v1/tablet/pairing", {"code": code},
                                                          ip=f"10.99.0.{n + 1}"), range(10)))
        statuses = sorted(r[0] for r in results)
        self.assertEqual([201] + [422] * 9, statuses, [r[2] for r in results])
        self.assertEqual({"pairing_code_used"}, {r[2]["error"] for r in results if r[0] == 422})
        with self.db() as database:
            active = database.execute("SELECT COUNT(*) FROM table_terminal_credentials WHERE terminal_id=? "
                                      "AND revoked_at IS NULL", [terminal["id"]]).fetchone()[0]
        self.assertEqual(1, active)

    def test_attempt_limit_per_device_ip(self):
        unit = self.fixture()[0]
        terminal = self.terminal(unit)
        for _ in range(10):
            self.assertEqual("pairing_code_invalid", self.pair("ZZZZZZZZ", status=422)[2]["error"])
        code = self.code(unit, terminal)["code"]
        _, headers, body = self.pair(code, status=429)
        self.assertEqual("pairing_temporarily_limited", body["error"])
        self.assertGreater(int(headers["Retry-After"]), 0)
        # Outro aparelho (outro IP) não é afetado; o código continua válido.
        self.pair(code, ip="10.250.250.250")

    def test_csrf_origin_and_transport(self):
        unit = self.fixture()[0]
        code = self.code(unit, self.terminal(unit))["code"]
        path = "/v1/tablet/pairing"
        base = {"X-Forwarded-For": self.ip, "X-Forwarded-Proto": "https"}
        # Sem o cabeçalho anti-CSRF (formulário de outro site): recusado.
        status, _, body = self.request("POST", path, {"code": code}, headers=base)
        self.assertEqual((403, "csrf_check_failed"), (status, body["error"]))
        status, _, body = self.request("POST", path, {"code": code},
                                       headers=dict(base, **CSRF, **{"Sec-Fetch-Site": "cross-site"}))
        self.assertEqual((403, "csrf_check_failed"), (status, body["error"]))
        # Origem estranha (mesmo com o cabeçalho): recusada antes do serviço.
        status, _, body = self.request("POST", path, {"code": code},
                                       headers=dict(base, **CSRF, Origin="https://atacante.example"))
        self.assertEqual((403, "browser_integration_not_enabled"), (status, body["error"]))
        # HTTP simples vindo da rede (sem proxy HTTPS): exige HTTPS, sem TabletAllowHttp.
        self.assertEqual("https_required", self.pair(code, status=403, https=False)[2]["error"])
        self.assertEqual("https_required", self.identity(None, status=403, https=False)[1]["error"])
        # Pelo proxy HTTPS funciona; o código não foi gasto pelas tentativas recusadas.
        self.pair(code)

    def test_loopback_http_without_secure_flag(self):
        # Proxy do Vite / navegador no próprio servidor: HTTP em loopback, cookie sem Secure.
        unit = self.fixture()[0]
        code = self.code(unit, self.terminal(unit))["code"]
        status, headers, body = self.request("POST", "/v1/tablet/pairing", {"code": code}, headers=CSRF)
        self.assertEqual(201, status, body)
        self.assertNotIn("Secure", headers["Set-Cookie"])
        secret = headers["Set-Cookie"].split(";", 1)[0].split("=", 1)[1]
        self.assertEqual(200, self.request("GET", "/v1/tablet/terminal",
                                           headers={"Cookie": "rf_terminal=" + secret})[0])

    def test_inactive_terminal_table_and_rebinding(self):
        unit = self.fixture()[0]
        terminal = self.terminal(unit)
        secret = self.pair(self.code(unit, terminal)["code"])[0]
        path = f"{unit['terminals']}/{terminal['id']}"
        body = {"name": terminal["name"], "table_id": unit["tables"][0]["id"], "active": False}
        self.ok("PUT", path, body, status=428)
        self.ok("PUT", path, body, status=412, headers={"If-Match": '"9"'})
        updated = self.ok("PUT", path, body, headers={"If-Match": '"1"'})[1]
        self.assertEqual(("inactive", False), (updated["status"], updated["active"]))
        self.identity(secret, status=401)
        self.assertEqual("terminal_inactive", self.ok("POST", path + "/pairing-code", status=409)[1]["error"])
        # Reativar em outra mesa (troca de vínculo) e parear de novo.
        updated = self.ok("PUT", path, dict(body, active=True, table_id=unit["tables"][1]["id"]),
                          headers={"If-Match": '"2"'})[1]
        self.assertEqual(("unpaired", "2"), (updated["status"], updated["table_identification"]))
        secret = self.pair(self.code(unit, terminal)["code"])[0]
        self.assertEqual("2", self.identity(secret)[1]["table"]["identification"])
        # Trocar a mesa com o aparelho pareado revoga a credencial.
        self.ok("PUT", path, dict(body, active=True), headers={"If-Match": '"3"'})
        self.identity(secret, status=401)

        # Mesa inativa: credencial deixa de valer e não se gera código.
        secret = self.pair(self.code(unit, terminal)["code"])[0]
        table = unit["tables"][0]
        self.ok("PUT", f"{unit['base']}/tables/{table['id']}", {"room_id": unit["room"]["id"], "identification": "1",
                                                               "active": False}, headers={"If-Match": '"1"'})
        self.identity(secret, status=401)
        self.assertEqual("table_inactive", self.ok("POST", path + "/pairing-code", status=409)[1]["error"])
        self.assertEqual("table_inactive", self.ok("POST", unit["terminals"], {
            "name": "Mesa parada", "table_id": table["id"]}, status=422)[1]["error"])

    def test_isolation_between_establishments_tables_and_permissions(self):
        center, beach = self.fixture()
        terminal = self.terminal(center)
        other = self.terminal(beach)
        secret = self.pair(self.code(center, terminal)["code"])[0]
        # Filial errada na URL administrativa: o terminal não existe ali.
        self.ok("GET", f"{beach['terminals']}/{terminal['id']}", status=404)
        self.ok("POST", f"{beach['terminals']}/{terminal['id']}/pairing-code", status=404)
        self.ok("POST", center["terminals"], {"name": "Cruzado", "table_id": beach["tables"][1]["id"]}, status=422)
        # O tablet não escolhe mesa nem filial: parâmetros na URL são ignorados.
        body = self.tablet("GET", f"/v1/tablet/terminal?table_id={beach['tables'][0]['id']}"
                                  f"&establishment_id={beach['id']}", cookie=secret)[2]
        self.assertEqual((center["id"], center["tables"][0]["id"]), (body["establishment"]["id"], body["table"]["id"]))
        self.assertNotEqual(other["id"], body["terminal_id"])
        # Cookie do tablet não autentica rotas administrativas; token administrativo não autentica o tablet.
        status, _, body = self.request("GET", center["terminals"], headers={"Cookie": "rf_terminal=" + secret})
        self.assertEqual((401, "invalid_session"), (status, body["error"]))
        status, _, body = self.request("GET", "/v1/tablet/terminal", token=self.token,
                                       headers={"X-Forwarded-For": self.ip, "X-Forwarded-Proto": "https"})
        self.assertEqual((401, "invalid_terminal"), (status, body["error"]))

        # Permissões: leitura não escreve; escopo de uma filial não alcança a outra; pedidos não gerem terminais.
        company = center["company"]["id"]
        reader = self.member(company, center["id"], ["terminals.read"])
        self.ok("GET", center["terminals"], token=reader)
        self.ok("POST", f"{center['terminals']}/{terminal['id']}/pairing-code", status=403, token=reader)
        self.ok("POST", f"{center['terminals']}/{terminal['id']}/revoke", status=403, token=reader)
        self.ok("GET", beach["terminals"], status=403, token=reader)
        waiter = self.member(company, center["id"], ["orders.read", "orders.write"])
        self.ok("GET", center["terminals"], status=403, token=waiter)
        manager = self.member(company, center["id"], ["terminals.read", "terminals.write"])
        self.code(center, terminal)
        self.ok("POST", f"{center['terminals']}/{terminal['id']}/pairing-code", status=201, token=manager)
        self.ok("POST", f"{beach['terminals']}/{other['id']}/pairing-code", status=403, token=manager)

    def test_identity_survives_server_restart(self):
        unit = self.fixture()[0]
        secret = self.pair(self.code(unit, self.terminal(unit))["code"])[0]
        type(self).stop_server()
        type(self).start_server()
        self.token = self.sign_in()
        self.assertEqual(unit["tables"][0]["id"], self.identity(secret)[1]["table"]["id"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
