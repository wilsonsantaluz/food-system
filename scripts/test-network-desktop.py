"""Captura a modal "Rede e tablets" (Fase 9.6) com uma API real descartável e HTTPS nativo.

Exige a área de trabalho interativa do Windows, o build Delphi e PowerShell elevado (certificado
temporário associado com netsh, como em test-https.py; removido no fim). Grava as capturas em
build/evidence/network; nunca lê o banco da aplicação nem credenciais reais.
"""
import importlib.util
from pathlib import Path
import subprocess
import unittest

_spec = importlib.util.spec_from_file_location("terminals_api", Path(__file__).with_name("test-terminals-api.py"))
terminals_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(terminals_api)
_https_spec = importlib.util.spec_from_file_location("test_https", Path(__file__).with_name("test-https.py"))
https = importlib.util.module_from_spec(_https_spec)
_https_spec.loader.exec_module(https)
ROOT = Path(__file__).resolve().parent.parent


@unittest.skipUnless(https.is_admin(), "HTTPS nativo exige processo elevado")
class NetworkDesktopTests(unittest.TestCase):
    def test_capture_network_modal_in_both_themes(self):
        fixture = terminals_api.TerminalsApiTests
        fixture.setUpClass()
        https_port = https.free_port()
        thumbprint = None
        bound = False
        try:
            case = fixture("test_register_pair_identify_and_revoke")
            case.setUp()
            case.fixture()
            directory = Path(fixture.directory.name)
            security = terminals_api.security
            (directory / "demo-credentials.txt").write_text(
                "login=" + security.LOGIN + "\npassword=" + security.PUBLIC_PASSWORD + "\n", encoding="utf-8")
            fixture.stop_server()
            lan = https.lan_address()
            san = "DNS=localhost&IPAddress=127.0.0.1" + (f"&IPAddress={lan}" if lan else "")
            certificates = directory / "certificates"
            certificates.mkdir(exist_ok=True)
            thumbprint = https.powershell(
                "$c = New-SelfSignedCertificate -CertStoreLocation Cert:\\LocalMachine\\My -Subject 'CN=caixa-demo' "
                f"-FriendlyName 'RhemAlice-Food captura' -TextExtension @('2.5.29.17={{text}}{san}') "
                f"-NotAfter (Get-Date).AddDays(400); Export-Certificate -Cert $c "
                f"-FilePath '{certificates / 'rhemalice-food-ca.crt'}' | Out-Null; $c.Thumbprint")
            subprocess.run(["netsh", "http", "add", "sslcert", f"ipport=0.0.0.0:{https_port}",
                            f"certhash={thumbprint}", f"appid={https.APP_ID}", "certstorename=MY"],
                           check=True, capture_output=True, timeout=30)
            bound = True
            command = ("& { param($script, $data, $port, $output) & $script -DataDir $data -Port $port "
                       "-Output $output -Pages @('network') }")
            output = ROOT / "build/evidence/network"
            output.mkdir(parents=True, exist_ok=True)
            env = dict(fixture.env)
            env.update({"RHEMALICE_FOOD_HTTPS_PORT": str(https_port), "RHEMALICE_FOOD_API_BIND": "0.0.0.0",
                        "RHEMALICE_FOOD_ALLOWED_HOSTS": lan or "", "RHEMALICE_FOOD_TRUST_PROXY": "false"})
            env.pop("RHEMALICE_FOOD_WEB_ROOT", None)  # pasta web do pacote
            capture = subprocess.run([
                "powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", command,
                str(ROOT / "scripts/capture-ui.ps1"), str(directory), str(fixture.port), str(output)],
                capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=240, env=env)
            (ROOT / "build/phase-network-capture.log").write_text(capture.stdout + capture.stderr, encoding="utf-8")
            self.assertEqual(0, capture.returncode, capture.stdout + capture.stderr)
            for theme in ("light", "dark"):
                for name in ("app", "ca"):
                    self.assertIn(f"captura: network-{name}-{theme}.png", capture.stdout)
        finally:
            if bound:
                subprocess.run(["netsh", "http", "delete", "sslcert", f"ipport=0.0.0.0:{https_port}"],
                               capture_output=True, timeout=30)
            if thumbprint:
                https.powershell(f"Remove-Item -Path Cert:\\LocalMachine\\My\\{thumbprint} -ErrorAction SilentlyContinue")
            fixture.tearDownClass()


if __name__ == "__main__":
    unittest.main(verbosity=2)
