"""Restaurante de demonstração em instalação nova (o que o Setup faz com a opção "Carregar demonstração"):
o AdminTool carrega o exemplo num diretório de dados vazio, ANTES de existir o administrador, e o
bootstrap do administrador continua funcionando depois, sem tocar nos dados de exemplo."""
import importlib.util
from pathlib import Path
import fbdb
import os
import tempfile
import unittest

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)
_sample = importlib.util.spec_from_file_location("test_sample_data", Path(__file__).with_name("test-sample-data.py"))
sample_module = importlib.util.module_from_spec(_sample)
_sample.loader.exec_module(sample_module)


class FreshDemoTests(unittest.TestCase):
    def test_demo_before_administrator(self):
        with tempfile.TemporaryDirectory(prefix="RhemAliceFood.Fresh.") as directory:
            env = os.environ.copy()
            env["RHEMALICE_FOOD_DATA_DIR"] = directory
            loaded = sample_module.sample(env)
            self.assertEqual(0, loaded.returncode, loaded.stdout + loaded.stderr)
            self.assertIn("Fotos de demonstracao copiadas: 25", loaded.stdout)
            self.assertEqual(25, len(list((Path(directory) / "images").glob("*.bin"))))
            db = fbdb.connect(Path(directory))
            try:
                self.assertEqual(0, db.execute("SELECT count(*) FROM users").fetchone()[0])
                self.assertEqual(1, db.execute("SELECT count(*) FROM companies").fetchone()[0])
            finally:
                db.close()
            self.assertEqual(0, sample_module.sample(env).returncode)  # repetir não duplica
            created = security.tool(env)
            self.assertEqual(0, created.returncode, created.stderr)
            db = fbdb.connect(Path(directory))
            try:
                self.assertEqual(1, db.execute("SELECT count(*) FROM users").fetchone()[0])
                self.assertEqual(1, db.execute("SELECT count(*) FROM companies").fetchone()[0])
            finally:
                db.close()


if __name__ == "__main__":
    unittest.main(verbosity=2)
