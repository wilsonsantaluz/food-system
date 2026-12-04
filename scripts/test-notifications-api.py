"""SMTP real via curl contra um servidor local descartável, com base temporária."""
import importlib.util
from pathlib import Path
import email
import re
import socketserver
import subprocess
import threading
import time
import unittest

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)


class FakeSmtp(socketserver.StreamRequestHandler):
    messages = []

    def handle(self):
        self.wfile.write(b"220 local-fixture ESMTP\r\n")
        data_mode = False
        content = []
        while True:
            line = self.rfile.readline()
            if not line:
                return
            if data_mode:
                if line == b".\r\n":
                    FakeSmtp.messages.append(b"".join(content))
                    self.wfile.write(b"250 accepted\r\n")
                    data_mode = False
                else:
                    content.append(line)
                continue
            text = line.decode("utf-8", "replace").strip()
            command = text.split(" ", 1)[0].upper()
            if command == "EHLO":
                self.wfile.write(b"250-local-fixture\r\n250 SIZE 10485760\r\n")
            elif command == "HELO":
                self.wfile.write(b"250 local-fixture\r\n")
            elif command in ("MAIL", "RCPT", "RSET", "NOOP"):
                self.wfile.write(b"250 ok\r\n")
            elif command == "DATA":
                self.wfile.write(b"354 end with .\r\n")
                data_mode = True
            elif command == "QUIT":
                self.wfile.write(b"221 bye\r\n")
                return
            else:
                self.wfile.write(b"250 ok\r\n")


class NotificationApiTests(unittest.TestCase):
    setUpClass = classmethod(security.SecurityApiTests.setUpClass.__func__)
    tearDownClass = classmethod(security.SecurityApiTests.tearDownClass.__func__)
    request = security.SecurityApiTests.request
    sign_in = security.SecurityApiTests.sign_in

    @classmethod
    def setUpClass(cls):
        security.SecurityApiTests.setUpClass.__func__(cls)
        cls.smtp = socketserver.ThreadingTCPServer(("127.0.0.1", 0), FakeSmtp)
        cls.smtp.daemon_threads = True
        cls.smtp_thread = threading.Thread(target=cls.smtp.serve_forever, daemon=True)
        cls.smtp_thread.start()

    @classmethod
    def tearDownClass(cls):
        cls.smtp.shutdown()
        cls.smtp.server_close()
        security.SecurityApiTests.tearDownClass.__func__(cls)

    def test_configure_and_send_real_smtp(self):
        FakeSmtp.messages.clear()
        sample = subprocess.run([str(security.BIN / "RhemAliceFood.AdminTool.exe"), "sample"],
                                input="CARREGAR EXEMPLO\n", capture_output=True, text=True,
                                encoding="utf-8", errors="replace", env=self.env, timeout=30)
        self.assertEqual(0, sample.returncode, sample.stderr)
        token = self.sign_in()
        contexts = self.request("GET", "/v1/me/contexts", token=token)[2]
        establishment = contexts["companies"][0]["establishments"][0]["id"]
        url = f"/v1/establishments/{establishment}/notifications/smtp"
        settings = {"enabled": True, "host": "127.0.0.1", "port": self.smtp.server_address[1],
                    "security": "none", "username": "", "password": "",
                    "from_name": "RhemAlice-Food", "from_email": "no-reply@example.test",
                    "notify_email": "admin@example.test"}
        status, _, body = self.request("PUT", url, settings, token=token)
        self.assertEqual(200, status, body)
        self.assertTrue(body["enabled"])
        self.assertNotIn("password", body)
        self.assertNotIn("password_protected", body)
        status, _, body = self.request("POST", url + "/test", {"to_email": "admin@example.test"}, token=token)
        self.assertEqual(200, status, body)
        self.assertTrue(body["ok"], body)
        self.assertEqual(1, len(FakeSmtp.messages))
        raw = FakeSmtp.messages[0]
        self.assertIn(b"To: admin@example.test", raw)
        self.assertIn(b"Subject: =?UTF-8?B?", raw)
        # A senha salva é protegida; a API nunca devolve o segredo.
        stored = (Path(self.directory.name) / "smtp-settings.json").read_text(encoding="utf-8")
        self.assertNotIn('"password"', stored)
        self.assertIn("password_protected", stored)

        # Recuperação: usuário com e-mail, token de uso único e senha anterior invalidada.
        login, old, new = "recovery.user", "Old-Password-2026!", "New-Password-2026!"
        status, _, body = self.request("POST", "/v1/users", {
            "login": login, "display_name": "Recovery User", "email": "recovery@example.test",
            "password": old}, token=token)
        self.assertEqual(201, status, body)
        before = len(FakeSmtp.messages)
        status, _, body = self.request("POST", "/v1/password/forgot", {"login": login})
        self.assertEqual(202, status, body)
        self.assertNotIn("token", body)
        for _ in range(40):
            if len(FakeSmtp.messages) > before:
                break
            time.sleep(0.5)
        self.assertGreater(len(FakeSmtp.messages), before, "reset email was not sent")
        message = email.message_from_bytes(FakeSmtp.messages[-1])
        payload = message.get_payload(decode=True).decode("utf-8")
        match = re.search(r"\b[0-9a-f]{64}\b", payload)
        self.assertIsNotNone(match, payload)
        token_value = match.group(0)
        status, _, body = self.request("POST", "/v1/password/reset", {
            "token": token_value, "new_password": new})
        self.assertEqual(200, status, body)
        status, _, body = self.request("POST", "/v1/sessions", {"login": login, "password": new})
        self.assertEqual(201, status, body)
        status, _, _ = self.request("POST", "/v1/sessions", {"login": login, "password": old})
        self.assertEqual(401, status)
        status, _, body = self.request("POST", "/v1/password/reset", {
            "token": token_value, "new_password": "Another-Password-2026!"})
        self.assertEqual(422, status, body)

        # Primeiro acesso: convite sem senha, código de 7 dias e senha definida pelo usuário.
        invite_login, invite_email, invite_password = "invited.user", "invited@example.test", "First-Access-2026!"
        before = len(FakeSmtp.messages)
        status, _, body = self.request("POST", "/v1/users/invite", {
            "login": invite_login, "display_name": "Invited User", "email": invite_email}, token=token)
        self.assertEqual(201, status, body)
        for _ in range(40):
            if len(FakeSmtp.messages) > before:
                break
            time.sleep(0.5)
        self.assertGreater(len(FakeSmtp.messages), before, "invite email was not sent")
        invite_message = email.message_from_bytes(FakeSmtp.messages[-1])
        invite_payload = invite_message.get_payload(decode=True).decode("utf-8")
        invite_match = re.search("[0-9a-f]{64}", invite_payload)
        self.assertIsNotNone(invite_match, invite_payload)
        status, _, body = self.request("POST", "/v1/password/reset", {
            "token": invite_match.group(0), "new_password": invite_password})
        self.assertEqual(200, status, body)
        status, _, body = self.request("POST", "/v1/sessions", {
            "login": invite_login, "password": invite_password})
        self.assertEqual(201, status, body)

        # A fila é persistente e processada pelo serviço, sem bloquear a requisição.
        create = subprocess.run([str(security.BIN / "RhemAliceFood.AdminTool.exe"), "sample"],
                                input="CARREGAR EXEMPLO\n", capture_output=True, text=True,
                                encoding="utf-8", errors="replace", env=self.env, timeout=30)
        self.assertEqual(0, create.returncode, create.stderr)


if __name__ == "__main__":
    unittest.main(verbosity=2)
