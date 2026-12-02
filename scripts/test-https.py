"""HTTPS nativo do HTTP.sys (Fase 9.6, ADR-0018) com banco e diretórios descartáveis.

Exige PowerShell elevado (associação do certificado com netsh e prefixo na rede). O teste cria um
certificado autoassinado temporário em LocalMachine\\My (localhost, 127.0.0.1 e o IP da rede),
associa-o a uma porta livre, sobe o servidor com RHEMALICE_FOOD_HTTPS_PORT e confere:
  - /health por HTTPS com o certificado verificado; HTTP continua na porta HTTP;
  - React por HTTPS (MIME, cache) e o certificado da CA servido por HTTP;
  - cookie do terminal com Secure só por TLS real (X-Forwarded-Proto sem TrustProxy é ignorado);
  - tablet na rede: HTTP recusado (https_required), HTTPS aceito; página por HTTP redireciona;
  - mesma origem https:// aceita; Host com a porta HTTPS aceito;
  - diagnóstico de implantação (certificado associado, endereço https dos tablets).
No fim remove a associação e o certificado, mesmo se algo falhar.
"""
import ctypes
import http.client
import importlib.util
import json
import os
from pathlib import Path
import socket
import ssl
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
APP_ID = "{6f1b7d1e-7c55-4b8e-9b55-1f0c3d6a9e60}"
CSRF = {"X-RhemAlice-Terminal": "1"}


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


def powershell(script):
    result = subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", script],
                            capture_output=True, text=True, timeout=120)
    if result.returncode:
        raise RuntimeError(result.stderr or result.stdout)
    return result.stdout.strip()


