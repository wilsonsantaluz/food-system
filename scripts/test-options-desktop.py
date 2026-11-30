"""Capture the phase-5 VCL screens with a disposable real API fixture.

Requires Windows interactive desktop and the Delphi build. Writes screenshots to
build/evidence/options; never reads the application database or real credentials.
"""
import importlib.util
from pathlib import Path
import subprocess
import unittest

_spec = importlib.util.spec_from_file_location("options_api", Path(__file__).with_name("test-options-api.py"))
options_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(options_api)
ROOT = Path(__file__).resolve().parent.parent


class OptionsDesktopTests(unittest.TestCase):
    def test_capture_designer_frames_in_both_themes(self):
        fixture = options_api.OptionsApiTests
        fixture.setUpClass()
        try:
            case = fixture("test_half_and_half_average")
            case.setUp()
            case.options_fixture()
            directory = Path(fixture.directory.name)
            security = options_api.orders_api.security
            (directory / "demo-credentials.txt").write_text(
                "login=" + security.LOGIN + "\npassword=" + security.PUBLIC_PASSWORD + "\n", encoding="utf-8")
            fixture.process.communicate(input="\n", timeout=10)
            # Structured parameter binding keeps filesystem paths out of command strings.
            command = "& { param($script, $data, $port, $output) & $script -DataDir $data -Port $port -Output $output -Pages @('options','orders') }"
            capture = subprocess.run([
                "powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", command,
                str(ROOT / "scripts/capture-ui.ps1"), str(directory), str(fixture.port),
                str(ROOT / "build/evidence/options")], capture_output=True, text=True,
                encoding="utf-8", errors="replace", timeout=120)
            (ROOT / "build/phase-options-capture.log").write_text(capture.stdout + capture.stderr, encoding="utf-8")
            self.assertEqual(0, capture.returncode, capture.stdout + capture.stderr)
            for theme in ("light", "dark"):
                for screen in ("catalog-options-0", "catalog-options-1", "catalog-options-2", "orders-options"):
                    self.assertIn("captura: " + screen + "-" + theme + ".png", capture.stdout)
        finally:
            fixture.tearDownClass()


if __name__ == "__main__":
    unittest.main(verbosity=2)
