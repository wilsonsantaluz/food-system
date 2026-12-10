"""Dados de partida (migração 054): empresa nova nasce com o plano de contas do Consumer, e o plano é
idempotente. Contra a API real, em banco temporário."""
import importlib.util
from pathlib import Path
import fbdb
import unittest
import uuid

_spec = importlib.util.spec_from_file_location("test_cash_api", Path(__file__).with_name("test-cash-api.py"))
cash_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cash_api)


class DefaultDataTests(unittest.TestCase):
    setUpClass = classmethod(cash_api.CashApiTests.setUpClass.__func__)
    tearDownClass = classmethod(cash_api.CashApiTests.tearDownClass.__func__)
    request = cash_api.CashApiTests.request
    sign_in = cash_api.CashApiTests.sign_in
    setUp = cash_api.CashApiTests.setUp
    ok = cash_api.CashApiTests.ok

    def test_new_company_gets_financial_categories(self):
        self.token = self.sign_in()
        suffix = uuid.uuid4().hex[:6]
        group = self.ok("POST", "/v1/economic-groups", {"name": "Grupo " + suffix}, status=201)[1]
        company = self.ok("POST", "/v1/companies", {"name": "Empresa " + suffix,
                                                    "economic_group_id": group["id"]}, status=201)[1]
        data = self.ok("GET", f"/v1/companies/{company['id']}/financial-categories?page_size=100")[1]
        rows = data["data"] if isinstance(data, dict) else data
        roots = {r["name"]: r for r in rows if not r.get("parent_id")}
        for name in ("Fornecedores", "Despesas e Utilidades Prediais", "Salários, Encargos e Benefícios",
                     "Impostos e Contribuições", "IR e CSLL", "Outras Receitas", "Receitas Financeiras"):
            self.assertIn(name, roots)
        self.assertEqual("tax", roots["Impostos e Contribuições"]["dre_group"])
        self.assertEqual("income", roots["Outras Receitas"]["kind"])
        children = {r["name"]: r for r in rows if r.get("parent_id")}
        self.assertEqual(roots["Despesas e Utilidades Prediais"]["id"], children["Aluguel"]["parent_id"])
        self.assertEqual(roots["Impostos e Contribuições"]["id"], children["Simples Nacional"]["parent_id"])
        self.assertEqual(74, len(rows))

    def test_upgrade_statements_fill_only_what_is_missing(self):
        """Mesmo SQL da migração para empresas existentes: preenche o que falta e pode repetir sem duplicar."""
        self.token = self.sign_in()
        suffix = uuid.uuid4().hex[:6]
        group = self.ok("POST", "/v1/economic-groups", {"name": "Grupo " + suffix}, status=201)[1]
        company = self.ok("POST", "/v1/companies", {"name": "Empresa " + suffix,
                                                    "economic_group_id": group["id"]}, status=201)[1]
        cid = company["id"]
        db = fbdb.connect(Path(self.directory.name))
        try:
            db.execute(f"DELETE FROM financial_categories WHERE company_id='{cid}' AND parent_id IS NOT NULL")
            db.execute(f"DELETE FROM financial_categories WHERE company_id='{cid}'")
            # o cliente ja tinha uma principal com o mesmo nome: nao pode ser duplicada nem alterada
            db.execute("INSERT INTO financial_categories (id, company_id, name, parent_id, kind, dre_group, \"POSITION\") "
                       f"VALUES ('{uuid.uuid4()}', '{cid}', 'Fornecedores', NULL, 'expense', 'other', 5)")
            root = ("INSERT INTO financial_categories (id, company_id, name, parent_id, kind, dre_group, \"POSITION\") "
                    "SELECT LOWER(UUID_TO_CHAR(GEN_UUID())), c.id, '{n}', NULL, 'expense', 'operating', 10 FROM companies c "
                    "WHERE c.id='{c}' AND NOT EXISTS (SELECT 1 FROM financial_categories x WHERE x.company_id = c.id "
                    "AND x.parent_id IS NULL AND LOWER(x.name) = LOWER('{n}'))")
            child = ("INSERT INTO financial_categories (id, company_id, name, parent_id, kind, dre_group, \"POSITION\") "
                     "SELECT LOWER(UUID_TO_CHAR(GEN_UUID())), p.company_id, 'Aluguel', p.id, 'expense', NULL, 10 "
                     "FROM financial_categories p WHERE p.company_id = p.company_id AND p.company_id='{c}' AND p.parent_id IS NULL "
                     "AND p.kind = 'expense' AND LOWER(p.name) = LOWER('Despesas e Utilidades Prediais') AND NOT EXISTS "
                     "(SELECT 1 FROM financial_categories x WHERE x.company_id = p.company_id AND x.parent_id = p.id "
                     "AND LOWER(x.name) = LOWER('Aluguel'))")
            for _ in range(2):
                db.execute(root.format(n="Fornecedores", c=cid))
                db.execute(root.format(n="Despesas e Utilidades Prediais", c=cid))
                db.execute(child.format(c=cid))
            rows = db.execute(f"SELECT name, dre_group, \"POSITION\" FROM financial_categories WHERE company_id='{cid}' "
                              "ORDER BY name").fetchall()
        finally:
            db.close()
        self.assertEqual([("Aluguel", None, 10), ("Despesas e Utilidades Prediais", "operating", 10),
                          ("Fornecedores", "other", 5)], [tuple(r) for r in rows])


if __name__ == "__main__":
    unittest.main(verbosity=2)
