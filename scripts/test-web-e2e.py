"""React E2E: API Horse real + banco descartável + dados sintéticos + Playwright (admin web e tablet)."""
import base64
import importlib.util
import os
from pathlib import Path
import subprocess
import sys
import unittest

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)
_spec = importlib.util.spec_from_file_location("test_terminals_api", Path(__file__).with_name("test-terminals-api.py"))
terminals = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(terminals)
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
        # Fase 9.3: cardápio do tablet com foto, item sem preço vigente e pergunta de complemento.
        dishes = self.post(base + "/categories", {"name": "Pratos"})
        dish = self.post(base + "/products", {"code": "PF", "description": "Prato feito",
                                              "category_id": dishes["id"], "unit_id": un["id"]})
        water = self.post(base + "/products", {"code": "AGUA", "description": "Água mineral",
                                               "category_id": drinks["id"], "unit_id": un["id"]})
        self.post(base + "/products/" + dish["id"] + "/images", {
            "media_type": "image/png", "data_base64": base64.b64encode(terminals.png(40, 30)).decode()})
        self.post(est + "/menu-items", {"menu_id": menu["id"], "product_id": dish["id"]})
        self.post(est + "/menu-items", {"menu_id": menu["id"], "product_id": water["id"]})
        self.post(est + "/prices", {"product_id": dish["id"], "channel": "salon",
                                    "valid_from": "2026-01-01T00:00:00Z", "amount_cents": 3290})
        ice = self.post(base + "/option-groups", {"question": "Gelo?", "min_answers": 0, "max_answers": 1,
                                                  "min_quantity": 0, "max_quantity": 1, "pricing": "additional"})
        self.post(base + "/option-group-items", {"option_group_id": ice["id"], "description": "Com gelo",
                                                  "additional_cents": 0, "included": True})
        self.post(base + "/product-option-groups", {"product_id": juice["id"], "option_group_id": ice["id"]})
        # Fase 9.4: prato com pergunta obrigatória e adicionais pagos; produção na Cozinha.
        side = self.post(base + "/option-groups", {"question": "Acompanhamento", "min_answers": 1, "max_answers": 1,
                                                   "min_quantity": 1, "max_quantity": 1, "pricing": "additional"})
        for name in ("Arroz e feijão", "Salada"):
            self.post(base + "/option-group-items", {"option_group_id": side["id"], "description": name,
                                                      "additional_cents": 0, "included": True})
        extras = self.post(base + "/option-groups", {"question": "Adicionais", "min_answers": 0, "max_answers": 2,
                                                     "min_quantity": 0, "max_quantity": 2, "pricing": "additional"})
        for name, cents in (("Ovo frito", 300), ("Bacon", 500)):
            self.post(base + "/option-group-items", {"option_group_id": extras["id"], "description": name,
                                                      "additional_cents": cents, "included": False})
        for position, group in enumerate((side, extras), 1):
            self.post(base + "/product-option-groups", {"product_id": dish["id"], "option_group_id": group["id"],
                                                        "position": position})
        kitchen = self.post(est + "/production-sectors", {"name": "Cozinha"})
        self.post(est + "/sector-categories", {"category_id": dishes["id"], "production_sector_id": kitchen["id"]})
        hall = self.post(est + "/rooms", {"name": "Salão principal"})
        tables = [self.post(est + "/tables", {"room_id": hall["id"], "identification": "M%02d" % n, "capacity": 4,
                                               "position": n}) for n in range(1, 7)]
        # Fase 9.2: terminal de autoatendimento da mesa M01 (o código é gerado pelo próprio teste).
        terminal = self.post(est + "/table-terminals", {"name": "Tablet M01", "table_id": tables[0]["id"]})
        # Fase 9.4: terminal da mesa M02 para o pedido (o de M01 é revogado no teste de pareamento).
        ordering = self.post(est + "/table-terminals", {"name": "Tablet M02", "table_id": tables[1]["id"]})
        env = os.environ.copy()
        env.update({"RHEMALICE_FOOD_API_PORT": str(self.port), "RHEMALICE_FOOD_E2E_LOGIN": security.LOGIN,
                    "RHEMALICE_FOOD_E2E_PASSWORD": security.PUBLIC_PASSWORD,
                    "RHEMALICE_FOOD_E2E_API": self.url,
                    "RHEMALICE_FOOD_E2E_TERMINAL": est + "/table-terminals/" + terminal["id"],
                    "RHEMALICE_FOOD_E2E_ORDER_TERMINAL": est + "/table-terminals/" + ordering["id"],
                    "RHEMALICE_FOOD_E2E_ORDER_TABLE": tables[1]["id"],
                    "RHEMALICE_FOOD_E2E_ESTABLISHMENT": est})
        npx = "npx.cmd" if sys.platform == "win32" else "npx"
        result = subprocess.run([npx, "playwright", "test"], cwd=WEB, env=env, capture_output=True,
                                text=True, encoding="utf-8", errors="replace", timeout=600)
        sys.stdout.buffer.write(result.stdout[-3000:].encode("utf-8", "replace"))
        self.assertEqual(0, result.returncode, result.stderr[-3000:])


if __name__ == "__main__":
    unittest.main(verbosity=2)
