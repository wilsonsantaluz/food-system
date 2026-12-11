"""Terminais de autoatendimento (Fase 9.2) contra a API real, em banco temporário.

Pareamento por código (uso único, validade, tentativas), credencial HttpOnly do tablet,
revogação, terminal/mesa inativos, isolamento entre filiais e permissões, CSRF e origem,
persistência após reiniciar o servidor; cardápio digital da Fase 9.3 (menu do salão vigente da
filial do terminal, opções e imagens só de produtos do cardápio). O servidor sobe com TrustProxy=true para simular o
proxy HTTPS (X-Forwarded-Proto) e tablets em IPs da rede (X-Forwarded-For). Nunca usa o banco real.
"""
import concurrent.futures
from contextlib import closing
import hashlib
import importlib.util
import base64
import json
from pathlib import Path
import subprocess
import time
import unittest
import urllib.error
import urllib.request
import uuid
import struct
import zlib

import fbdb

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)

MEMBER_PASSWORD = "RhemAliceFood public member fixture 2026!"
CSRF = {"X-RhemAlice-Terminal": "1"}


def png(width=2, height=3):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
    raw = b"".join(b"\x00" + b"\xff\x00\x00" * width for _ in range(height))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)) +
            chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))


class TerminalsApiTests(unittest.TestCase):
    request = security.SecurityApiTests.request
    sign_in = security.SecurityApiTests.sign_in

    @classmethod
    def setUpClass(cls):
        security.SecurityApiTests.setUpClass.__func__(cls)
        # Reinicia já com o proxy confiável (o bootstrap do administrador foi feito acima).
        cls.stop_server()
        cls.env["RHEMALICE_FOOD_TRUST_PROXY"] = "true"
        # O build local pode ter um INI de desenvolvimento com TabletAllowHttp=true.
        # Os testes de transporte exigem o padrão de produção: nada de tablet por HTTP.
        cls.env["RHEMALICE_FOOD_TABLET_ALLOW_HTTP"] = "false"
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
        # Fase 9.9: a mesa não faz parte do cadastro; table_index fica por compatibilidade
        # dos chamadores e não é enviado.
        return self.ok("POST", unit["terminals"],
                       {"name": name or "Tablet " + uuid.uuid4().hex[:6]}, status=201)[1]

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
        headers, terminal = self.ok("POST", unit["terminals"], {"name": "Tablet mesa 1"}, status=201)
        self.assertEqual('"1"', headers["ETag"])
        # O cadastro não tem mesa fixa; o nome é obrigatório e definido no gerenciamento.
        self.assertEqual(("unpaired", "", ""), (terminal["status"], terminal["table_identification"],
                                                 terminal["room_name"]))
        other = self.ok("POST", unit["terminals"], {"name": "Outro"}, status=201)[1]
        self.assertEqual("", other["table_id"])
        for body in ({"active": True}, {"name": ""}, {"name": "   "}):
            self.assertEqual('required_field:name', self.ok('POST', unit['terminals'], body, status=422)[1]['error'])
        free = self.ok("POST", unit["terminals"], {"name": "Tablet livre"}, status=201)[1]
        self.assertFalse(free['auto_name'])
        self.assertEqual(("", True, "unpaired"), (free["table_id"], free["table_active"], free["status"]))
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
        # Fase 9.9: a mesa aparece só depois de o garçom iniciar o atendimento.
        self.assertEqual({"terminal_id": terminal["id"], "name": "Tablet mesa 1",
                          "company": {"id": unit["company"]["id"], "name": unit["company"]["name"], "logo_url": None},
                          "establishment": {"id": unit["id"], "name": "Centro"},
                          "table": None}, identity)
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

    def test_fixed_name_activation_and_permanent_delete(self):
        unit = self.fixture()[0]
        terminal = self.ok('POST', unit['terminals'], {'name': 'Tablet gerenciado', 'active': False}, 201)[1]
        path = unit['terminals'] + '/' + terminal['id']
        terminal = self.ok('PUT', path, {'name': terminal['name'], 'active': True},
                           headers={'If-Match': '"' + str(terminal['version']) + '"'})[1]
        self.assertTrue(terminal['active'])
        self.assertEqual('Tablet gerenciado', terminal['name'])
        # Legacy auto_name flags must not let device metadata replace the administrative name.
        with self.db() as database:
            database.execute('UPDATE table_terminals SET auto_name=1 WHERE id=?', [terminal['id']])
        code = self.code(unit, terminal)['code']
        status, headers, _ = self.tablet('POST', '/v1/tablet/pairing',
                                       {'code': code, 'platform': 'Android', 'model': 'Nome do aparelho'})
        self.assertEqual(201, status)
        secret = headers['Set-Cookie'].split(';', 1)[0].split('=', 1)[1]
        terminal = self.ok('GET', path)[1]
        self.assertEqual('Tablet gerenciado', terminal['name'])
        self.assertEqual('Nome do aparelho', terminal['device_model'])
        self.ok('PUT', path, {'name': ' ', 'active': True}, status=422,
                headers={'If-Match': '"' + str(terminal['version']) + '"'})
        self.ok('DELETE', path, status=204, headers={'If-Match': '"' + str(terminal['version']) + '"'})
        self.ok('GET', path, status=404)
        self.identity(secret, status=401)

        protected = self.terminal(unit, name='Terminal com histórico')
        protected_path = unit['terminals'] + '/' + protected['id']
        with self.db() as database:
            database.execute('INSERT INTO service_requests '
                '(id,company_id,establishment_id,table_id,terminal_id,kind,status,created_at) '
                'VALUES (?,?,?,?,?,?,?,?)', [str(uuid.uuid4()), unit['company']['id'], unit['id'],
                unit['tables'][0]['id'], protected['id'], 'help', 'resolved', '2026-12-02T10:00:00Z'])
        self.assertEqual('record_in_use', self.ok('DELETE', protected_path, status=409,
            headers={'If-Match': '"' + str(protected['version']) + '"'})[1]['error'])
        self.ok('GET', protected_path)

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
        # A configuração inicial continua acessível por HTTP, inclusive para um aparelho da rede.
        request = urllib.request.Request(self.url + "/setup", headers={"X-Forwarded-For": self.ip})
        with self.opener.open(request, timeout=8) as response:
            self.assertEqual(200, response.status)
            self.assertIn(b"RhemAlice-Food", response.read())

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

    def test_inactive_and_rebinding(self):
        unit = self.fixture()[0]
        terminal = self.terminal(unit)
        secret = self.pair(self.code(unit, terminal)["code"])[0]
        path = f"{unit['terminals']}/{terminal['id']}"
        body = {"name": terminal["name"], "active": False}
        self.ok("PUT", path, body, status=428)
        self.ok("PUT", path, body, status=412, headers={"If-Match": '"9"'})
        updated = self.ok("PUT", path, body, headers={"If-Match": '"1"'})[1]
        self.assertEqual(("inactive", False), (updated["status"], updated["active"]))
        self.identity(secret, status=401)
        self.assertEqual("terminal_inactive", self.ok("POST", path + "/pairing-code", status=409)[1]["error"])
        # Reativar (sem mesa no cadastro) e parear de novo; o vínculo é do aparelho, não da mesa.
        updated = self.ok("PUT", path, {"name": terminal["name"], "active": True},
                          headers={"If-Match": '"2"'})[1]
        self.assertEqual(("unpaired", ""), (updated["status"], updated["table_identification"]))
        secret = self.pair(self.code(unit, terminal)["code"])[0]
        # Mesmo com a mesa 1 inativa, o terminal da filial continua válido: a mesa só é exigida
        # quando o garçom inicia o atendimento (coberto na suíte de sessão).
        table = unit["tables"][0]
        self.ok("PUT", f"{unit['base']}/tables/{table['id']}", {"room_id": unit["room"]["id"], "identification": "1",
                                                               "active": False}, headers={"If-Match": '"1"'})
        self.identity(secret)
        # table_id enviado por cliente antigo é aceito e ignorado.
        legacy = self.ok("POST", unit["terminals"], {"name": "Cliente antigo", "table_id": table["id"]},
                         status=201)[1]
        self.assertEqual("", legacy["table_id"])

    def test_isolation_between_establishments_tables_and_permissions(self):
        center, beach = self.fixture()
        terminal = self.terminal(center)
        other = self.terminal(beach)
        secret = self.pair(self.code(center, terminal)["code"])[0]
        # Filial errada na URL administrativa: o terminal não existe ali.
        self.ok("GET", f"{beach['terminals']}/{terminal['id']}", status=404)
        self.ok("POST", f"{beach['terminals']}/{terminal['id']}/pairing-code", status=404)
        # Fase 9.9: o cadastro ignora table_id e nunca cria vínculo com mesa de outra filial.
        cross = self.ok("POST", center["terminals"], {"name": "Cruzado",
                                                      "table_id": beach["tables"][1]["id"]}, status=201)[1]
        self.assertEqual("", cross["table_id"])
        # O tablet não escolhe mesa nem filial: parâmetros na URL são ignorados.
        body = self.tablet("GET", f"/v1/tablet/terminal?table_id={beach['tables'][0]['id']}"
                                  f"&establishment_id={beach['id']}", cookie=secret)[2]
        self.assertEqual(center["id"], body["establishment"]["id"])
        self.assertIsNone(body["table"])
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
        body = self.identity(secret)[1]
        # A credencial do aparelho sobrevive ao reinício; a mesa só entra com a sessão do garçom.
        self.assertEqual(unit["id"], body["establishment"]["id"])
        self.assertIsNone(body["table"])


    # ---- 9.3 cardápio digital ---------------------------------------------------------------

    def tablet_raw(self, path, cookie=None):
        headers = {"X-Forwarded-For": self.ip, "X-Forwarded-Proto": "https"}
        if cookie:
            headers["Cookie"] = "rf_terminal=" + cookie
        request = urllib.request.Request(self.url + path, headers=headers)
        try:
            response = self.opener.open(request, timeout=8)
        except urllib.error.HTTPError as error:
            response = error
        with response:
            return response.status, dict(response.headers), response.read()

    def menu_catalog(self, units):
        company = units[0]["company"]["id"]
        cbase = "/v1/companies/" + company
        drinks = self.ok("POST", cbase + "/categories", {"name": "Bebidas", "position": 2}, status=201)[1]
        dishes = self.ok("POST", cbase + "/categories", {"name": "Pratos", "position": 1}, status=201)[1]
        unit = self.ok("POST", cbase + "/units", {"code": "UN", "description": "Unidade"}, status=201)[1]
        products = {}
        for code, category in (("SUCO", drinks), ("AGUA", drinks), ("PF", dishes), ("PUDIM", dishes),
                               ("BOLO", dishes), ("CAFE", drinks)):
            products[code] = self.ok("POST", cbase + "/products", {
                "code": code, "description": code.title(), "category_id": category["id"],
                "unit_id": unit["id"]}, status=201)[1]["id"]
        images = {}
        for code in ("SUCO", "BOLO"):
            images[code] = self.ok("POST", f"{cbase}/products/{products[code]}/images", {
                "media_type": "image/png", "data_base64": base64.b64encode(png()).decode()}, status=201)[1]["id"]
        center, beach = units
        for code, cents in (("SUCO", 900), ("PF", 3290), ("PUDIM", 1200), ("BOLO", 1500)):
            self.ok("POST", center["base"] + "/prices", {"product_id": products[code], "channel": "salon",
                                                          "valid_from": "2020-01-01T00:00:00Z", "amount_cents": cents},
                    status=201)
        self.ok("POST", beach["base"] + "/prices", {"product_id": products["CAFE"], "channel": "salon",
                                                     "valid_from": "2020-01-01T00:00:00Z", "amount_cents": 500},
                status=201)
        self.ok("POST", center["base"] + "/prices", {"product_id": products["AGUA"], "channel": "delivery",
                                                      "valid_from": "2020-01-01T00:00:00Z", "amount_cents": 400},
                status=201)
        # Dois cardápios do salão (SUCO nos dois), um de delivery (BOLO) e o da outra filial (CAFE).
        lunch = self.ok("POST", center["base"] + "/menus", {"name": "Almoço", "channel": "salon"}, status=201)[1]
        bar = self.ok("POST", center["base"] + "/menus", {"name": "Bar", "channel": "salon"}, status=201)[1]
        delivery = self.ok("POST", center["base"] + "/menus", {"name": "Entrega", "channel": "delivery"}, status=201)[1]
        for menu, codes in ((lunch, ("PF", "SUCO", "PUDIM")), (bar, ("SUCO", "AGUA")), (delivery, ("BOLO",))):
            for position, code in enumerate(codes, 1):
                self.ok("POST", center["base"] + "/menu-items", {"menu_id": menu["id"], "product_id": products[code],
                                                                  "position": position}, status=201)
        other = self.ok("POST", beach["base"] + "/menus", {"name": "Praia", "channel": "salon"}, status=201)[1]
        self.ok("POST", beach["base"] + "/menu-items", {"menu_id": other["id"], "product_id": products["CAFE"]},
                status=201)
        # PUDIM indisponível na filial: some do cardápio (mesma regra do Desktop).
        self.ok("POST", center["base"] + "/product-availability", {"product_id": products["PUDIM"],
                                                                    "available": False}, status=201)
        group = self.ok("POST", cbase + "/option-groups", {"question": "Gelo?", "min_answers": 0, "max_answers": 1,
                                                           "min_quantity": 1, "max_quantity": 1,
                                                           "pricing": "additional"}, status=201)[1]
        self.ok("POST", cbase + "/option-group-items", {"option_group_id": group["id"], "description": "Com gelo",
                                                         "additional_cents": 0, "included": True}, status=201)
        self.ok("POST", cbase + "/product-option-groups", {"product_id": products["SUCO"],
                                                            "option_group_id": group["id"]}, status=201)
        return products, images, group

    def test_tablet_menu_options_and_images(self):
        units = self.fixture()
        products, images, group = self.menu_catalog(units)
        secret = self.pair(self.code(units[0], self.terminal(units[0]))["code"])[0]

        code, _, body = self.tablet("GET", "/v1/tablet/menu")
        self.assertEqual((401, "invalid_terminal"), (code, body["error"]))
        # O token administrativo não abre o cardápio do tablet.
        code, _, body = self.request("GET", "/v1/tablet/menu", token=self.token,
                                     headers={"X-Forwarded-Proto": "https"})
        self.assertEqual(401, code)
        code, _, body = self.tablet("GET", "/v1/tablet/menu", cookie=secret, https=False)
        self.assertEqual((403, "https_required"), (code, body["error"]))

        code, _, menu = self.tablet("GET", "/v1/tablet/menu", cookie=secret)
        self.assertEqual(200, code, menu)
        self.assertEqual("BRL", menu["currency"])
        # Um item por produto (SUCO está nos dois cardápios), sem delivery, indisponível ou outra filial.
        self.assertEqual(["PF", "SUCO", "AGUA"], [item["code"] for item in menu["items"]])
        self.assertEqual(["Pratos", "Bebidas"], menu["categories"])
        by_code = {item["code"]: item for item in menu["items"]}
        self.assertEqual({"product_id": products["SUCO"], "code": "SUCO", "description": "Suco", "composition": None,
                          "category": "Bebidas", "unit": "UN", "available": True, "amount_cents": 900,
                          "has_sizes": False, "sizes": [],
                          "image_url": "/v1/tablet/product-images/" + images["SUCO"]}, by_code["SUCO"])
        # Sem preço vigente no salão: aparece, mas indisponível para pedir.
        self.assertEqual((False, None, None), (by_code["AGUA"]["available"], by_code["AGUA"]["amount_cents"],
                                               by_code["AGUA"]["image_url"]))
        self.assertNotIn("menu_id", by_code["PF"])

        code, headers, content = self.tablet_raw(by_code["SUCO"]["image_url"], secret)
        self.assertEqual((200, "image/png", png()), (code, headers["Content-Type"], content))
        self.assertEqual("nosniff", headers["X-Content-Type-Options"])
        self.assertEqual(401, self.tablet_raw(by_code["SUCO"]["image_url"])[0])
        # Imagem de produto fora do cardápio do salão (BOLO só no delivery) e id inválido: 404.
        self.assertEqual(404, self.tablet_raw("/v1/tablet/product-images/" + images["BOLO"], secret)[0])
        self.assertEqual(404, self.tablet_raw("/v1/tablet/product-images/nao-e-id", secret)[0])

        code, _, options = self.tablet("GET", f"/v1/tablet/products/{products['SUCO']}/options", cookie=secret)
        self.assertEqual(200, code, options)
        self.assertEqual([group["id"]], [g["id"] for g in options["data"]])
        self.assertEqual(("Gelo?", "Com gelo", True), (options["data"][0]["question"],
                                                       options["data"][0]["options"][0]["description"],
                                                       options["data"][0]["options"][0]["included"]))
        self.assertEqual([], self.tablet("GET", f"/v1/tablet/products/{products['PF']}/options",
                                         cookie=secret)[2]["data"])
        for name in ("AGUA", "PUDIM", "BOLO", "CAFE"):  # sem preço, indisponível, delivery, outra filial
            self.assertEqual(404, self.tablet("GET", f"/v1/tablet/products/{products[name]}/options",
                                              cookie=secret)[0], name)

        # Terminal da outra filial vê só o próprio cardápio (CAFE) e não abre a imagem do SUCO.
        beach = self.pair(self.code(units[1], self.terminal(units[1]))["code"])[0]
        self.assertEqual(["CAFE"], [i["code"] for i in self.tablet("GET", "/v1/tablet/menu", cookie=beach)[2]["items"]])
        self.assertEqual(404, self.tablet_raw("/v1/tablet/product-images/" + images["SUCO"], beach)[0])

        # Disponibilidade vale na próxima consulta; revogação também.
        self.ok("POST", units[0]["base"] + "/product-availability", {"product_id": products["SUCO"],
                                                                      "available": False}, status=201)
        self.assertEqual(["PF", "AGUA"], [i["code"] for i in self.tablet("GET", "/v1/tablet/menu",
                                                                         cookie=secret)[2]["items"]])
        self.assertEqual(404, self.tablet_raw("/v1/tablet/product-images/" + images["SUCO"], secret)[0])
        terminal_id = self.identity(secret)[1]["terminal_id"]
        self.ok("POST", f"{units[0]['terminals']}/{terminal_id}/revoke")
        self.assertEqual(401, self.tablet("GET", "/v1/tablet/menu", cookie=secret)[0])
        self.assertEqual(401, self.tablet_raw("/v1/tablet/product-images/" + images["SUCO"], secret)[0])

if __name__ == "__main__":
    unittest.main(verbosity=2)
