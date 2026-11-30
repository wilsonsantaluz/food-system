"""Captura a tela Pedidos com a divisão da conta (Fase 7) com uma API real descartável.

Exige a área de trabalho interativa do Windows e o build Delphi. Grava as capturas em
build/evidence/split; nunca lê o banco da aplicação nem credenciais reais.
"""
import importlib.util
from pathlib import Path
import subprocess
import unittest

_spec = importlib.util.spec_from_file_location("split_api", Path(__file__).with_name("test-split-api.py"))
split_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(split_api)
ROOT = Path(__file__).resolve().parent.parent


class SplitDesktopTests(unittest.TestCase):
    def test_capture_orders_split_in_both_themes(self):
        fixture = split_api.SplitApiTests
        fixture.setUpClass()
        try:
            case = fixture("test_call_number")
            case.setUp()
            orders, products, _ = case.fixture()
            order = case.ok("POST", orders, {"channel": "counter"}, status=201)[1]
            path = orders + "/" + order["id"]
            case.ok("POST", path + "/items", {"product_id": products["P1"], "quantity": 2}, status=201)
            order = case.ok("POST", path + "/items", {"product_id": products["P2"]}, status=201)[1]
            case.ok("POST", path + "/close", {}, headers={"If-Match": '"%d"' % order["version"]})
            directory = Path(fixture.directory.name)
            security = split_api.cash_api.orders_api.security
            (directory / "demo-credentials.txt").write_text(
                "login=" + security.LOGIN + "\npassword=" + security.PUBLIC_PASSWORD + "\n", encoding="utf-8")
            fixture.process.communicate(input="\n", timeout=10)
            command = ("& { param($script, $data, $port, $output) & $script -DataDir $data -Port $port "
                       "-Output $output -Pages @('orders') }")
            output = ROOT / "build/evidence/split"
            output.mkdir(parents=True, exist_ok=True)
            capture = subprocess.run([
                "powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", command,
                str(ROOT / "scripts/capture-ui.ps1"), str(directory), str(fixture.port), str(output)],
                capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=120)
            (ROOT / "build/phase-split-capture.log").write_text(capture.stdout + capture.stderr, encoding="utf-8")
            self.assertEqual(0, capture.returncode, capture.stdout + capture.stderr)
            for theme in ("light", "dark"):
                self.assertIn(f"captura: orders-options-{theme}.png", capture.stdout)
        finally:
            fixture.tearDownClass()


if __name__ == "__main__":
    unittest.main(verbosity=2)
