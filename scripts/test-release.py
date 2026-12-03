"""Publicação e verificação de versões (publish-release.ps1 → RhemAliceFood.Setup.exe --verify-only).

Gera uma versão numa pasta temporária (sem enviar), com a chave de assinatura do usuário atual, e confere
com o Setup real, de uma pasta local (instalação offline) e por HTTP: manifesto assinado, pacote e Setup
baixados com SHA-256, pacote extraído com version.txt e os scripts do instalador. Depois adultera o
manifesto, a assinatura e o pacote e confere que o Setup recusa. Exige o build (RHEMALICE_FOOD_BUILD_DIR,
com a pasta web) e PowerShell elevado (o Setup pede administrador); sem a chave de assinatura, é pulado.
"""
import ctypes
import functools
import http.server
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import threading
import unittest
import zipfile

ROOT = Path(__file__).resolve().parent.parent
BIN = Path(os.environ.get("RHEMALICE_FOOD_BUILD_DIR") or ROOT / "build/delphi")
KEY = Path(os.environ["APPDATA"]) / "RhemAliceFood" / "release-signing.key"


def is_admin():
    try:
        return bool(ctypes.windll.shell32.IsUserAnAdmin())
    except OSError:
        return False


class QuietHandler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


@unittest.skipUnless(is_admin() and KEY.exists() and (BIN / "RhemAliceFood.Setup.exe").exists(),
                     "exige elevação, a chave de publicação e o build com o Setup")
class ReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.directory = tempfile.TemporaryDirectory(prefix="RhemAliceFood.Release.")
        cls.output = Path(cls.directory.name) / "releases"
        result = subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
                                 str(ROOT / "scripts/publish-release.ps1"), "-BuildDir", str(BIN),
                                 "-Output", str(cls.output), "-Version", "9.8.7", "-Notes", "teste"],
                                capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=600)
        if result.returncode:
            cls.directory.cleanup()
            raise RuntimeError(result.stdout + result.stderr)
        handler = functools.partial(QuietHandler, directory=str(cls.output))
        cls.server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.directory.cleanup()

    def verify(self, source):
        target = Path(tempfile.mkdtemp(dir=self.directory.name, prefix="verify-"))
        code = subprocess.run([str(BIN / "RhemAliceFood.Setup.exe"), "--source", str(source),
                               "--verify-only", str(target)], timeout=300).returncode
        return code, (target / "verify.log").read_text(encoding="utf-8-sig"), target

    def copy_release(self, name):
        target = Path(self.directory.name) / name
        shutil.copytree(self.output, target)
        return target

    def test_manifest_lists_signed_package_and_setup(self):
        manifest = json.loads((self.output / "latest.json").read_text(encoding="utf-8"))
        self.assertEqual(("RhemAlice-Food", "9.8.7"), (manifest["product"], manifest["version"]))
        self.assertEqual("rhemalice-food-9.8.7.zip", manifest["package"]["file"])
        self.assertEqual("RhemAliceFood.Setup-9.8.7.exe", manifest["setup"]["file"])
        self.assertEqual(64, len(manifest["package"]["sha256"]))
        self.assertTrue((self.output / "latest.json.sig").read_text().strip())

    def test_package_has_no_source_or_compiler_files(self):
        package = self.output / "rhemalice-food-9.8.7.zip"
        with zipfile.ZipFile(package) as archive:
            unwanted = [name for name in archive.namelist()
                        if name.lower().endswith((".pas", ".dfm", ".dpr", ".dproj", ".dpk",
                                                  ".inc", ".drc", ".dcu", ".dcp", ".dcpil"))]
        self.assertEqual([], unwanted)

    def test_existing_release_is_not_overwritten(self):
        manifest = (self.output / 'latest.json').read_bytes()
        result = subprocess.run(['powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File',
                                 str(ROOT / 'scripts/publish-release.ps1'), '-BuildDir', str(BIN),
                                 '-Output', str(self.output), '-Version', '9.8.7'],
                                capture_output=True, timeout=60)
        self.assertNotEqual(0, result.returncode)
        self.assertEqual(manifest, (self.output / 'latest.json').read_bytes())

    def test_setup_verifies_and_extracts_from_local_folder(self):
        code, log, target = self.verify(self.output)
        self.assertEqual(0, code, log)
        self.assertIn("version=9.8.7", log)
        package = target / "package"
        self.assertEqual("9.8.7", (package / "version.txt").read_text(encoding="utf-8").strip())
        for required in ("RhemAliceFood.Server.exe", "RhemAliceFood.Desktop.exe", "RhemAliceFood.Setup.exe",
                         "libsodium.dll", "scripts/install-server.ps1", "scripts/install-service.ps1",
                         "web/index.html", "firebird"):
            self.assertTrue((package / required).exists(), required)
        for forbidden in ("RhemAliceFood.Tests.exe", "dcu", "RhemAliceFood.Server.ini"):
            self.assertFalse((package / forbidden).exists(), forbidden)

    def test_setup_downloads_over_http(self):
        port = self.server.server_address[1]
        code, log, target = self.verify(f"http://127.0.0.1:{port}/")
        self.assertEqual(0, code, log)
        self.assertTrue((target / "RhemAliceFood.Setup-9.8.7.exe").exists())

    def test_tampered_manifest_is_rejected(self):
        folder = self.copy_release("tampered-manifest")
        manifest = (folder / "latest.json").read_bytes().replace(b"9.8.7", b"9.8.8", 1)
        (folder / "latest.json").write_bytes(manifest)
        code, log, _ = self.verify(folder)
        self.assertEqual(2, code, log)
        self.assertIn("Assinatura do manifesto inválida", log)

    def test_missing_signature_is_rejected(self):
        folder = self.copy_release("no-signature")
        (folder / "latest.json.sig").write_text("AAAA", encoding="utf-8")
        code, log, _ = self.verify(folder)
        self.assertEqual(2, code, log)

    def test_tampered_package_is_rejected(self):
        folder = self.copy_release("tampered-package")
        package = folder / "rhemalice-food-9.8.7.zip"
        data = bytearray(package.read_bytes())
        data[len(data) // 2] ^= 0xFF
        package.write_bytes(bytes(data))
        code, log, target = self.verify(folder)
        self.assertEqual(2, code, log)
        self.assertIn("não confere com o manifesto", log)
        self.assertFalse((target / "rhemalice-food-9.8.7.zip").exists())


if __name__ == "__main__":
    unittest.main(verbosity=2)
