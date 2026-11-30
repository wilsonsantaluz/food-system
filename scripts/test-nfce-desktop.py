"""Captura a aba NFC-e da tela Impressão e o logotipo no cadastro da empresa (Fase 8).

Usa a SEFAZ simulada (test-nfce-api.py): uma nota autorizada, uma rejeitada e uma em contingência,
e um logotipo PNG gerado na hora. Grava em build/evidence/nfce; nunca usa o banco real.
"""
import base64
import importlib.util
from pathlib import Path
import struct
import subprocess
import unittest
import zlib

_spec = importlib.util.spec_from_file_location("nfce_api", Path(__file__).with_name("test-nfce-api.py"))
nfce_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(nfce_api)
ROOT = Path(__file__).resolve().parent.parent


def png(width=120, height=60):
    """PNG RGB simples (faixas verde e branca) sem dependências."""
    rows = b"".join(b"\x00" + bytes((20, 120, 100) if y < height // 2 else (255, 255, 255)) * width
                    for y in range(height))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)) +
            chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))


class NfceDesktopTests(unittest.TestCase):
    def test_capture_nfce_tab_and_company_logo(self):
        fixture = nfce_api.NfceApiTests
        fixture.setUpClass()
        try:
            case = fixture("test_authorized_on_payment_with_danfe_and_cancel")
            case.setUp()
            f = case.fixture()
            case.scenarios("authorize")
            case.paid_order(f)
            case.scenarios("reject:778:Informado NCM inexistente")
            case.paid_order(f)
            case.scenarios("offline")
            case.paid_order(f)
            case.ok("PUT", f["cbase"] + "/logo", {"media_type": "image/png",
                                                  "data_base64": base64.b64encode(png()).decode("ascii")},
                    status=204)
            directory = Path(fixture.directory.name)
            security = nfce_api.fiscal_api.security
            (directory / "demo-credentials.txt").write_text(
                "login=" + security.LOGIN + "\npassword=" + security.PUBLIC_PASSWORD + "\n", encoding="utf-8")
            fixture.process.communicate(input="\n", timeout=10)
            command = ("& { param($script, $data, $port, $output) & $script -DataDir $data -Port $port "
                       "-Output $output -Pages @('printing','company-logo') }")
            output = ROOT / "build/evidence/nfce"
            output.mkdir(parents=True, exist_ok=True)
            capture = subprocess.run([
                "powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", command,
                str(ROOT / "scripts/capture-ui.ps1"), str(directory), str(fixture.port), str(output)],
                capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=150)
            (ROOT / "build/phase-nfce-capture.log").write_text(capture.stdout + capture.stderr, encoding="utf-8")
            self.assertEqual(0, capture.returncode, capture.stdout + capture.stderr)
            for theme in ("light", "dark"):
                self.assertIn(f"captura: printing-3-{theme}.png", capture.stdout)
                self.assertIn(f"captura: company-logo-{theme}.png", capture.stdout)
        finally:
            fixture.tearDownClass()


if __name__ == "__main__":
    unittest.main(verbosity=2)
