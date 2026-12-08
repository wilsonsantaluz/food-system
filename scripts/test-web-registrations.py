"""Cadastros pela tela web, ponta a ponta, em banco limpo (API real + Playwright)."""
import importlib.util
import os
from pathlib import Path
import subprocess
import sys
import unittest

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)
WEB = Path(__file__).resolve().parent.parent / "src" / "web"


class WebRegistrations(unittest.TestCase):
    setUpClass = classmethod(security.SecurityApiTests.setUpClass.__func__)
    tearDownClass = classmethod(security.SecurityApiTests.tearDownClass.__func__)
    request = security.SecurityApiTests.request
    sign_in = security.SecurityApiTests.sign_in

    def post(self, path, body):
        status, _, row = self.request("POST", path, body, token=self.token)
        self.assertEqual(201, status, (path, row))
        return row

    def test_every_registration_saves(self):
        self.token = self.sign_in()
        group = self.post("/v1/economic-groups", {"name": "Grupo"})
        company = self.post("/v1/companies", {"name": "Cozinha Base", "economic_group_id": group["id"]})
        self.post("/v1/establishments", {"name": "Cozinha em Cena", "company_id": company["id"]})
        env = os.environ.copy()
        env.update({"RHEMALICE_FOOD_API_PORT": str(self.port), "RHEMALICE_FOOD_E2E_LOGIN": security.LOGIN,
                    "RHEMALICE_FOOD_E2E_PASSWORD": security.PUBLIC_PASSWORD, "RHEMALICE_FOOD_E2E_REGISTRY": "1"})
        npx = "npx.cmd" if sys.platform == "win32" else "npx"
        result = subprocess.run([npx, "playwright", "test", "registrations.spec.ts", "--reporter=line"], cwd=WEB,
                                env=env, capture_output=True, text=True, encoding="utf-8", errors="replace",
                                timeout=400)
        sys.stdout.buffer.write(result.stdout[-4000:].encode("utf-8", "replace"))
        self.assertEqual(0, result.returncode, result.stderr[-2000:])


if __name__ == "__main__":
    unittest.main()
