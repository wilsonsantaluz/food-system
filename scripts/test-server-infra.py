"""Infraestrutura HTTP do servidor (Horse + HTTP.sys) com SQLite e diretórios descartáveis.

Cobre: rede local (bind 0.0.0.0 + Host permitido), CORS configurável, React publicado pelo
servidor (SPA, cache, path traversal), limites de corpo, envelopes JSON de 404/405, rollback,
carga concorrente com medição de memória/threads/handles, liberação após exceções,
encerramento gracioso, log persistente e o modo serviço do Windows (somente elevado).
Os números de recursos medidos são impressos; o teste falha só em crescimento sustentado.
"""
import concurrent.futures
from contextlib import closing
import ctypes
import http.client
import importlib.util
import json
import os
from pathlib import Path
import socket
import fbdb
import subprocess
import tempfile
import time
import unittest
import uuid

from test_timing import Timer

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)
BIN = security.BIN
ALLOWED_ORIGIN = "http://tablet.rhemalice.test"


def free_port():
    with socket.socket() as listener:
        listener.bind(("127.0.0.1", 0))
        return listener.getsockname()[1]


def lan_address():
    probe = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        probe.connect(("10.255.255.255", 1))
        address = probe.getsockname()[0]
        return None if address.startswith("127.") else address
    except OSError:
        return None
    finally:
        probe.close()


def is_admin():
    try:
        return bool(ctypes.windll.shell32.IsUserAnAdmin())
    except OSError:
        return False


def process_metrics(pid):
    """(handles, threads, private bytes) do processo, pelo Windows."""
    output = subprocess.run(
        ["powershell", "-NoProfile", "-Command",
         f"$p=Get-Process -Id {pid}; '{{0}} {{1}} {{2}}' -f $p.HandleCount,$p.Threads.Count,$p.PrivateMemorySize64"],
        capture_output=True, text=True, timeout=30).stdout.split()
    return tuple(int(value) for value in output)


def raw(port, method, path, body=None, headers=None, host="127.0.0.1"):
    connection = http.client.HTTPConnection(host, port, timeout=15)
    try:
        connection.request(method, path, body=body, headers=headers or {})
        response = connection.getresponse()
        return response.status, {k.lower(): v for k, v in response.getheaders()}, response.read()
    finally:
        connection.close()


class ServerInfrastructureTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.directory = tempfile.TemporaryDirectory(prefix="RhemAliceFood.Infra.")
        root = Path(cls.directory.name)
        cls.web = root / "web"
        (cls.web / "assets").mkdir(parents=True)
        (cls.web / "index.html").write_text("<!doctype html><title>RhemAlice</title>", encoding="utf-8")
        (cls.web / "assets" / "app-3f2a.js").write_text("console.log('ok')", encoding="utf-8")
        (cls.web / "manifest.webmanifest").write_text('{"start_url":"/tablet"}', encoding="utf-8")
        (cls.web / "sw.js").write_text("self.skipWaiting", encoding="utf-8")
        (cls.web / "assets" / "app-3f2a.css").write_text("body{}", encoding="utf-8")
        (cls.web / "assets" / "font-3f2a.woff2").write_bytes(b"wOF2")
        (cls.web / "icons").mkdir()
        (cls.web / "icons" / "icon.svg").write_text("<svg/>", encoding="utf-8")
        (cls.web / "icons" / "icon-192.png").write_bytes(b"\x89PNG")
        (cls.web / "favicon.ico").write_bytes(b"\x00\x00\x01\x00")
        (root / "secret.txt").write_text("outside web root", encoding="utf-8")
        cls.lan = lan_address()
        cls.port = free_port()
        cls.env = os.environ.copy()
        cls.env.update({
            "RHEMALICE_FOOD_DATA_DIR": str(root / "data"),
            "RHEMALICE_FOOD_API_PORT": str(cls.port),
            "RHEMALICE_FOOD_WEB_ROOT": str(cls.web),
            "RHEMALICE_FOOD_ALLOWED_ORIGINS": ALLOWED_ORIGIN,
            "RHEMALICE_FOOD_CONFIG": str(root / "absent.ini"),
        })
        # Rede local exige reserva de URL do HTTP.sys ou processo elevado.
        cls.lan_mode = cls.lan is not None and is_admin()
        if cls.lan_mode:
            cls.env["RHEMALICE_FOOD_API_BIND"] = "0.0.0.0"
            cls.env["RHEMALICE_FOOD_ALLOWED_HOSTS"] = cls.lan
        with Timer("database_prepare", detail="AdminTool bootstrap + migrations"):
            initialized = security.tool(cls.env)
        if initialized.returncode:
            cls.directory.cleanup()
            raise RuntimeError("Fixture bootstrap failed: " + initialized.stderr)
        with Timer("server_startup"):
            cls.process = subprocess.Popen([str(BIN / "RhemAliceFood.Server.exe")], stdin=subprocess.PIPE,
                                           stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
                                           encoding="utf-8", errors="replace", env=cls.env)
            for _ in range(100):
                try:
                    if raw(cls.port, "GET", "/health")[0] == 200:
                        break
                except OSError:
                    time.sleep(0.1)
            else:
                cls.process.kill()
                raise RuntimeError("Server did not start: " + cls.process.communicate()[1])

    @classmethod
    def tearDownClass(cls):
        try:
            if cls.process.poll() is None:
                cls.process.communicate(input="\n", timeout=15)
        finally:
            if cls.process.poll() is None:
                cls.process.kill()
                cls.process.communicate()
            cls.directory.cleanup()

    def call(self, method, path, body=None, token=None, headers=None, host="127.0.0.1"):
        request_headers = {"Accept": "application/json"}
        data = None
        if body is not None:
            data = json.dumps(body).encode("utf-8")
            request_headers["Content-Type"] = "application/json"
        if token:
            request_headers["Authorization"] = "Bearer " + token
        request_headers.update(headers or {})
        status, response_headers, content = raw(self.port, method, path, data, request_headers, host)
        return status, response_headers, content

    def json_call(self, *args, **kwargs):
        status, headers, content = self.call(*args, **kwargs)
        return status, headers, json.loads(content) if content else None

    def sign_in(self):
        status, _, body = self.json_call("POST", "/v1/sessions",
                                         {"login": security.LOGIN, "password": security.PUBLIC_PASSWORD})
        self.assertEqual(201, status, body)
        return body["token"]

    # ---- Contratos do transporte ---------------------------------------------------------

    def test_router_errors_use_the_json_envelope(self):
        status, headers, body = self.json_call("GET", "/v1/does-not-exist")
        self.assertEqual((404, "not_found"), (status, body["error"]))
        self.assertEqual(headers["x-request-id"], body["request_id"])
        self.assertEqual("no-store", headers["cache-control"])
        status, headers, body = self.json_call("PATCH", "/health")
        self.assertEqual((405, "method_not_allowed"), (status, body["error"]))
        self.assertIn("GET", headers["allow"])

    def test_body_limits_and_transfer_rules(self):
        status, _, body = self.json_call("POST", "/v1/sessions", {"login": "x" * 20000, "password": "y"})
        self.assertEqual((413, "payload_too_large"), (status, body["error"]))
        status, _, content = self.call("POST", "/v1/sessions", None,
                                       headers={"X-HTTP-Method-Override": "DELETE"})
        self.assertEqual((400, "method_override_not_allowed"), (status, json.loads(content)["error"]))
        token = self.sign_in()
        company = str(uuid.uuid4())
        oversized = {"media_type": "image/png", "data_base64": "A" * 730000}
        status, _, body = self.json_call("POST", f"/v1/companies/{company}/products/{uuid.uuid4()}/images",
                                         oversized, token=token)
        self.assertEqual((413, "payload_too_large"), (status, body["error"]))

    def test_utf8_round_trip(self):
        token = self.sign_in()
        status, _, group = self.json_call("POST", "/v1/economic-groups", {"name": "Grupo Ação Café ✓"}, token=token)
        self.assertEqual(201, status, group)
        self.assertEqual("Grupo Ação Café ✓", group["name"])
        status, headers, read = self.json_call("GET", "/v1/economic-groups/" + group["id"], token=token)
        self.assertEqual((200, '"1"'), (status, headers["etag"]))
        self.assertEqual("Grupo Ação Café ✓", read["name"])

    def test_failed_write_rolls_back(self):
        token = self.sign_in()
        database = Path(self.env["RHEMALICE_FOOD_DATA_DIR"])
        with closing(fbdb.connect(database)) as connection:
            before = connection.execute("SELECT count(*) FROM companies").fetchone()[0]
        status, _, _ = self.json_call("POST", "/v1/companies",
                                      {"name": "Sem grupo", "economic_group_id": str(uuid.uuid4())}, token=token)
        self.assertIn(status, (403, 404, 409, 422))
        with closing(fbdb.connect(database)) as connection:
            self.assertEqual(before, connection.execute("SELECT count(*) FROM companies").fetchone()[0])

    # ---- Navegadores: CORS e mesma origem ------------------------------------------------

    def test_configured_origin_gets_cors_and_preflight(self):
        status, headers, _ = self.call("OPTIONS", "/v1/sessions", headers={
            "Origin": ALLOWED_ORIGIN, "Access-Control-Request-Method": "POST",
            "Access-Control-Request-Headers": "content-type"})
        self.assertEqual(204, status)
        self.assertEqual(ALLOWED_ORIGIN, headers["access-control-allow-origin"])
        self.assertIn("If-Match", headers["access-control-allow-headers"])
        status, headers, body = self.json_call("GET", "/v1/sessions/current", headers={"Origin": ALLOWED_ORIGIN})
        self.assertEqual((401, "invalid_session"), (status, body["error"]))
        self.assertEqual(ALLOWED_ORIGIN, headers["access-control-allow-origin"])
        self.assertIn("ETag", headers["access-control-expose-headers"])

    def test_unlisted_origin_is_rejected_and_same_origin_is_allowed(self):
        status, headers, body = self.json_call("GET", "/v1/sessions/current",
                                               headers={"Origin": "https://untrusted.invalid"})
        self.assertEqual((403, "browser_integration_not_enabled"), (status, body["error"]))
        self.assertNotIn("access-control-allow-origin", headers)
        # React publicado por este servidor: o POST do navegador envia Origin = própria origem.
        status, headers, body = self.json_call("POST", "/v1/sessions",
            {"login": security.LOGIN, "password": security.PUBLIC_PASSWORD},
            headers={"Origin": f"http://127.0.0.1:{self.port}"})
        self.assertEqual(201, status, body)
        self.assertNotIn("access-control-allow-origin", headers)

    # ---- React publicado pelo servidor ---------------------------------------------------

    def test_spa_static_files_cache_and_fallback(self):
        status, headers, content = self.call("GET", "/")
        self.assertEqual(200, status)
        self.assertIn(b"RhemAlice", content)
        self.assertEqual("no-cache", headers["cache-control"])
        self.assertIn("text/html", headers["content-type"])
        status, headers, content = self.call("GET", "/mesas/salao")
        self.assertEqual((200, "no-cache"), (status, headers["cache-control"]))
        self.assertIn(b"RhemAlice", content)
        status, headers, content = self.call("GET", "/assets/app-3f2a.js")
        self.assertEqual(200, status)
        self.assertIn("immutable", headers["cache-control"])
        self.assertEqual(b"console.log('ok')", content)
        self.assertEqual(404, self.call("GET", "/assets/missing-1a2b.js")[0])

    def test_pwa_manifest_and_service_worker(self):
        status, headers, content = self.call("GET", "/manifest.webmanifest")
        self.assertEqual(200, status)
        self.assertIn("application/manifest+json", headers["content-type"])
        self.assertIn(b"/tablet", content)
        status, headers, _ = self.call("GET", "/sw.js")
        self.assertEqual(200, status)
        self.assertIn("javascript", headers["content-type"])
        # O navegador precisa revalidar o Service Worker a cada visita (atualização controlada).
        self.assertEqual("no-cache", headers["cache-control"])

    def test_static_media_types(self):
        # Tabela própria (Fase 9.6): independente da tabela MIME do Horse.
        expected = {
            "/assets/app-3f2a.js": "text/javascript; charset=utf-8",
            "/assets/app-3f2a.css": "text/css; charset=utf-8",
            "/assets/font-3f2a.woff2": "font/woff2",
            "/icons/icon.svg": "image/svg+xml",
            "/icons/icon-192.png": "image/png",
            "/favicon.ico": "image/x-icon",
            "/manifest.webmanifest": "application/manifest+json",
            "/": "text/html; charset=utf-8",
        }
        for path, media_type in expected.items():
            with self.subTest(path=path):
                status, headers, _ = self.call("GET", path)
                self.assertEqual((200, media_type), (status, headers["content-type"]))
                self.assertEqual("nosniff", headers["x-content-type-options"])
        self.assertEqual("no-cache", self.call("GET", "/icons/icon.svg")[1]["cache-control"])
        # Sem CA interna gerada, o caminho do certificado é um arquivo inexistente (404 JSON).
        status, _, body = self.json_call("GET", "/rhemalice-food-ca.crt")
        self.assertEqual((404, "not_found"), (status, body["error"]))
        # Sem HTTPS configurado, nada é redirecionado.
        self.assertEqual(200, self.call("GET", "/tablet")[0])

    def test_static_files_reject_path_traversal(self):
        for path in ["/../secret.txt", "/%2e%2e/secret.txt", "/assets/..%2f..%2fsecret.txt",
                     "/..%5csecret.txt", "/C:/Windows/win.ini", "/assets%2f..%2f..%2fsecret.txt"]:
            with self.subTest(path=path):
                status, _, content = self.call("GET", path)
                self.assertNotIn(b"outside web root", content)
                # 403: o HTTP.sys recusa URLs não canônicas no kernel, antes da aplicação.
                self.assertIn(status, (200, 400, 403, 404))
                if status == 200:
                    self.assertIn(b"RhemAlice", content)  # fallback da SPA, nunca o arquivo

    def test_api_routes_are_not_shadowed_by_static_files(self):
        status, _, body = self.json_call("GET", "/v1/economic-groups")
        self.assertEqual((401, "invalid_session"), (status, body["error"]))
        self.assertEqual(200, self.json_call("GET", "/health")[0])

    # ---- Rede local ------------------------------------------------------------------------

    def test_local_network_access(self):
        if not self.lan_mode:
            self.skipTest("sem IPv4 de rede local ou sem elevação para reservar http://+:porta/")
        status, _, body = self.json_call("GET", "/health", host=self.lan)
        self.assertEqual((200, "ok"), (status, body["status"]))
        status, _, body = self.json_call("GET", "/v1/sessions/current", host=self.lan)
        self.assertEqual((401, "invalid_session"), (status, body["error"]))
        status, _, body = self.json_call("POST", "/v1/sessions",
            {"login": security.LOGIN, "password": security.PUBLIC_PASSWORD}, host=self.lan)
        self.assertEqual(201, status, body)
        status, _, body = self.json_call("GET", "/v1/sessions/current",
                                         headers={"Host": "rebinding.invalid"}, host=self.lan)
        self.assertEqual((400, "invalid_host"), (status, body["error"]))

    # ---- Concorrência, recursos e liberação após exceções -------------------------------

    def test_concurrent_load_keeps_resources_bounded(self):
        token = self.sign_in()
        group = self.json_call("POST", "/v1/economic-groups", {"name": "Carga"}, token=token)[2]

        def one(index):
            kind = index % 6
            if kind == 0:
                return self.call("GET", "/v1/economic-groups?page_size=5", token=token)[0], (200,)
            if kind == 1:
                return self.call("GET", "/v1/economic-groups/" + group["id"], token=token)[0], (200,)
            if kind == 2:  # exceção de validação depois da autenticação (contexto liberado)
                return raw(self.port, "POST", "/v1/economic-groups", b"{bad json",
                           {"Content-Type": "application/json", "Authorization": "Bearer " + token})[0], (400,)
            if kind == 3:  # exceção de autenticação
                return self.call("GET", "/v1/economic-groups", token="0" * 64)[0], (401,)
            if kind == 4:  # escopo inexistente/negado no motor declarativo
                return self.call("GET", "/v1/companies/%s/categories" % uuid.uuid4(), token=token)[0], (403, 404)
            return self.call("GET", "/health")[0], (200,)

        def burst(count):
            with concurrent.futures.ThreadPoolExecutor(max_workers=32) as executor:
                results = list(executor.map(one, range(count)))
            wrong = [r for r in results if r[0] not in r[1]]
            self.assertEqual([], wrong[:5], f"{len(wrong)} respostas inesperadas")

        burst(600)  # aquecimento: pools do HTTP.sys, FireDAC e Trysil
        baseline = process_metrics(self.process.pid)
        started = time.time()
        samples = []
        for _ in range(3):
            burst(1200)
            samples.append(process_metrics(self.process.pid))
        print(f"\n[carga] {3 * 1200 / (time.time() - started):.0f} req/s (com medições); "
              f"base handles/threads/private={baseline}; após 3x1200 req: {samples}")
        handles, threads, private = samples[-1]
        self.assertLess(handles - baseline[0], 400, "crescimento de handles")  # aquecimento dos caches
        self.assertLess(threads - baseline[1], 40, "crescimento de threads")
        self.assertLess(private - baseline[2], 64 * 1024 * 1024, "crescimento de memória privada")
        # Crescimento sustentado entre as amostras indicaria vazamento por requisição.
        self.assertLess(samples[2][0] - samples[1][0], 60)

    def test_request_log_is_persistent_and_free_of_secrets(self):
        token = self.sign_in()
        self.call("GET", "/v1/sessions/current", token=token)
        logs = Path(self.env["RHEMALICE_FOOD_DATA_DIR"]) / "logs"
        text = "".join(path.read_text(encoding="utf-8") for path in logs.glob("server-*.log"))
        self.assertIn("API ativa em", text)
        self.assertRegex(text, r"HTTP GET /v1/sessions/current 200 \d+ms rid=\{[0-9A-F-]+\}")
        self.assertNotIn(token, text)
        self.assertNotIn(security.PUBLIC_PASSWORD, text)

    def test_zz_graceful_shutdown_drains_requests(self):
        def login(_):
            try:
                return self.call("POST", "/v1/sessions", {"login": security.LOGIN, "password": "Wrong fixture"})[0]
            except OSError as error:
                return repr(error)

        with concurrent.futures.ThreadPoolExecutor(max_workers=8) as executor:
            futures = [executor.submit(login, i) for i in range(8)]
            time.sleep(0.05)
            output, error = self.process.communicate(input="\n", timeout=20)
            statuses = [future.result() for future in futures]
        self.assertEqual(0, self.process.returncode, error)
        self.assertTrue(all(status in (401, 429) or isinstance(status, str) for status in statuses), statuses)
        self.assertGreaterEqual(sum(1 for status in statuses if status in (401, 429)), 1, statuses)
        logs = Path(self.env["RHEMALICE_FOOD_DATA_DIR"]) / "logs"
        self.assertIn("API encerrada.", "".join(p.read_text(encoding="utf-8") for p in logs.glob("server-*.log")))
        with self.assertRaises(OSError):
            raw(self.port, "GET", "/health")