@unittest.skipUnless(is_admin(), "HTTPS nativo exige processo elevado (netsh http add sslcert)")
class NativeHttpsTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.directory = tempfile.TemporaryDirectory(prefix="RhemAliceFood.Https.")
        root = Path(cls.directory.name)
        cls.lan = lan_address()
        cls.port = free_port()
        cls.https_port = free_port()
        cls.friendly = "RhemAlice-Food teste " + uuid.uuid4().hex[:8]
        san = "DNS=localhost&IPAddress=127.0.0.1" + (f"&IPAddress={cls.lan}" if cls.lan else "")
        cer = root / "server.cer"
        cls.thumbprint = powershell(
            f"$c = New-SelfSignedCertificate -CertStoreLocation Cert:\\LocalMachine\\My -Subject 'CN=localhost' "
            f"-FriendlyName '{cls.friendly}' -TextExtension @('2.5.29.17={{text}}{san}') -NotAfter (Get-Date).AddDays(2); "
            f"Export-Certificate -Cert $c -FilePath '{cer}' | Out-Null; $c.Thumbprint")
        cls.bound = False
        try:
            subprocess.run(["netsh", "http", "add", "sslcert", f"ipport=0.0.0.0:{cls.https_port}",
                            f"certhash={cls.thumbprint}", f"appid={APP_ID}", "certstorename=MY"],
                           check=True, capture_output=True, timeout=30)
            cls.bound = True
            cls.context = ssl.create_default_context(cadata=ssl.DER_cert_to_PEM_cert(cer.read_bytes()))
            web = root / "web"
            (web / "assets").mkdir(parents=True)
            (web / "index.html").write_text("<!doctype html><title>RhemAlice</title>", encoding="utf-8")
            (web / "assets" / "app-1a2b.js").write_text("console.log(1)", encoding="utf-8")
            (web / "assets" / "app-1a2b.css").write_text("body{}", encoding="utf-8")
            (web / "manifest.webmanifest").write_text('{"start_url":"/tablet"}', encoding="utf-8")
            (web / "sw.js").write_text("self", encoding="utf-8")
            data = root / "data"
            (data / "certificates").mkdir(parents=True)
            (data / "certificates" / "rhemalice-food-ca.crt").write_bytes(cer.read_bytes())
            cls.env = os.environ.copy()
            cls.env.update({
                "RHEMALICE_FOOD_DATA_DIR": str(data),
                "RHEMALICE_FOOD_API_PORT": str(cls.port),
                "RHEMALICE_FOOD_HTTPS_PORT": str(cls.https_port),
                "RHEMALICE_FOOD_WEB_ROOT": str(web),
                "RHEMALICE_FOOD_CONFIG": str(root / "absent.ini"),
                "RHEMALICE_FOOD_API_BIND": "0.0.0.0",
                "RHEMALICE_FOOD_ALLOWED_HOSTS": cls.lan or "",
            })
            with Timer("database_prepare", detail="AdminTool bootstrap + migrations"):
                initialized = security.tool(cls.env)
            if initialized.returncode:
                raise RuntimeError("Fixture bootstrap failed: " + initialized.stderr)
            with Timer("server_startup"):
                cls.process = subprocess.Popen([str(BIN / "RhemAliceFood.Server.exe")], stdin=subprocess.PIPE,
                                               stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
                                               encoding="utf-8", errors="replace", env=cls.env)
                for _ in range(100):
                    try:
                        if cls.https("GET", "/health")[0] == 200:
                            break
                    except OSError:
                        time.sleep(0.1)
                else:
                    cls.process.kill()
                    raise RuntimeError("Server did not start: " + cls.process.communicate()[1])
        except Exception:
            cls.cleanup()
            raise

    @classmethod
    def cleanup(cls):
        process = getattr(cls, "process", None)
        if process is not None and process.poll() is None:
            try:
                process.communicate(input="\n", timeout=15)
            except subprocess.TimeoutExpired:
                process.kill()
                process.communicate()
        if cls.bound:
            subprocess.run(["netsh", "http", "delete", "sslcert", f"ipport=0.0.0.0:{cls.https_port}"],
                           capture_output=True, timeout=30)
        powershell(f"Remove-Item -Path Cert:\\LocalMachine\\My\\{cls.thumbprint} -ErrorAction SilentlyContinue")
        cls.directory.cleanup()

    @classmethod
    def tearDownClass(cls):
        cls.cleanup()

    # ---- transporte -----------------------------------------------------------------------

    @classmethod
    def https(cls, method, path, body=None, headers=None, host="127.0.0.1"):
        connection = http.client.HTTPSConnection(host, cls.https_port, timeout=15, context=cls.context)
        try:
            connection.request(method, path, body=body, headers=headers or {})
            response = connection.getresponse()
            return response.status, {k.lower(): v for k, v in response.getheaders()}, response.read()
        finally:
            connection.close()

    @classmethod
    def http(cls, method, path, body=None, headers=None, host="127.0.0.1"):
        connection = http.client.HTTPConnection(host, cls.port, timeout=15)
        try:
            connection.request(method, path, body=body, headers=headers or {})
            response = connection.getresponse()
            return response.status, {k.lower(): v for k, v in response.getheaders()}, response.read()
        finally:
            connection.close()

    def json_call(self, transport, method, path, body=None, token=None, headers=None, host="127.0.0.1"):
        request_headers = {"Accept": "application/json"}
        data = None
        if body is not None:
            data = json.dumps(body).encode("utf-8")
            request_headers["Content-Type"] = "application/json"
        if token:
            request_headers["Authorization"] = "Bearer " + token
        request_headers.update(headers or {})
        status, response_headers, content = transport(method, path, data, request_headers, host)
        return status, response_headers, json.loads(content) if content else None

    def sign_in(self):
        status, _, body = self.json_call(self.https, "POST", "/v1/sessions",
                                         {"login": security.LOGIN, "password": security.PUBLIC_PASSWORD})
        self.assertEqual(201, status, body)
        return body["token"]

    def ok(self, method, path, body=None, token=None, status=200):
        code, _, payload = self.json_call(self.https, method, path, body, token=token)
        self.assertEqual(status, code, (method, path, payload))
        return payload

    def paired_terminal(self, token):
        suffix = uuid.uuid4().hex[:6]
        group = self.ok("POST", "/v1/economic-groups", {"name": "HTTPS " + suffix}, token, 201)
        company = self.ok("POST", "/v1/companies", {"name": "Empresa " + suffix, "economic_group_id": group["id"]},
                          token, 201)
        unit = self.ok("POST", "/v1/establishments", {"name": "Centro", "company_id": company["id"]}, token, 201)
        base = f"/v1/establishments/{unit['id']}"
        room = self.ok("POST", base + "/rooms", {"name": "Salão"}, token, 201)
        table = self.ok("POST", base + "/tables", {"room_id": room["id"], "identification": "1"}, token, 201)
        terminal = self.ok("POST", base + "/table-terminals", {"name": "Tablet " + suffix, "table_id": table["id"]},
                           token, 201)
        code = self.ok("POST", f"{base}/table-terminals/{terminal['id']}/pairing-code", None, token, 201)
        return unit, code

    # ---- cenários -------------------------------------------------------------------------

    def test_health_and_static_files_over_tls(self):
        self.assertEqual(200, self.https("GET", "/health")[0])
        self.assertEqual(200, self.http("GET", "/health")[0])
        status, headers, content = self.https("GET", "/tablet/menu")
        self.assertEqual((200, b"<!doctype html><title>RhemAlice</title>"), (status, content))
        self.assertEqual("no-cache", headers["cache-control"])
        status, headers, _ = self.https("GET", "/assets/app-1a2b.js")
        self.assertEqual((200, "text/javascript; charset=utf-8"), (status, headers["content-type"]))
        self.assertIn("immutable", headers["cache-control"])
        self.assertEqual("text/css; charset=utf-8", self.https("GET", "/assets/app-1a2b.css")[1]["content-type"])
        self.assertEqual("application/manifest+json",
                         self.https("GET", "/manifest.webmanifest")[1]["content-type"])
        status, headers, body = self.json_call(self.https, "GET", "/v1/nao-existe")
        self.assertEqual((404, "not_found"), (status, body["error"]))

    def test_plain_http_on_https_port_fails(self):
        connection = http.client.HTTPConnection("127.0.0.1", self.https_port, timeout=5)
        try:
            with self.assertRaises((OSError, http.client.HTTPException)):
                connection.request("GET", "/health")
                status = connection.getresponse().status
                if status == 400:  # HTTP.sys pode responder 400 em texto; nunca 200
                    raise OSError("bad request")
        finally:
            connection.close()

    def test_terminal_cookie_is_secure_only_over_real_tls(self):
        status, headers, _ = self.json_call(self.https, "GET", "/v1/tablet/terminal")
        self.assertEqual(401, status)
        self.assertIn("Secure", headers["set-cookie"])
        status, headers, _ = self.json_call(self.http, "GET", "/v1/tablet/terminal")
        self.assertEqual(401, status)
        self.assertNotIn("Secure", headers["set-cookie"])
        # Sem TrustProxy, X-Forwarded-Proto não torna a requisição segura.
        status, headers, _ = self.json_call(self.http, "GET", "/v1/tablet/terminal",
                                            headers={"X-Forwarded-Proto": "https"})
        self.assertNotIn("Secure", headers["set-cookie"])

    def test_pairing_over_https_and_network_transport(self):
        token = self.sign_in()
        _, code = self.paired_terminal(token)
        status, headers, body = self.json_call(self.https, "POST", "/v1/tablet/pairing", {"code": code["code"]},
                                               headers=CSRF)
        self.assertEqual(201, status, body)
        cookie = headers["set-cookie"]
        self.assertIn("Secure", cookie)
        self.assertIn("HttpOnly", cookie)
        secret = cookie.split(";", 1)[0]
        status, _, body = self.json_call(self.https, "GET", "/v1/tablet/terminal", headers={"Cookie": secret})
        self.assertEqual(200, status, body)
        if not self.lan:
            self.skipTest("sem endereço de rede local")
        # Da rede: HTTP recusado; HTTPS aceito.
        status, _, body = self.json_call(self.http, "GET", "/v1/tablet/terminal", headers={"Cookie": secret},
                                         host=self.lan)
        self.assertEqual((403, "https_required"), (status, body["error"]))
        status, _, body = self.json_call(self.https, "GET", "/v1/tablet/terminal", headers={"Cookie": secret},
                                         host=self.lan)
        self.assertEqual(200, status, body)

    def test_network_page_over_http_redirects_and_ca_is_downloadable(self):
        if not self.lan:
            self.skipTest("sem endereço de rede local")
        status, headers, _ = self.http("GET", "/tablet/pair?x=1", host=self.lan)
        self.assertEqual(308, status)
        self.assertEqual(f"https://{self.lan}:{self.https_port}/tablet/pair?x=1", headers["location"])
        # API por HTTP não é redirecionada (o Desktop de outra máquina continua funcionando).
        self.assertEqual(200, self.http("GET", "/health", host=self.lan)[0])
        status, headers, content = self.http("GET", "/rhemalice-food-ca.crt", host=self.lan)
        self.assertEqual((200, "application/x-x509-ca-cert"), (status, headers["content-type"]))
        self.assertTrue(content.startswith(b"0\x82"))  # DER
        # Loopback continua com HTTP (navegador no próprio servidor).
        self.assertEqual(200, self.http("GET", "/tablet")[0])

    def test_same_origin_https_and_host_with_https_port(self):
        origin = f"https://127.0.0.1:{self.https_port}"
        status, _, body = self.json_call(self.https, "POST", "/v1/sessions",
                                         {"login": security.LOGIN, "password": security.PUBLIC_PASSWORD},
                                         headers={"Origin": origin})
        self.assertEqual(201, status, body)
        status, _, body = self.json_call(self.https, "POST", "/v1/sessions",
                                         {"login": security.LOGIN, "password": security.PUBLIC_PASSWORD},
                                         headers={"Origin": f"http://127.0.0.1:{self.https_port}"})
        self.assertEqual((403, "browser_integration_not_enabled"), (status, body["error"]))

    def test_deployment_report(self):
        token = self.sign_in()
        unit, _ = self.paired_terminal(token)
        status, _, body = self.json_call(self.https, "GET", f"/v1/establishments/{unit['id']}/deployment")
        self.assertEqual(401, status)
        report = self.ok("GET", f"/v1/establishments/{unit['id']}/deployment", None, token)
        self.assertTrue(report["request_secure"])
        self.assertEqual({"enabled": True, "port": self.https_port},
                         {k: report["https"][k] for k in ("enabled", "port")})
        certificate = report["https"]["certificate"]
        self.assertEqual(self.thumbprint.upper(), certificate["thumbprint"].upper())
        self.assertTrue(certificate["found"])
        self.assertIn("localhost", certificate["dns_names"])
        self.assertGreaterEqual(certificate["days_left"], 0)
        self.assertTrue(report["web"]["published"])
        self.assertTrue(report["ca_certificate"]["available"])
        self.assertTrue(report["tablet_url"].startswith("https://"))
        self.assertTrue(report["tablet_url"].endswith(f":{self.https_port}/tablet"))
        self.assertEqual("console", report["server"]["process"])
        for issue in ("https_disabled", "certificate_not_bound", "certificate_not_found", "web_not_published",
                      "ca_certificate_missing", "loopback_only"):
            self.assertNotIn(issue, report["issues"])
        # Permissão: sem terminals.read na filial, 404/403 conforme o recurso; filial inexistente = 404.
        status, _, _ = self.json_call(self.https, "GET", f"/v1/establishments/{uuid.uuid4()}/deployment",
                                      token=token)
        self.assertEqual(404, status)


if __name__ == "__main__":
    unittest.main(verbosity=2)
