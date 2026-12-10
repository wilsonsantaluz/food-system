"""Sample data migration: applied by AdminTool, repeatable, isolated history, served by the real API."""
import importlib.util
from pathlib import Path
import fbdb
import subprocess
import unittest

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)


def sample(env, confirmation="CARREGAR EXEMPLO"):
    return subprocess.run([str(security.BIN / "RhemAliceFood.AdminTool.exe"), "sample"], input=confirmation + "\n",
                          capture_output=True, text=True, encoding="utf-8", errors="replace", env=env, timeout=30)


class SampleDataTests(unittest.TestCase):
    setUpClass = classmethod(security.SecurityApiTests.setUpClass.__func__)
    tearDownClass = classmethod(security.SecurityApiTests.tearDownClass.__func__)
    request = security.SecurityApiTests.request
    sign_in = security.SecurityApiTests.sign_in

    def db(self):
        return fbdb.connect(Path(self.directory.name))

    def test_sample_is_explicit_repeatable_and_isolated(self):
        self.assertNotEqual(0, sample(self.env, "sim").returncode)  # confirmação obrigatória
        first = sample(self.env)
        self.assertEqual(0, first.returncode, first.stderr)
        self.assertEqual(0, sample(self.env).returncode)  # repetir não duplica
        connection = self.db()
        try:
            self.assertEqual(4, connection.execute("SELECT count(*) FROM sample_migrations").fetchone()[0])
            production = connection.execute("SELECT max(version) FROM schema_migrations").fetchone()[0]
            self.assertGreaterEqual(production, 28)  # schema candidato da Fase H
            # Gatilho da 010: empresa nova já nasce com as formas de pagamento do Consumer.
            self.assertEqual(12, connection.execute("SELECT count(*) FROM payment_methods m JOIN companies c "
                                                    "ON c.id = m.company_id WHERE c.name='Restaurante Sabor da Casa'").fetchone()[0])
            self.assertEqual(1, connection.execute("SELECT count(*) FROM companies WHERE name='Restaurante Sabor da Casa'").fetchone()[0])
            self.assertEqual(1, connection.execute("SELECT count(*) FROM users").fetchone()[0])  # sem usuários de exemplo
            # Cardápio de demonstração (migração 3): guarnições com tamanhos de preço próprio, grupos de opções e fotos.
            self.assertEqual(18, connection.execute("SELECT count(*) FROM product_sizes").fetchone()[0])
            self.assertEqual(7, connection.execute("SELECT count(*) FROM option_groups").fetchone()[0])
            self.assertEqual(11, connection.execute("SELECT count(*) FROM product_option_groups").fetchone()[0])
            self.assertEqual(13, connection.execute("SELECT count(*) FROM product_images").fetchone()[0])
            ids = [r[0] for r in connection.execute("SELECT id FROM product_images").fetchall()]
            images = Path(self.directory.name) / "images"
            for image_id in ids:
                self.assertTrue((images / (image_id + ".bin")).is_file(), image_id)
        finally:
            connection.close()
        token = self.sign_in()
        contexts = self.request("GET", "/v1/me/contexts", token=token)[2]
        company = next(c for c in contexts["companies"] if c["name"] == "Restaurante Sabor da Casa")
        units = {u["name"]: u["id"] for u in company["establishments"]}
        view = self.request("GET", "/v1/establishments/%s/menu-view?channel=salon&at=2026-06-01T12:00:00Z" % units["Unidade Centro"], token=token)[2]
        prices = {item["code"]: item["amount_cents"] for item in view["items"]}
        self.assertEqual(3200, prices["PRA01"])
        self.assertIn("CAM01", prices); self.assertIn("PIZ01", prices); self.assertIn("GUA01", prices)  # guarnição com tamanhos: o menu traz o item (preço por tamanho)
        delivery = self.request("GET", "/v1/establishments/%s/menu-view?channel=delivery&at=2026-06-01T12:00:00Z" % units["Unidade Centro"], token=token)[2]
        self.assertEqual(3520, {i["code"]: i["amount_cents"] for i in delivery["items"]}["PRA01"])
        shopping = self.request("GET", "/v1/establishments/%s/menu-view?channel=salon&at=2026-06-01T12:00:00Z" % units["Unidade Shopping"], token=token)[2]
        self.assertNotIn("PRA03", [i["code"] for i in shopping["items"]])  # indisponível nesta filial
        tables = self.request("GET", "/v1/establishments/%s/tables?page_size=100" % units["Unidade Centro"], token=token)[2]
        self.assertEqual(22, tables["meta"]["total"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
