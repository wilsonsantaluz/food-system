import base64
import json
import re
import tempfile
import threading
import unittest
import urllib.error
import urllib.parse
import urllib.request

import support_service

PASSWORD = "senha-de-teste-123"
AGENT = "t" * 40


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


OPENER = urllib.request.build_opener(NoRedirect)


class SupportServiceTest(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.server = support_service.make_server(("127.0.0.1", 0), self.directory.name, PASSWORD, "", AGENT)
        threading.Thread(target=self.server.serve_forever, daemon=True).start()

    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()
        self.directory.cleanup()

    def call(self, path, headers=None, data=None):
        url = f"http://127.0.0.1:{self.server.server_port}{path}"
        try:
            with OPENER.open(urllib.request.Request(url, data, headers or {}), timeout=10) as response:
                self.headers = response.headers
                return response.status, response.read()
        except urllib.error.HTTPError as error:
            self.headers = error.headers
            return error.code, error.read()

    def test_ticket_flow(self):
        mine, other = {"X-Install-Key": "a" * 36}, {"X-Install-Key": "b" * 36}
        payload = {"title": "Erro <b>", "description": "Travou", "author": "Ana",
                   "attachments": [{"name": "..\\..\\tela.png", "content": base64.b64encode(b"png").decode()}]}
        status, body = self.call("/tickets", mine, json.dumps(payload).encode())
        self.assertEqual(201, status)
        ticket = json.loads(body)["id"]

        # Isolamento entre instalações.
        self.assertEqual([], json.loads(self.call("/tickets", other)[1])["tickets"])
        reply = json.dumps({"body": "oi"}).encode()
        self.assertEqual(404, self.call(f"/tickets/{ticket}/messages", other, reply)[0])

        self.assertEqual(401, self.call("/admin")[0])
        self.assertEqual(401, self.call("/admin", {"Cookie": "support_session=9999999999.abc"})[0])
        wrong = urllib.parse.urlencode({"user": "admin", "password": "errada"}).encode()
        self.assertEqual(401, self.call("/admin/login", data=wrong)[0])
        right = urllib.parse.urlencode({"user": "admin", "password": PASSWORD, "next": "//evil.test"}).encode()
        self.assertEqual(303, self.call("/admin/login", data=right)[0])
        self.assertEqual("/admin", self.headers["Location"])
        admin = {"Cookie": self.headers["Set-Cookie"].split(";")[0]}
        page = self.call(f"/admin/t/{ticket}", admin)[1].decode()
        self.assertIn("Erro &lt;b&gt;", page)
        self.assertEqual((200, b"png"), self.call("/admin/f/1", admin))

        form = {"body": "Corrigido", "status": "resolved"}
        self.assertEqual(403, self.call(f"/admin/t/{ticket}", admin, urllib.parse.urlencode(form).encode())[0])
        form["csrf"] = re.findall(r'name="csrf" value="(\w+)"', page)[-1]
        self.assertEqual(303, self.call(f"/admin/t/{ticket}", admin, urllib.parse.urlencode(form).encode())[0])

        item = json.loads(self.call("/tickets", mine)[1])["tickets"][0]
        self.assertEqual("resolved", item["status"])
        self.assertEqual("tela.png", item["attachments"][0]["name"])
        self.assertEqual("Corrigido", item["messages"][-1]["body"])

        self.assertEqual(201, self.call(f"/tickets/{ticket}/messages", mine, reply)[0])
        self.assertEqual("open", json.loads(self.call("/tickets", mine)[1])["tickets"][0]["status"])

    def test_agent_channel(self):
        mine = {"X-Install-Key": "a" * 36}
        self.call("/tickets", mine, json.dumps({"title": "T", "description": "D"}).encode())
        good = {"Authorization": "Bearer " + AGENT}
        self.assertEqual(401, self.call("/agent/tickets")[0])
        self.assertEqual(401, self.call("/agent/tickets", {"Authorization": "Bearer x"})[0])
        self.assertEqual(1, len(json.loads(self.call("/agent/tickets", good)[1])["tickets"]))
        bad = json.dumps({"status": "xx"}).encode()
        self.assertEqual(400, self.call("/agent/tickets/1", good, bad)[0])
        ok = json.dumps({"body": "Corrigido na 0.9.40", "status": "resolved"}).encode()
        self.assertEqual(200, self.call("/agent/tickets/1", good, ok)[0])
        item = json.loads(self.call("/tickets", mine)[1])["tickets"][0]
        self.assertEqual(("resolved", "Corrigido na 0.9.40"), (item["status"], item["messages"][-1]["body"]))

    def test_agent_channel_disabled_without_token(self):
        self.server.agent_token = ""
        self.assertEqual(401, self.call("/agent/tickets", {"Authorization": "Bearer "})[0])

    def test_rejects_invalid_requests(self):
        self.assertEqual(401, self.call("/tickets")[0])
        self.assertEqual(400, self.call("/tickets", {"X-Install-Key": "a" * 36}, b"{}")[0])


if __name__ == "__main__":
    unittest.main()