@unittest.skipUnless(is_admin(), "o modo serviço exige PowerShell elevado")
class DefaultWebRootTests(unittest.TestCase):
    """Pacote padrão (ADR-0018): a pasta web ao lado do executável é publicada sem configurar WebRoot."""

    def start(self, extra):
        directory = tempfile.TemporaryDirectory(prefix="RhemAliceFood.WebRoot.")
        self.addCleanup(directory.cleanup)
        port = free_port()
        env = os.environ.copy()
        for key in ("RHEMALICE_FOOD_WEB_ROOT", "RHEMALICE_FOOD_API_BIND", "RHEMALICE_FOOD_HTTPS_PORT"):
            env.pop(key, None)
        env.update({"RHEMALICE_FOOD_DATA_DIR": directory.name, "RHEMALICE_FOOD_API_PORT": str(port),
                    "RHEMALICE_FOOD_CONFIG": str(Path(directory.name) / "absent.ini")})
        env.update(extra)
        process = subprocess.Popen([str(BIN / "RhemAliceFood.Server.exe")], stdin=subprocess.PIPE,
                                   stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
                                   encoding="utf-8", errors="replace", env=env)

        def stop():
            if process.poll() is None:
                process.communicate(input="\n", timeout=15)
        self.addCleanup(stop)
        for _ in range(100):
            try:
                if raw(port, "GET", "/health")[0] == 200:
                    return port
            except OSError:
                time.sleep(0.1)
        process.kill()
        self.fail("Server did not start: " + process.communicate()[1])

    def test_web_folder_next_to_the_executable_is_published(self):
        if not (BIN / "web" / "index.html").exists():
            self.skipTest("pacote sem a pasta web (npm run build antes do build-delphi.cmd)")
        port = self.start({})
        status, headers, content = raw(port, "GET", "/tablet/pair")
        self.assertEqual(200, status)
        self.assertEqual((BIN / "web" / "index.html").read_bytes(), content)
        status, headers, _ = raw(port, "GET", "/manifest.webmanifest")
        self.assertEqual((200, "application/manifest+json"), (status, headers["content-type"]))
        status, _, content = raw(port, "GET", "/v1/nao-existe")
        self.assertEqual((404, "not_found"), (status, json.loads(content)["error"]))

    def test_web_root_none_disables_publication(self):
        port = self.start({"RHEMALICE_FOOD_WEB_ROOT": "none"})
        status, _, content = raw(port, "GET", "/tablet")
        self.assertEqual((404, "not_found"), (status, json.loads(content)["error"]))


