"""Backup local: settings, execução real do gbak no serviço e histórico (base temporária)."""
import importlib.util
from pathlib import Path
import subprocess
import time
import unittest

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)


class BackupApiTests(unittest.TestCase):
    setUpClass = classmethod(security.SecurityApiTests.setUpClass.__func__)
    tearDownClass = classmethod(security.SecurityApiTests.tearDownClass.__func__)
    request = security.SecurityApiTests.request
    sign_in = security.SecurityApiTests.sign_in

    def test_backup_settings_and_real_gbak(self):
        sample = subprocess.run([str(security.BIN / "RhemAliceFood.AdminTool.exe"), "sample"],
                                input="CARREGAR EXEMPLO\n", capture_output=True, text=True,
                                encoding="utf-8", errors="replace", env=self.env, timeout=30)
        self.assertEqual(0, sample.returncode, sample.stderr)
        token = self.sign_in()
        contexts = self.request("GET", "/v1/me/contexts", token=token)[2]
        establishment = contexts["companies"][0]["establishments"][0]["id"]
        base = f"/v1/establishments/{establishment}/backup"
        destination = Path(self.directory.name) / "backups-out"
        settings = {"enabled": False, "directory": str(destination), "frequency": "daily",
                    "time": "02:00", "weekday": 1, "retention": 3, "notify_on_failure": False}
        status, _, body = self.request("PUT", base + "/settings", settings, token=token)
        self.assertEqual(200, status, body)
        self.assertEqual(str(destination), body["settings"]["directory"])
        self.assertTrue(destination.is_dir())
        status, _, body = self.request("POST", base + "/run", {}, token=token)
        self.assertEqual(202, status, body)
        entry = None
        for _ in range(120):
            status, _, body = self.request("GET", base, token=token)
            self.assertEqual(200, status)
            if not body["running"]:
                entry = body["history"][0]
                break
            time.sleep(0.5)
        self.assertIsNotNone(entry, "backup did not finish in 60s")
        self.assertEqual("success", entry["status"], entry.get("message"))
        folder = Path(entry["folder"])
        self.assertTrue((folder / "database.fbk").is_file())
        self.assertGreater((folder / "database.fbk").stat().st_size, 0)
        self.assertGreater(entry["size_bytes"], 0)
        self.assertFalse(any(part == "rhemalice-food.fdb" for part in folder.rglob("*")
                             if part.is_file()), "raw live database must not be copied")


if __name__ == "__main__":
    unittest.main(verbosity=2)
