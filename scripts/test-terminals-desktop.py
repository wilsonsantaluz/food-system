"""Captura a aba Terminais (Salão e mesas, Fase 9.2) com uma API real descartável.

Exige a área de trabalho interativa do Windows e o build Delphi. Grava as capturas em
build/evidence/terminals; nunca lê o banco da aplicação nem credenciais reais.
"""
import importlib.util
from pathlib import Path
import subprocess
import unittest

_spec = importlib.util.spec_from_file_location("terminals_api", Path(__file__).with_name("test-terminals-api.py"))
terminals_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(terminals_api)
ROOT = Path(__file__).resolve().parent.parent


class TerminalsDesktopTests(unittest.TestCase):
    def test_capture_terminals_tab_in_both_themes(self):
        fixture = terminals_api.TerminalsApiTests
        fixture.setUpClass()
        try:
            case = fixture("test_register_pair_identify_and_revoke")
            case.setUp()
            for unit in case.fixture():
                paired = case.terminal(unit, 0, "Tablet mesa 1")
                case.pair(case.code(unit, paired)["code"])
                case.terminal(unit, 1, "Tablet mesa 2")
            directory = Path(fixture.directory.name)
            security = terminals_api.security
            (directory / "demo-credentials.txt").write_text(
                "login=" + security.LOGIN + "\npassword=" + security.PUBLIC_PASSWORD + "\n", encoding="utf-8")
            fixture.stop_server()
            command = ("& { param($script, $data, $port, $output) & $script -DataDir $data -Port $port "
                       "-Output $output -Pages @('terminals') }")
            output = ROOT / "build/evidence/terminals"
            output.mkdir(parents=True, exist_ok=True)
            capture = subprocess.run([
                "powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", command,
                str(ROOT / "scripts/capture-ui.ps1"), str(directory), str(fixture.port), str(output)],
                capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=180)
            (ROOT / "build/phase-terminals-capture.log").write_text(capture.stdout + capture.stderr, encoding="utf-8")
            self.assertEqual(0, capture.returncode, capture.stdout + capture.stderr)
            for theme in ("light", "dark"):
                for name in ("list", "code"):
                    self.assertIn(f"captura: terminals-{name}-{theme}.png", capture.stdout)
        finally:
            fixture.tearDownClass()


if __name__ == "__main__":
    unittest.main(verbosity=2)