class WindowsServiceTests(unittest.TestCase):
    """Instala um serviço temporário, valida start/restart/stop e remove-o."""

    def setUp(self):
        self.name = "RhemAliceFoodTest" + uuid.uuid4().hex[:8]
        self.directory = tempfile.TemporaryDirectory(prefix="RhemAliceFood.Service.")
        self.port = free_port()
        self.env = os.environ.copy()
        self.env["RHEMALICE_FOOD_DATA_DIR"] = str(Path(self.directory.name) / "data")
        self.assertEqual(0, security.tool(self.env).returncode)
        binary = BIN / "RhemAliceFood.Server.exe"
        self.sc("create", self.name, "binPath=", f'"{binary}" --service {self.name}', "start=", "demand")
        # Variáveis do serviço (o .ini ao lado do executável é a alternativa de implantação).
        import winreg
        with winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, rf"SYSTEM\CurrentControlSet\Services\{self.name}",
                            0, winreg.KEY_SET_VALUE) as key:
            winreg.SetValueEx(key, "Environment", 0, winreg.REG_MULTI_SZ, [
                "RHEMALICE_FOOD_DATA_DIR=" + self.env["RHEMALICE_FOOD_DATA_DIR"],
                f"RHEMALICE_FOOD_API_PORT={self.port}",
                "RHEMALICE_FOOD_CONFIG=" + str(Path(self.directory.name) / "absent.ini")])

    def tearDown(self):
        subprocess.run(["sc.exe", "stop", self.name], capture_output=True)
        for _ in range(50):
            if b"STOPPED" in subprocess.run(["sc.exe", "query", self.name], capture_output=True).stdout:
                break
            time.sleep(0.2)
        subprocess.run(["sc.exe", "delete", self.name], capture_output=True)
        self.directory.cleanup()

    def sc(self, *args):
        result = subprocess.run(["sc.exe", *args], capture_output=True, text=True, errors="replace")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)

    def wait(self, state):
        for _ in range(150):
            if state.encode() in subprocess.run(["sc.exe", "query", self.name], capture_output=True).stdout:
                return
            time.sleep(0.2)
        self.fail(f"serviço não chegou a {state}")

    def login(self):
        status, _, content = raw(self.port, "POST", "/v1/sessions",
            json.dumps({"login": security.LOGIN, "password": security.PUBLIC_PASSWORD}).encode(),
            {"Content-Type": "application/json"})
        return status, json.loads(content)

    def test_start_restart_stop_preserves_data(self):
        self.sc("start", self.name)
        self.wait("RUNNING")
        for _ in range(50):
            try:
                if raw(self.port, "GET", "/health")[0] == 200:
                    break
            except OSError:
                time.sleep(0.2)
        status, session = self.login()
        self.assertEqual(201, status, session)
        token = session["token"]
        self.sc("stop", self.name)
        self.wait("STOPPED")
        with self.assertRaises(OSError):
            raw(self.port, "GET", "/health")
        self.sc("start", self.name)
        self.wait("RUNNING")
        for _ in range(50):
            try:
                if raw(self.port, "GET", "/health")[0] == 200:
                    break
            except OSError:
                time.sleep(0.2)
        # A sessão emitida antes do restart continua válida: dados persistidos no SQLite.
        status, _, content = raw(self.port, "GET", "/v1/sessions/current", None, {"Authorization": "Bearer " + token})
        self.assertEqual(200, status, content)
        logs = Path(self.env["RHEMALICE_FOOD_DATA_DIR"]) / "logs"
        text = "".join(p.read_text(encoding="utf-8") for p in logs.glob("server-*.log"))
        self.assertEqual(2, text.count("API ativa em"))
        self.assertGreaterEqual(text.count("API encerrada."), 1)


if __name__ == "__main__":
    unittest.main(verbosity=2)
