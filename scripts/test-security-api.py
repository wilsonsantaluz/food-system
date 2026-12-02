"""Real HTTP server (Horse) + AdminTool + SQLite integration using disposable public fixtures."""
import concurrent.futures
from contextlib import closing
import hashlib
import json
import os
from pathlib import Path
import socket
import fbdb
import subprocess
import tempfile
import time
import unittest
import urllib.error
import urllib.request

from test_timing import Timer

ROOT = Path(__file__).resolve().parent.parent
# RHEMALICE_FOOD_BUILD_DIR: binários de um build isolado (o mesmo do build-delphi.cmd).
BIN = Path(os.environ.get("RHEMALICE_FOOD_BUILD_DIR") or ROOT / "build/delphi")
PUBLIC_PASSWORD = "RhemAliceFood public integration fixture 2026!"
LOGIN = "fixture.admin"


def tool(environment, mode="bootstrap", confirmation=None, password=PUBLIC_PASSWORD):
    if confirmation is None:
        confirmation = "CRIAR ADMINISTRADOR" if mode == "bootstrap" else "RECUPERAR ADMINISTRADOR"
    lines = [confirmation, LOGIN]
    if mode == "bootstrap":
        lines.append("Public Fixture Administrator")
    lines += [password, password]
    return subprocess.run([str(BIN / "RhemAliceFood.AdminTool.exe"), mode],
                          input="\n".join(lines) + "\n", capture_output=True,
                          text=True, encoding="utf-8", errors="replace",
                          env=environment, timeout=15)


class SecurityApiTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.directory = tempfile.TemporaryDirectory(prefix="RhemAliceFood.Security.Api.")
        cls.env = os.environ.copy()
        cls.env["RHEMALICE_FOOD_DATA_DIR"] = cls.directory.name
        with socket.socket() as listener:
            listener.bind(("127.0.0.1", 0))
            cls.port = listener.getsockname()[1]
        cls.env["RHEMALICE_FOOD_API_PORT"] = str(cls.port)
        cls.url = f"http://127.0.0.1:{cls.port}"
        cls.opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        with Timer("database_prepare", detail="AdminTool bootstrap + migrations") as database_timer:
            initialized = tool(cls.env)
        if initialized.returncode:
            cls.directory.cleanup()
            raise RuntimeError("Fixture bootstrap failed: " + initialized.stderr)
        with Timer("server_startup") as startup_timer:
            cls.process = subprocess.Popen([str(BIN / "RhemAliceFood.Server.exe")],
                                           stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                           stderr=subprocess.PIPE, text=True, encoding="utf-8",
                                           errors="replace", env=cls.env)
            ready = False
            for _ in range(70):
                try:
                    with cls.opener.open(cls.url + "/health", timeout=1) as response:
                        ready = response.status == 200
                        if ready:
                            break
                except (OSError, urllib.error.URLError):
                    time.sleep(0.1)
        if not ready:
            cls.process.kill()
            output, error = cls.process.communicate()
            cls.directory.cleanup()
            raise RuntimeError("Server fixture did not start: " + error)
        cls.timings = {"database_prepare": database_timer.seconds, "server_startup": startup_timer.seconds}

    @classmethod
    def tearDownClass(cls):
        try:
            if cls.process.poll() is None:
                output, error = cls.process.communicate(input="\n", timeout=8)
            else:
                output, error = cls.process.communicate()
            if PUBLIC_PASSWORD in output + error:
                raise AssertionError("Fixture password appeared in process logs")
        finally:
            if cls.process.poll() is None:
                cls.process.kill()
                cls.process.communicate()
            cls.directory.cleanup()

    def request(self, method, path, body=None, token=None, headers=None):
        request_headers = {"Accept": "application/json"}
        data = None
        if body is not None:
            data = json.dumps(body).encode("utf-8")
            request_headers["Content-Type"] = "application/json"
        if token:
            request_headers["Authorization"] = "Bearer " + token
        if headers:
            request_headers.update(headers)
        request = urllib.request.Request(self.url + path, data=data,
                                         headers=request_headers, method=method)
        try:
            response = self.opener.open(request, timeout=8)
        except urllib.error.HTTPError as error:
            response = error
        with response:
            content = response.read()
            return response.status, dict(response.headers), json.loads(content) if content else None

    def sign_in(self, password=PUBLIC_PASSWORD):
        status, _, body = self.request("POST", "/v1/sessions", {"login": LOGIN, "password": password})
        self.assertEqual(201, status)
        self.assertRegex(body["token"], "^[0-9a-f]{64}$")
        return body["token"]

    def test_unauthenticated_self_and_protected_commercial_routes(self):
        status, headers, body = self.request("GET", "/v1/sessions/current")
        self.assertEqual(401, status)
        self.assertEqual("invalid_session", body["error"])
        self.assertEqual(headers["X-Request-ID"], body["request_id"])
        self.assertEqual("no-store", headers["Cache-Control"])
        for path in ["/v1/economic-groups", "/v1/companies", "/v1/establishments", "/v1/bootstrap"]:
            with self.subTest(path=path):
                self.assertEqual(404 if path == "/v1/bootstrap" else 401, self.request("GET", path)[0])

    def test_login_self_logout_and_hashed_storage(self):
        token = self.sign_in()
        status, _, body = self.request("GET", "/v1/sessions/current", token=token)
        self.assertEqual(200, status)
        self.assertEqual(LOGIN, body["login"])
        self.assertEqual({"id", "login", "display_name"}, set(body))
        with closing(fbdb.connect(Path(self.directory.name))) as database:
            row = database.execute("SELECT token_hash FROM sessions WHERE token_hash=?",
                                   [hashlib.sha256(token.encode("ascii")).hexdigest()]).fetchone()
            self.assertIsNotNone(row)
            self.assertNotEqual(token, row[0])
            columns = {r[0].strip().lower() for r in database.execute(
                "SELECT RDB$FIELD_NAME FROM RDB$RELATION_FIELDS WHERE RDB$RELATION_NAME='SESSIONS'")}
            self.assertNotIn("token", columns)
        self.assertEqual(204, self.request("DELETE", "/v1/sessions/current", token=token)[0])
        self.assertEqual(401, self.request("GET", "/v1/sessions/current", token=token)[0])

    def test_same_generic_error_for_wrong_password_and_unknown_user(self):
        for login in [LOGIN, "fixture.unknown"]:
            status, _, body = self.request("POST", "/v1/sessions", {"login": login, "password": "Wrong public fixture"})
            self.assertEqual(401, status)
            self.assertEqual("invalid_credentials", body["error"])
        self.sign_in()  # clear the known user's failure window

    def test_five_failures_then_limit_is_persisted(self):
        for _ in range(5):
            status, _, _ = self.request("POST", "/v1/sessions", {"login": "fixture.limited", "password": "Wrong public fixture"})
            self.assertEqual(401, status)
        status, headers, body = self.request("POST", "/v1/sessions", {"login": "fixture.limited", "password": "Wrong public fixture"})
        self.assertEqual(429, status)
        self.assertEqual("login_temporarily_limited", body["error"])
        self.assertGreater(int(headers["Retry-After"]), 0)
        self.assertLessEqual(int(headers["Retry-After"]), 900)
        self.sign_in()  # another identity was not locked

    def test_browser_origin_and_content_type_are_rejected(self):
        credentials = {"login": LOGIN, "password": PUBLIC_PASSWORD}
        status, headers, _ = self.request("POST", "/v1/sessions", credentials,
                                          headers={"Origin": "https://untrusted.invalid"})
        self.assertEqual(403, status)
        self.assertNotIn("Access-Control-Allow-Origin", headers)
        self.assertEqual(415, self.request("POST", "/v1/sessions", credentials,
                         headers={"Content-Type": "text/plain"})[0])
        self.assertEqual(400, self.request("POST", "/v1/sessions", credentials,
                         headers={"Host": "untrusted.invalid"})[0])

    def test_bootstrap_is_one_time_and_does_not_echo_password(self):
        repeated = tool(self.env)
        self.assertEqual(1, repeated.returncode)
        self.assertNotIn(PUBLIC_PASSWORD, repeated.stdout + repeated.stderr)
        self.assertIn("bootstrap_already_consumed", repeated.stderr)
        with closing(fbdb.connect(Path(self.directory.name))) as database:
            self.assertEqual(1, database.execute("SELECT count(*) FROM users").fetchone()[0])

    def test_recovery_requires_confirmation_and_revokes_sessions(self):
        token = self.sign_in()
        rejected = tool(self.env, "recover", confirmation="NOT CONFIRMED")
        self.assertEqual(1, rejected.returncode)
        self.assertEqual(200, self.request("GET", "/v1/sessions/current", token=token)[0])
        recovered = tool(self.env, "recover")
        self.assertEqual(0, recovered.returncode)
        self.assertEqual(401, self.request("GET", "/v1/sessions/current", token=token)[0])
        self.sign_in()
        with closing(fbdb.connect(Path(self.directory.name))) as database:
            recovery = database.execute("SELECT actor_id,resource_id FROM audit_events WHERE action='security.local_recovery' AND outcome='success'").fetchone()
            self.assertIsNone(recovery[0])  # no fabricated authenticated actor at the console
            self.assertIsNotNone(recovery[1])
            audit_text = " ".join(str(row) for row in database.execute("SELECT * FROM audit_events"))
            self.assertNotIn(PUBLIC_PASSWORD, audit_text)
            self.assertNotIn(token, audit_text)
            self.assertNotIn("$argon2id", audit_text)

    def test_two_bootstrap_processes_have_only_one_winner(self):
        race = Path(self.directory.name) / "race"
        environment = self.env.copy()
        environment["RHEMALICE_FOOD_DATA_DIR"] = str(race)
        # A rejected confirmation must not initialize an administrator.
        confirmation_failure = tool(environment, confirmation="NOT CONFIRMED")
        self.assertEqual(1, confirmation_failure.returncode)
        with concurrent.futures.ThreadPoolExecutor(max_workers=2) as executor:
            results = list(executor.map(lambda _: tool(environment), range(2)))
        self.assertEqual([0, 1], sorted(result.returncode for result in results))
        self.assertIn("bootstrap_already_consumed", next(r.stderr for r in results if r.returncode != 0))
        with closing(fbdb.connect(race)) as database:
            self.assertEqual(1, database.execute("SELECT count(*) FROM users").fetchone()[0])
            self.assertEqual(1, database.execute("SELECT count(*) FROM bootstrap_state").fetchone()[0])


if __name__ == "__main__":
    unittest.main(verbosity=2)
