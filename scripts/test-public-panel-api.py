"""Painel público e rastreamento (Fase F) contra a API real, em banco descartável."""
import http.cookiejar
import importlib.util
import json
from datetime import datetime, timedelta, timezone
from pathlib import Path
import re
import subprocess
import time
import urllib.error
import urllib.request
import unittest
import uuid

import fbdb

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)
_spec = importlib.util.spec_from_file_location("test_terminals_api", Path(__file__).with_name("test-terminals-api.py"))
terminals = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(terminals)


class CookieClient:
    def __init__(self, url):
        self.url = url
        self.jar = http.cookiejar.CookieJar()
        self.opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(self.jar),
                                                  urllib.request.ProxyHandler({}))

    def request(self, method, path, body=None, headers=None):
        data = None
        head = {"Accept": "application/json", "X-RhemAlice-Panel": "1"}
        if body is not None:
            data = json.dumps(body).encode("utf-8")
            head["Content-Type"] = "application/json"
        if headers:
            head.update(headers)
        request = urllib.request.Request(self.url + path, data=data, headers=head, method=method)
        try:
            with self.opener.open(request, timeout=10) as response:
                self.last_headers = dict(response.headers)
                payload = response.read()
                return response.status, json.loads(payload) if payload else {}
        except urllib.error.HTTPError as error:
            try:
                self.last_headers = dict(error.headers)
                payload = error.read()
            finally:
                error.close()
            return error.code, json.loads(payload) if payload else {}


