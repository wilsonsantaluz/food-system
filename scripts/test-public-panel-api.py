"""Painel público e rastreamento (Fase F) contra a API real, em banco descartável."""
import http.cookiejar
import importlib.util
import json
from pathlib import Path
import urllib.error
import urllib.request
import unittest
import uuid

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)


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
                payload = response.read()
                return response.status, json.loads(payload) if payload else {}
        except urllib.error.HTTPError as error:
            payload = error.read()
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
        # A credencial de display não abre as rotas do tablet.
        status, _ = client.request("GET", "/v1/tablet/terminal")
        self.assertEqual(401, status)


if __name__ == "__main__":
    unittest.main(verbosity=2)
