"""Captura a tela Impressão (Fase 6) com uma API real descartável.

Exige a área de trabalho interativa do Windows e o build Delphi. Grava as capturas em
build/evidence/printing; nunca lê o banco da aplicação nem credenciais reais.
"""
import importlib.util
from pathlib import Path
import subprocess
import unittest

_spec = importlib.util.spec_from_file_location("printing_api", Path(__file__).with_name("test-printing-api.py"))
printing_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(printing_api)
ROOT = Path(__file__).resolve().parent.parent


class PrintingDesktopTests(unittest.TestCase):
    def test_capture_printing_screen_in_both_themes(self):
        fixture = printing_api.PrintingApiTests
        fixture.setUpClass()
        try:
            case = fixture("test_sectors_and_production_jobs")
            case.setUp()
            f = case.printing_fixture()
            sectors = f["ebase"] + "/production-sectors"
            kitchen = case.ok("POST", sectors, {"name": "Cozinha", "printer_host": "192.0.2.10",
                                                "printer_port": 9100}, status=201)[1]
            case.ok("POST", sectors, {"name": "Bar", "paper_columns": 32}, status=201)
            case.ok("POST", f["ebase"] + "/sector-categories", {"category_id": f["dishes_category"],
                                                                "production_sector_id": kitchen["id"]}, status=201)
            case.ok("POST", f["path"] + "/items", {"product_id": f["products"]["P1"], "quantity": 2,
                                                    "note": "sem cebola", "options": [
                                                        {"option_id": f["options"][0]["id"], "quantity": 1}]},
                    status=201)
            case.ok("POST", f["path"] + "/items", {"product_id": f["juice"]["id"]}, status=201)
            case.ok("POST", f["path"] + "/send")
            case.ok("POST", f["path"] + "/print", {"kind": "bill"}, status=201)
            directory = Path(fixture.directory.name)
            security = printing_api.options_api.orders_api.security
            (directory / "demo-credentials.txt").write_text(
                "login=" + security.LOGIN + "\npassword=" + security.PUBLIC_PASSWORD + "\n", encoding="utf-8")
            fixture.process.communicate(input="\n", timeout=10)
            command = ("& { param($script, $data, $port, $output) & $script -DataDir $data -Port $port "
                       "-Output $output -Pages @('printing') }")
            output = ROOT / "build/evidence/printing"
            output.mkdir(parents=True, exist_ok=True)
            capture = subprocess.run([
                "powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", command,
                str(ROOT / "scripts/capture-ui.ps1"), str(directory), str(fixture.port), str(output)],
                capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=120)
            (ROOT / "build/phase-printing-capture.log").write_text(capture.stdout + capture.stderr, encoding="utf-8")
            self.assertEqual(0, capture.returncode, capture.stdout + capture.stderr)
            for theme in ("light", "dark"):
                for tab in range(3):
                    self.assertIn(f"captura: printing-{tab}-{theme}.png", capture.stdout)
        finally:
            fixture.tearDownClass()


if __name__ == "__main__":
    unittest.main(verbosity=2)