class PublicPanelTests(unittest.TestCase):
    setUpClass = classmethod(security.SecurityApiTests.setUpClass.__func__)
    tearDownClass = classmethod(security.SecurityApiTests.tearDownClass.__func__)
    request = security.SecurityApiTests.request
    sign_in = security.SecurityApiTests.sign_in

    def ok(self, method, path, body=None, status=200, headers=None):
        code, response_headers, payload = self.request(method, path, body, token=self.token, headers=headers)
        self.assertEqual(status, code, (method, path, payload))
        return response_headers, payload

    def fixture(self):
        suffix = uuid.uuid4().hex[:6]
        group = self.ok("POST", "/v1/economic-groups", {"name": "Painel " + suffix}, status=201)[1]
        company = self.ok("POST", "/v1/companies", {"name": "Empresa " + suffix,
                                                    "economic_group_id": group["id"]}, status=201)[1]
        unit = self.ok("POST", "/v1/establishments", {"name": "Filial", "company_id": company["id"]}, status=201)[1]
        cbase = f"/v1/companies/{company['id']}"
        ebase = f"/v1/establishments/{unit['id']}"
        measure = self.ok("POST", cbase + "/units", {"code": "UN", "description": "Unidade"}, status=201)[1]
        category = self.ok("POST", cbase + "/categories", {"name": "Cozinha"}, status=201)[1]
        product = self.ok("POST", cbase + "/products", {"code": "PUB", "description": "Prato público",
                                                        "category_id": category["id"], "unit_id": measure["id"]},
                          status=201)[1]
        for channel in ("salon", "delivery"):
            self.ok("POST", ebase + "/prices", {"product_id": product["id"], "channel": channel,
                                                "valid_from": "2020-01-01T00:00:00Z", "amount_cents": 900},
                    status=201)
            menu = self.ok("POST", ebase + "/menus", {"name": "Retirada " + channel, "channel": channel},
                           status=201)[1]
            self.ok("POST", ebase + "/menu-items", {"menu_id": menu["id"], "product_id": product["id"]},
                    status=201)
        sector = self.ok("POST", ebase + "/production-sectors", {"name": "Cozinha"}, status=201)[1]
        self.ok("POST", ebase + "/sector-categories", {"category_id": category["id"],
                                                       "production_sector_id": sector["id"]}, status=201)
        view = self.ok("GET", ebase + "/menu-view?channel=salon")[1]["items"]
        assert product["id"] in [item["product_id"] for item in view], view
        return {"company": company, "unit": unit, "cbase": cbase, "ebase": ebase,
                "product": product, "orders": ebase + "/orders"}

    def panel_terminal(self, fixture, name="TV Salão"):
        terminal = self.ok("POST", fixture["ebase"] + "/table-terminals",
                           {"name": name, "kind": "display"}, status=201)[1]
        code = self.ok("POST", fixture["ebase"] + f"/table-terminals/{terminal['id']}/pairing-code",
                       status=201)[1]
        client = CookieClient(type(self).url)
        status, body = client.request("POST", "/v1/public/panel/pairing",
                                      {"code": code["code"], "platform": "linux", "model": "TV"})
        self.assertEqual(201, status, body)
        return terminal, client

    def order(self, fixture, channel="pickup"):
        order = self.ok("POST", fixture["orders"], {"channel": channel}, status=201)[1]
        path = f"{fixture['orders']}/{order['id']}"
        self.ok("POST", path + "/items", {"product_id": fixture["product"]["id"], "quantity": 1}, status=201)
        self.ok("POST", path + "/send")
        board = self.ok("GET", fixture["ebase"] + "/production/board")[1]["data"]
        return order, path, board[0]

    def db(self):
        return fbdb.connect(Path(self.directory.name))

    def cookie(self, client, name):
        return next((item.value for item in client.jar if item.name == name), "")

    def settings_payload(self, fixture, version=None):
        settings = self.ok("GET", fixture["ebase"] + "/public-panel/settings")[1]
        fields = ("display_name", "mode", "theme", "show_counter", "show_pickup", "show_delivery",
                  "refresh_seconds", "highlight_seconds", "remain_seconds", "credential_days",
                  "tracking_after_hours", "tracking_absolute_hours", "audio_enabled", "institutional_message")
        return {key: settings[key] for key in fields}

    def stop_server(self):
        cls = type(self)
        if cls.process.poll() is None:
            try:
                cls.process.communicate(input="\n", timeout=8)
            except subprocess.TimeoutExpired:
                cls.process.kill()
                cls.process.communicate()

    def start_server(self):
        cls = type(self)
        cls.process = subprocess.Popen([str(security.BIN / "RhemAliceFood.Server.exe")],
                                       stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                       stderr=subprocess.PIPE, text=True, encoding="utf-8",
                                       errors="replace", env=cls.env)
        for _ in range(70):
            try:
                with cls.opener.open(cls.url + "/health", timeout=1) as response:
                    if response.status == 200:
                        return
            except (OSError, urllib.error.URLError):
                time.sleep(0.1)
        self.fail("servidor não reiniciou")

    def log_text(self):
        return "".join(path.read_text(encoding="utf-8", errors="replace")
                       for path in Path(self.directory.name).rglob("*.log"))

    def test_panel_pairing_projection_and_revocation(self):
        self.token = self.sign_in()
        fixture = self.fixture()
        order, path, item = self.order(fixture)
        self.ok("POST", fixture["ebase"] + f"/production/items/{item['id']}/start",
                headers={"If-Match": '"%d"' % item["version"]})
        terminal, client = self.panel_terminal(fixture)
        status, panel = client.request("GET", "/v1/public/panel")
        self.assertEqual(200, status, panel)
        self.assertTrue(panel["settings"]["display_name"])
        self.assertEqual(1, len(panel["orders"]))
        public = panel["orders"][0]
        self.assertEqual("preparing", public["status"])
        self.assertNotIn("order_id", public)
        self.assertNotIn("amount_cents", public)
        self.assertNotIn("customer_name", public)
        self.assertNotIn("actor_id", public)
        text = json.dumps(panel).lower()
        for forbidden in ("total_cents", "customer", "payment", "actor", "terminal", "order_id", "note"):
            self.assertNotIn(forbidden, text)
        self.assertEqual(order["call_number"] or str(order["number"]), public["public_code"])
        self.assertEqual([], [key for key in panel if key in ("token", "secret")])
        settings = self.ok("GET", fixture["ebase"] + "/public-panel/settings")[1]
        self.assertEqual(0, settings["version"])
        saved = self.ok("PUT", fixture["ebase"] + "/public-panel/settings", {
            **{key: settings[key] for key in ("display_name", "mode", "theme", "show_counter", "show_pickup",
                                              "show_delivery", "refresh_seconds", "highlight_seconds",
                                              "remain_seconds", "credential_days", "tracking_after_hours",
                                              "tracking_absolute_hours", "audio_enabled", "institutional_message")},
            "display_name": "Painel Teste", "theme": "light"}, headers={"If-Match": '"0"'})[1]
        self.assertEqual(("Painel Teste", "light", 1), (saved["display_name"], saved["theme"], saved["version"]))
        stale = {key: value for key, value in saved.items() if key != "version"}
        self.ok("PUT", fixture["ebase"] + "/public-panel/settings", stale,
                headers={"If-Match": '"0"'}, status=409)

        self.ok("POST", fixture["ebase"] + f"/table-terminals/{terminal['id']}/revoke")
        status, body = client.request("GET", "/v1/public/panel")
        self.assertEqual(401, status, body)

    def test_tracking_token_exchange_invalid_and_revoked(self):
        self.token = self.sign_in()
        fixture = self.fixture()
        order, path, item = self.order(fixture)
        issued = self.ok("POST", path + "/tracking-token", status=201)[1]
        self.assertIn("token", issued)
        self.assertNotIn(order["id"], issued["path"])
        tracking = CookieClient(type(self).url)
        status, body = tracking.request("POST", "/v1/public/tracking/session", {"token": issued["token"]})
        self.assertEqual(200, status, body)
        self.assertEqual("Recebido", body["status_text"])
        self.assertNotIn("order_id", body)
        self.assertNotIn("actor_id", body["events"][0] if body["events"] else {})
        text = json.dumps(body).lower()
        for forbidden in ("total_cents", "customer", "payment", "actor", "terminal", "order_id", "reason"):
            self.assertNotIn(forbidden, text)
        status, again = tracking.request("GET", "/v1/public/tracking")
        self.assertEqual(200, status, again)
        self.assertEqual(body["public_code"], again["public_code"])
        status, invalid = tracking.request("POST", "/v1/public/tracking/session", {"token": "0" * 64})
        self.assertEqual(404, status, invalid)
        self.ok("DELETE", path + "/tracking-token", status=204)
        status, revoked = tracking.request("GET", "/v1/public/tracking")
        self.assertEqual(404, status, revoked)

    def test_panel_pairing_expiry_cookie_lifetime_renewal_and_revocation(self):
        self.token = self.sign_in()
        fixture = self.fixture()
        terminal = self.ok("POST", fixture["ebase"] + "/table-terminals",
                           {"name": "TV validade", "kind": "display"}, status=201)[1]
        expired = self.ok("POST", fixture["ebase"] + f"/table-terminals/{terminal['id']}/pairing-code",
                          status=201)[1]
        with self.db() as database:
            database.execute("UPDATE table_terminal_pairing_codes SET expires_at='2020-01-01T00:00:00Z' "
                             "WHERE terminal_id=? AND consumed_at IS NULL", [terminal["id"]])
        client = CookieClient(type(self).url)
        status, body = client.request("POST", "/v1/public/panel/pairing", {"code": expired["code"]})
        self.assertEqual((422, "pairing_code_expired"), (status, body["error"]))

        # Validade da credencial: o cookie do painel recebe o Max-Age configurado e é renovado a cada leitura.
        settings = self.ok("GET", fixture["ebase"] + "/public-panel/settings")[1]
        payload = self.settings_payload(fixture)
        payload["credential_days"] = 1
        self.ok("PUT", fixture["ebase"] + "/public-panel/settings", payload,
                headers={"If-Match": '"%d"' % settings["version"]})
        code = self.ok("POST", fixture["ebase"] + f"/table-terminals/{terminal['id']}/pairing-code",
                       status=201)[1]
        client = CookieClient(type(self).url)
        status, panel = client.request("POST", "/v1/public/panel/pairing", {"code": code["code"]})
        self.assertEqual(201, status, panel)
        cookie = client.last_headers.get("Set-Cookie", "")
        for flag in ("HttpOnly", "SameSite=Strict", "Path=/v1/public/panel"):
            self.assertIn(flag, cookie)
        max_age = int(re.search(r"Max-Age=(\d+)", cookie).group(1))
        self.assertTrue(86000 <= max_age <= 86400, cookie)
        secret = self.cookie(client, "rf_panel")
        self.assertRegex(secret, "^[0-9a-f]{64}$")
        with self.db() as database:
            stored = database.execute(
                "SELECT secret_hash, expires_at FROM table_terminal_credentials "
                "WHERE terminal_id=? AND revoked_at IS NULL", [terminal["id"]]).fetchall()
        self.assertEqual(1, len(stored))
        self.assertNotEqual(secret, stored[0][0])
        # A validade absoluta configura a credencial e não é estendida pela leitura do cookie.
        expires_at = stored[0][1]
        self.assertIsNotNone(expires_at)
        expected = datetime.now(timezone.utc) + timedelta(days=1)
        actual = datetime.fromisoformat(expires_at.replace("Z", "+00:00"))
        self.assertLess(abs((actual - expected).total_seconds()), 300, expires_at)
        self.assertEqual(200, client.request("GET", "/v1/public/panel")[0])
        renewed_age = int(re.search(r"Max-Age=(\d+)", client.last_headers.get("Set-Cookie", "")).group(1))
        self.assertTrue(0 < renewed_age <= max_age)
        with self.db() as database:
            after = database.execute("SELECT expires_at FROM table_terminal_credentials "
                                     "WHERE terminal_id=? AND revoked_at IS NULL", [terminal["id"]]).fetchone()[0]
        self.assertEqual(expires_at, after)

        # Renovação = novo pareamento do mesmo display; a credencial anterior deixa de valer.
        renewal = self.ok("POST", fixture["ebase"] + f"/table-terminals/{terminal['id']}/pairing-code",
                          status=201)[1]
        renewed = CookieClient(type(self).url)
        self.assertEqual(201, renewed.request("POST", "/v1/public/panel/pairing",
                                              {"code": renewal["code"]})[0])
        self.assertEqual(401, client.request("GET", "/v1/public/panel")[0])
        self.assertEqual(200, renewed.request("GET", "/v1/public/panel")[0])
        # Revogação depois da renovação encerra a credencial nova.
        self.ok("POST", fixture["ebase"] + f"/table-terminals/{terminal['id']}/revoke")
        status, _ = renewed.request("GET", "/v1/public/panel")
        self.assertEqual(401, status)
        self.assertIn("Max-Age=0", renewed.last_headers.get("Set-Cookie", ""))

    def test_tracking_absolute_and_post_delivery_expiry(self):
        self.token = self.sign_in()
        fixture = self.fixture()
        order, path, item = self.order(fixture)
        issued = self.ok("POST", path + "/tracking-token", status=201)[1]
        tracking = CookieClient(type(self).url)
        self.assertEqual(200, tracking.request("POST", "/v1/public/tracking/session",
                                               {"token": issued["token"]})[0])
        # Expiração absoluta: o servidor recusa mesmo com o cookie de sessão ainda presente.
        with self.db() as database:
            database.execute("UPDATE order_tracking_tokens SET expires_at='2020-01-01T00:00:00Z' "
                             "WHERE order_id=?", [order["id"]])
        status, body = tracking.request("GET", "/v1/public/tracking")
        # O envelope de 404 é genérico (não distingue expirado, revogado ou inexistente).
        self.assertEqual((404, "not_found"), (status, body["error"]))

        # Novo token; entrega o item e confere a janela pós-entrega (1 hora) sem esperar de verdade.
        issued = self.ok("POST", path + "/tracking-token", status=201)[1]
        tracking = CookieClient(type(self).url)
        self.assertEqual(200, tracking.request("POST", "/v1/public/tracking/session",
                                               {"token": issued["token"]})[0])
        for action in ("start", "ready", "deliver"):
            current = self.ok("GET", fixture["ebase"] + "/production/board")[1]["data"][0]
            self.ok("POST", fixture["ebase"] + f"/production/items/{current['id']}/{action}", {"quantity": 1},
                    headers={"If-Match": '"%d"' % current["version"]})
        status, delivered = tracking.request("GET", "/v1/public/tracking")
        self.assertEqual((200, "delivered"), (status, delivered["status"]), delivered)
        settings = self.ok("GET", fixture["ebase"] + "/public-panel/settings")[1]
        payload = self.settings_payload(fixture)
        payload["tracking_after_hours"] = 1
        self.ok("PUT", fixture["ebase"] + "/public-panel/settings", payload,
                headers={"If-Match": '"%d"' % settings["version"]})
        with self.db() as database:
            database.execute("UPDATE production_items SET delivered_at='2020-01-01T00:00:00Z' "
                             "WHERE order_id=?", [order["id"]])
        status, body = tracking.request("GET", "/v1/public/tracking")
        self.assertEqual((404, "not_found"), (status, body["error"]))

    def test_panel_credential_absolute_expiry_and_tracking_permissions(self):
        self.token = self.sign_in()
        fixture = self.fixture()
        terminal, client = self.panel_terminal(fixture)
        self.assertEqual(200, client.request("GET", "/v1/public/panel")[0])
        with self.db() as database:
            database.execute("UPDATE table_terminal_credentials SET expires_at='2020-01-01T00:00:00Z' "
                             "WHERE terminal_id=? AND revoked_at IS NULL", [terminal["id"]])
        self.assertEqual(401, client.request("GET", "/v1/public/panel")[0])
        # Pareamento administrativo renova a credencial absoluta.
        code = self.ok("POST", fixture["ebase"] + f"/table-terminals/{terminal['id']}/pairing-code",
                       status=201)[1]
        renewed = CookieClient(type(self).url)
        self.assertEqual(201, renewed.request("POST", "/v1/public/panel/pairing", {"code": code["code"]})[0])
        self.assertEqual(200, renewed.request("GET", "/v1/public/panel")[0])
        # Emissão e revogação do rastreio exigem permissões próprias, não orders.read.
        order, path, _ = self.order(fixture)
        reader = terminals.TerminalsApiTests.member(self, fixture["company"]["id"], fixture["unit"]["id"],
                                                  ["orders.read"])
        self.assertEqual(403, self.request("POST", path + "/tracking-token", token=reader)[0])
        issuer = terminals.TerminalsApiTests.member(self, fixture["company"]["id"], fixture["unit"]["id"],
                                                  ["tracking.issue"])
        issued = self.request("POST", path + "/tracking-token", token=issuer)
        self.assertEqual(201, issued[0], issued[2])
        self.assertEqual(403, self.request("DELETE", path + "/tracking-token", token=issuer)[0])
        revoker = terminals.TerminalsApiTests.member(self, fixture["company"]["id"], fixture["unit"]["id"],
                                                   ["tracking.revoke"])
        self.assertEqual(204, self.request("DELETE", path + "/tracking-token", token=revoker)[0])

    def test_non_fiscal_tracking_receipt_uses_print_queue_and_revokes_previous_link(self):
        self.token = self.sign_in()
        fixture = self.fixture()
        order, path, item = self.order(fixture)
        first = self.ok("POST", path + "/tracking-token", status=201)[1]
        old_tracking = CookieClient(type(self).url)
        self.assertEqual(200, old_tracking.request("POST", "/v1/public/tracking/session",
                                                   {"token": first["token"]})[0])
        dbg_status, _, dbg_body = self.request("POST", path + "/tracking-receipt",
                                               {"base_url": "http://192.168.1.10:8090"}, token=self.token)
        if dbg_status != 201:
            print("DEBUG", dbg_status, dbg_body)
            print("\n".join(line for line in self.log_text().splitlines() if "ERROR" in line))
        printed = self.ok("POST", path + "/tracking-receipt",
                          {"base_url": "http://192.168.1.10:8090"}, status=201)[1]
        self.assertEqual(("tracking", "pending"), (printed["job"]["kind"], printed["job"]["status"]))
        content = printed["job"]["content"]
        for text in ("COMPROVANTE NAO FISCAL", "ACOMPANHAMENTO DO PEDIDO", "Pedido:",
                     "Nao substitui a NFC-e", "[[QR:http://192.168.1.10:8090/rastreio#t=" +
                     printed["tracking"]["token"] + "]]"):
            self.assertIn(text, content)
        # Não é XML fiscal nem carrega dados fiscais.
        self.assertNotIn("<NFe", content)
        self.assertNotIn("xmlns", content)
        # Em repouso o token está cifrado por DPAPI; o conteúdo guardado não o expõe.
        with self.db() as database:
            protected, stored_content = database.execute(
                "SELECT tracking_token_protected, content FROM print_jobs WHERE id=?",
                [printed["job"]["id"]]).fetchone()
        self.assertIsNotNone(protected)
        self.assertNotIn(printed["tracking"]["token"], stored_content)
        self.assertIn("{{TRACKING_TOKEN}}", stored_content)
        # Reimpressão segura: o mesmo token volta somente na leitura autorizada e é cifrado de novo.
        reprint = self.ok("POST", fixture["ebase"] + f"/print-jobs/{printed['job']['id']}/reprint",
                          status=201)[1]
        self.assertIn(printed["tracking"]["token"], reprint["content"])
        with self.db() as database:
            protected_reprint, content_reprint = database.execute(
                "SELECT tracking_token_protected, content FROM print_jobs WHERE id=?", [reprint["id"]]).fetchone()
        self.assertIsNotNone(protected_reprint)
        self.assertNotIn(printed["tracking"]["token"], content_reprint)
        # O novo comprovante revoga o link anterior; o QR impresso é o válido.
        self.assertEqual(404, old_tracking.request("GET", "/v1/public/tracking")[0])
        current = CookieClient(type(self).url)
        self.assertEqual(200, current.request("POST", "/v1/public/tracking/session",
                                              {"token": printed["tracking"]["token"]})[0])
        # Retenção: após 30 dias, comprovantes impressos saem, exceto o original de uma reimpressão.
        with self.db() as database:
            database.execute("UPDATE print_jobs SET status='printed', created_at='2020-01-01T00:00:00Z' "
                             "WHERE id IN (?, ?)", [printed["job"]["id"], reprint["id"]])
        third = self.ok("POST", path + "/tracking-receipt",
                        {"base_url": "http://192.168.1.10:8090"}, status=201)[1]
        with self.db() as database:
            ids = [row[0] for row in database.execute(
                "SELECT id FROM print_jobs WHERE order_id=?", [order["id"]])]
        self.assertIn(printed["job"]["id"], ids)
        self.assertNotIn(reprint["id"], ids)
        self.assertIn(third["job"]["id"], ids)
        # Endereço inválido e canal de salão não geram comprovante.
        self.ok("POST", path + "/tracking-receipt", {"base_url": "ftp://x"}, status=422)
        room = self.ok("POST", fixture["ebase"] + "/rooms", {"name": "Salão"}, status=201)[1]
        table = self.ok("POST", fixture["ebase"] + "/tables",
                        {"room_id": room["id"], "identification": "T1"}, status=201)[1]
        salon = self.ok("POST", fixture["orders"], {"channel": "salon", "table_id": table["id"]},
                        status=201)[1]
        self.ok("POST", fixture["orders"] + f"/{salon['id']}/tracking-receipt",
                {"base_url": "http://192.168.1.10:8090"}, status=409)
        self.assertNotIn(printed["tracking"]["token"], self.log_text())

    def test_restart_reconnect_and_credentials_never_logged(self):
        self.token = self.sign_in()
        fixture = self.fixture()
        order, path, item = self.order(fixture)
        terminal, client = self.panel_terminal(fixture)
        code = self.ok("POST", fixture["ebase"] + f"/table-terminals/{terminal['id']}/pairing-code",
                       status=201)[1]["code"]
        issued = self.ok("POST", path + "/tracking-token", status=201)[1]
        tracking = CookieClient(type(self).url)
        self.assertEqual(200, tracking.request("POST", "/v1/public/tracking/session",
                                               {"token": issued["token"]})[0])
        self.assertEqual(200, client.request("GET", "/v1/public/panel")[0])
        panel_secret = self.cookie(client, "rf_panel")
        self.assertTrue(panel_secret)

        # Queda do servidor: as leituras falham; após reiniciar, os mesmos cookies voltam a funcionar.
        self.stop_server()
        with self.assertRaises(urllib.error.URLError):
            client.request("GET", "/v1/public/panel")
        self.start_server()
        self.assertEqual(200, client.request("GET", "/v1/public/panel")[0])
        self.assertEqual(200, tracking.request("GET", "/v1/public/tracking")[0])

        logs = self.log_text()
        self.assertIn("HTTP", logs)
        for secret in (panel_secret, issued["token"], code, security.PUBLIC_PASSWORD):
            self.assertNotIn(secret, logs)

    def test_panel_rejects_tablet_credential_and_other_establishment(self):
        self.token = self.sign_in()
        fixture = self.fixture()
        other = self.fixture()
        order, _, _ = self.order(fixture)
        terminal, client = self.panel_terminal(fixture)
        self.ok("POST", other["ebase"] + "/table-terminals",
                {"name": "TV outra", "kind": "display"}, status=201)
        status, panel = client.request("GET", "/v1/public/panel")
        self.assertEqual(200, status, panel)
        self.assertTrue(all(row["public_code"] for row in panel["orders"]))
        self.assertEqual(1, len(panel["orders"]))
        self.assertEqual(order["call_number"] or str(order["number"]), panel["orders"][0]["public_code"])
        # Pedido de outra filial não entra na projeção deste painel.
        _, other_path, _ = self.order(other)
        status, panel = client.request("GET", "/v1/public/panel")
        self.assertEqual((200, 1), (status, len(panel["orders"])))
        # A credencial de display não abre as rotas do tablet.
        self.assertEqual(401, client.request("GET", "/v1/tablet/terminal")[0])

        # Credencial de tablet não abre o painel; cookies de painel e rastreamento não se misturam.
        tablet = self.ok("POST", fixture["ebase"] + "/table-terminals",
                         {"name": "Tablet isolado"}, status=201)[1]
        tablet_code = self.ok("POST", fixture["ebase"] + f"/table-terminals/{tablet['id']}/pairing-code",
                              status=201)[1]
        tablet_client = CookieClient(type(self).url)
        status, _ = tablet_client.request("POST", "/v1/tablet/pairing", {"code": tablet_code["code"]},
                                          headers={"X-RhemAlice-Terminal": "1"})
        self.assertEqual(201, status)
        self.assertEqual(401, tablet_client.request("GET", "/v1/public/panel")[0])

        issued = self.ok("POST", other_path + "/tracking-token", status=201)[1]
        tracking = CookieClient(type(self).url)
        self.assertEqual(200, tracking.request("POST", "/v1/public/tracking/session",
                                               {"token": issued["token"]})[0])
        self.assertEqual(401, tracking.request("GET", "/v1/public/panel")[0])
        self.assertEqual(404, client.request("GET", "/v1/public/tracking")[0])


if __name__ == "__main__":
    unittest.main(verbosity=2)
