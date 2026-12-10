"""Ensaio de atualização do banco: o servidor volta a aplicar a última migração (054, dados de partida)
sobre uma empresa que já existe, sem perder o que o cliente cadastrou, e pode reiniciar sem duplicar.

Os ensaios antigos de 023 -> 028 desfaziam estruturas à mão e deixaram de alcançar o esquema atual.
"""
import importlib.util
from pathlib import Path
import shutil
import subprocess
import time
import unittest
import uuid

import fbdb

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)


class MigrationUpgradeTests(unittest.TestCase):
    setUpClass = classmethod(security.SecurityApiTests.setUpClass.__func__)
    tearDownClass = classmethod(security.SecurityApiTests.tearDownClass.__func__)
    request = security.SecurityApiTests.request
    sign_in = security.SecurityApiTests.sign_in

    def ok(self, method, path, body=None, status=200, headers=None):
        code, response_headers, payload = self.request(method, path, body, token=self.token, headers=headers)
        self.assertEqual(status, code, (method, path, payload))
        return response_headers, payload

    def start_server(self):
        type(self).process = subprocess.Popen(
            [str(security.BIN / "RhemAliceFood.Server.exe")], stdin=subprocess.PIPE,
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, encoding="utf-8",
            errors="replace", env=type(self).env)
        for _ in range(70):
            try:
                with type(self).opener.open(type(self).url + "/health", timeout=1) as response:
                    if response.status == 200:
                        return
            except (OSError, Exception):
                time.sleep(0.1)
        try:
            _, error = type(self).process.communicate(input="\n", timeout=5)
        except Exception:
            type(self).process.kill()
            _, error = type(self).process.communicate()
        self.fail("servidor não subiu após a migração: " + (error or "")[-1500:])

    def stop_server(self):
        process = type(self).process
        if process.poll() is not None:
            return
        try:
            process.communicate(input="\n", timeout=8)
        except subprocess.TimeoutExpired:
            process.kill()
            process.communicate()

    def test_last_migration_seeds_existing_company_without_touching_own_data(self):
        self.token = self.sign_in()
        suffix = uuid.uuid4().hex[:6]
        group = self.ok("POST", "/v1/economic-groups", {"name": "Upgrade " + suffix}, status=201)[1]
        company = self.ok("POST", "/v1/companies", {"name": "Empresa " + suffix,
                                                    "economic_group_id": group["id"]}, status=201)[1]
        cid = company["id"]
        self.stop_server()
        with fbdb.connect(Path(self.directory.name)) as db:
            # empresa "antiga": sem o plano de partida, com uma categoria propria de mesmo nome
            for number in range(1, 6):
                db.execute(f"DROP TRIGGER companies_fin_categories_{number}")
            db.execute(f"DELETE FROM financial_categories WHERE company_id='{cid}' AND parent_id IS NOT NULL")
            db.execute(f"DELETE FROM financial_categories WHERE company_id='{cid}'")
            db.execute("INSERT INTO financial_categories (id, company_id, name, parent_id, kind, dre_group, \"POSITION\") "
                       f"VALUES ('{uuid.uuid4()}', '{cid}', 'Fornecedores', NULL, 'expense', 'other', 5)")
            db.execute(f"DELETE FROM units WHERE company_id='{cid}'")
            db.execute(f"DELETE FROM categories WHERE company_id='{cid}'")
            db.execute("DELETE FROM schema_migrations WHERE version=54")
        for _ in range(2):  # a segunda partida prova que reexecutar e seguro
            self.start_server()
            self.token = self.sign_in()
            rows = self.ok("GET", f"/v1/companies/{cid}/financial-categories?page_size=100")[1]["data"]
            self.assertEqual(74, len(rows))
            own = next(r for r in rows if r["name"] == "Fornecedores")
            self.assertEqual(("other", 5), (own["dre_group"], own["position"]))
            self.assertTrue(any(r["name"] == "Aquisição de Insumos" and r["parent_id"] == own["id"] for r in rows))
            self.assertEqual(14, len(self.ok("GET", f"/v1/companies/{cid}/units?page_size=100")[1]["data"]))
            self.assertEqual(6, len(self.ok("GET", f"/v1/companies/{cid}/categories?page_size=100")[1]["data"]))
            self.stop_server()
        self.start_server()
        self.token = self.sign_in()
        other = self.ok("POST", "/v1/companies", {"name": "Nova " + suffix, "economic_group_id": group["id"]},
                        status=201)[1]
        self.assertEqual(74, len(self.ok("GET", f"/v1/companies/{other['id']}/financial-categories?page_size=100")[1]["data"]))


if __name__ == "__main__":
    unittest.main(verbosity=2)
