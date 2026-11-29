"""React operational E2E: real Indy API + disposable SQLite + seeded synthetic data + Playwright."""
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


class WebOperationalE2E(unittest.TestCase):
    setUpClass = classmethod(security.SecurityApiTests.setUpClass.__func__)
    tearDownClass = classmethod(security.SecurityApiTests.tearDownClass.__func__)
    request = security.SecurityApiTests.request
    sign_in = security.SecurityApiTests.sign_in

    def post(self, path, body):
        status, _, row = self.request("POST", path, body, token=self.token)
        self.assertEqual(201, status, (path, row))
        return row

    def test_playwright_operational_flow(self):
        self.token = self.sign_in()
        group = self.post("/v1/economic-groups", {"name": "Grupo Web"})
        company = self.post("/v1/companies", {"name": "Restaurante Web", "economic_group_id": group["id"]})
        unit = self.post("/v1/establishments", {"name": "Unidade Centro", "company_id": company["id"]})
        base, est = "/v1/companies/" + company["id"], "/v1/establishments/" + unit["id"]
        drinks = self.post(base + "/categories", {"name": "Bebidas"})
        un = self.post(base + "/units", {"code": "UN", "description": "Unidade"})
        juice = self.post(base + "/products", {"code": "SUCO", "description": "Suco de laranja",
                                               "category_id": drinks["id"], "unit_id": un["id"]})
        menu = self.post(est + "/menus", {"name": "Salão", "channel": "salon"})
        self.post(est + "/menu-items", {"menu_id": menu["id"], "product_id": juice["id"]})
        self.post(est + "/prices", {"product_id": juice["id"], "channel": "salon",
                                    "valid_from": "2026-01-01T00:00:00Z", "amount_cents": 900})
        hall = self.post(est + "/rooms", {"name": "Salão principal"})
        for n in range(1, 7):
            self.post(est + "/tables", {"room_id": hall["id"], "identification": "M%02d" % n, "capacity": 4, "position": n})
        env = os.environ.copy()
        env.update({"RHEMALICE_FOOD_API_PORT": str(self.port), "RHEMALICE_FOOD_E2E_LOGIN": security.LOGIN,
                    "RHEMALICE_FOOD_E2E_PASSWORD": security.PUBLIC_PASSWORD})
        npx = "npx.cmd" if sys.platform == "win32" else "npx"
        result = subprocess.run([npx, "playwright", "test"], cwd=WEB, env=env, capture_output=True,
                                text=True, encoding="utf-8", errors="replace", timeout=600)
        sys.stdout.buffer.write(result.stdout[-3000:].encode("utf-8", "replace"))
        self.assertEqual(0, result.returncode, result.stderr[-3000:])


if __name__ == "__main__":
    unittest.main(verbosity=2)
