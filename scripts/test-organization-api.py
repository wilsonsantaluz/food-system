"""Authorized organization CRUD against the real API and disposable SQLite fixtures."""
from contextlib import contextmanager
from pathlib import Path
import fbdb
import time
import unittest
import uuid
import importlib.util

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)


class OrganizationApiTests(unittest.TestCase):
    setUpClass = classmethod(security.SecurityApiTests.setUpClass.__func__)
    tearDownClass = classmethod(security.SecurityApiTests.tearDownClass.__func__)
    request = security.SecurityApiTests.request
    sign_in = security.SecurityApiTests.sign_in

    def setUp(self):
        self.token = self.sign_in()

    @contextmanager
    def database(self):
        connection = fbdb.connect(Path(self.directory.name))
        try:
            yield connection
            connection.commit()
        finally:
            connection.close()

    def create(self, kind, **fields):
        fields.setdefault("name", "Public fixture " + uuid.uuid4().hex[:8])
        status, headers, row = self.request("POST", "/v1/" + kind, fields, token=self.token)
        self.assertEqual(201, status, row)
        self.assertEqual('"1"', headers["ETag"])
        self.assertEqual("/v1/" + kind + "/" + row["id"], headers["Location"])
        return row

    def company(self):
        group = self.create("economic-groups")
        return self.create("companies", economic_group_id=group["id"])

    def test_hierarchy_and_normalized_optional_cnpj(self):
        company = self.company()
        unit = self.create("establishments", company_id=company["id"], cnpj="12.ABC.345/01DE-35")
        self.assertEqual("12ABC34501DE35", unit["cnpj"])
        try:
            status, _, row = self.request("GET", "/v1/establishments/" + unit["id"], token=self.token)
            self.assertEqual(200, status)
            self.assertEqual(company["id"], row["company_id"])
            self.assertEqual(201, self.request("POST", "/v1/establishments",
                {"name": "Public unit without document", "company_id": company["id"]}, token=self.token)[0])
        finally:
            # Keep this globally unique public vector available to independent tests.
            with self.database() as db:
                db.execute("UPDATE establishments SET cnpj=NULL WHERE id=?", [unit["id"]])

    def test_version_preconditions_and_immutable_parent(self):
        group = self.create("economic-groups")
        path = "/v1/economic-groups/" + group["id"]
        body = {"name": "Public updated fixture", "active": False}
        self.assertEqual(428, self.request("PUT", path, body, token=self.token)[0])
        self.assertEqual(400, self.request("PUT", path, body, token=self.token, headers={"If-Match": "*"})[0])
        status, headers, row = self.request("PUT", path, body, token=self.token, headers={"If-Match": '"1"'})
        self.assertEqual(200, status, row)
        self.assertEqual('"2"', headers["ETag"])
        self.assertFalse(row["active"])
        self.assertEqual(412, self.request("PUT", path, body, token=self.token, headers={"If-Match": '"1"'})[0])
        company = self.create("companies", economic_group_id=group["id"])
        self.assertEqual(400, self.request("PUT", "/v1/companies/" + company["id"],
            {"name": "No transfer", "active": True, "economic_group_id": str(uuid.uuid4())},
            token=self.token, headers={"If-Match": '"1"'})[0])

    def test_pagination_parent_filter_and_literal_query(self):
        group = self.create("economic-groups")
        self.create("companies", name="Public filter Alpha", economic_group_id=group["id"])
        self.create("companies", name="Public filter Beta", economic_group_id=group["id"])
        path = "/v1/companies?economic_group_id=" + group["id"] + "&page_size=1"
        status, _, first = self.request("GET", path, token=self.token)
        self.assertEqual(200, status)
        self.assertEqual(2, first["meta"]["total"])
        second = self.request("GET", path + "&page=2", token=self.token)[2]
        self.assertNotEqual(first["data"][0]["id"], second["data"][0]["id"])
        filtered = self.request("GET", path + "&q=Alpha", token=self.token)[2]
        self.assertEqual(1, filtered["meta"]["total"])
        injected = self.request("GET", path + "&q=%27%20OR%201%3D1--", token=self.token)[2]
        self.assertEqual(0, injected["meta"]["total"])
        self.assertEqual(422, self.request("GET", "/v1/companies?page_size=101", token=self.token)[0])

    def test_duplicate_document_across_company_and_inactive(self):
        first_company, second_company = self.company(), self.company()
        unit = self.create("establishments", company_id=first_company["id"], cnpj="12ABC34501DE35")
        try:
            status, _, _ = self.request("PUT", "/v1/establishments/" + unit["id"],
                {"name": unit["name"], "cnpj": unit["cnpj"], "active": False},
                token=self.token, headers={"If-Match": '"1"'})
            self.assertEqual(200, status)
            status, _, _ = self.request("POST", "/v1/establishments",
                {"name": "Public duplicate", "company_id": second_company["id"], "cnpj": unit["cnpj"]}, token=self.token)
            self.assertEqual(409, status)
        finally:
            with self.database() as db:
                db.execute("UPDATE establishments SET cnpj=NULL WHERE id=?", [unit["id"]])

    def test_role_name_and_company_binding_do_not_grant_installation_access(self):
        company = self.company()
        user_id, role_id = str(uuid.uuid4()), str(uuid.uuid4())
        login = "fixture.member." + uuid.uuid4().hex[:8]
        with self.database() as db:
            db.execute("INSERT INTO users(id,login,display_name,password_hash,active,version,created_at,updated_at) "
                       "SELECT ?,?,'Public member fixture',password_hash,1,1,?,? FROM users WHERE login=?",
                       [user_id, login, int(time.time()), int(time.time()), security.LOGIN])
            db.execute("INSERT INTO roles(id,name,scope_kind,company_id) VALUES (?,'Administrador','company',?)", [role_id, company["id"]])
            db.execute("INSERT INTO role_permissions(role_id,permission_code) VALUES (?,'companies.read')", [role_id])
            db.execute("INSERT INTO role_bindings(id,user_id,role_id,scope_kind,company_id) VALUES (?,?,?,'company',?)",
                       [str(uuid.uuid4()), user_id, role_id, company["id"]])
        status, _, session = self.request("POST", "/v1/sessions", {"login": login, "password": security.PUBLIC_PASSWORD})
        self.assertEqual(201, status)
        status, _, _ = self.request("GET", "/v1/companies?company_id=" + company["id"], token=session["token"],
                                    headers={"X-Company-ID": company["id"]})
        self.assertEqual(403, status)
        with self.database() as db:
            self.assertGreater(db.execute("SELECT count(*) FROM audit_events WHERE actor_id=? AND outcome='denied'", [user_id]).fetchone()[0], 0)

    def test_permission_revocation_is_immediate_and_name_is_not_power(self):
        with self.database() as db:
            role = db.execute("SELECT installation_role_id FROM bootstrap_state").fetchone()[0]
            db.execute("UPDATE roles SET name='Public renamed role',active=0 WHERE id=?", [role])
        try:
            self.assertEqual(403, self.request("GET", "/v1/economic-groups", token=self.token)[0])
            self.assertEqual(200, self.request("GET", "/v1/sessions/current", token=self.token)[0])
        finally:
            with self.database() as db:
                db.execute("UPDATE roles SET active=1 WHERE id=?", [role])
        self.assertEqual(200, self.request("GET", "/v1/economic-groups", token=self.token)[0])

    def test_audit_failure_rolls_back_entity(self):
        with self.database() as db:
            count = db.execute("SELECT count(*) FROM economic_groups").fetchone()[0]
            db.execute("CREATE EXCEPTION public_fixture 'public fixture'")
            db.execute("CREATE TRIGGER public_fixture_audit_failure FOR audit_events ACTIVE BEFORE INSERT AS BEGIN "
                       "IF (NEW.action='groups.write.create') THEN EXCEPTION public_fixture; END")
        try:
            self.assertEqual(500, self.request("POST", "/v1/economic-groups", {"name": "Must roll back"}, token=self.token)[0])
            with self.database() as db:
                self.assertEqual(count, db.execute("SELECT count(*) FROM economic_groups").fetchone()[0])
        finally:
            with self.database() as db:
                db.execute("DROP TRIGGER public_fixture_audit_failure")
                db.execute("DROP EXCEPTION public_fixture")

    def test_invalid_parent_and_invalid_document_are_not_persisted(self):
        self.assertEqual(422, self.request("POST", "/v1/companies",
            {"name": "Orphan fixture", "economic_group_id": str(uuid.uuid4())}, token=self.token)[0])
        company = self.company()
        self.assertEqual(422, self.request("POST", "/v1/establishments",
            {"name": "Invalid document", "company_id": company["id"], "cnpj": "12ABC34501DE34"}, token=self.token)[0])


if __name__ == "__main__":
    unittest.main(verbosity=2)
