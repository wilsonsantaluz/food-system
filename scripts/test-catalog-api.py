"""Phase 3.1-3.4 integration: RBAC, tenant isolation, catalog, menus, prices, floor and images.

Runs the real Indy server, AdminTool bootstrap and SQLite in a disposable directory.
All data is synthetic and public.
"""
import base64
import concurrent.futures
from contextlib import contextmanager
import importlib.util
from pathlib import Path
import sqlite3
import struct
import unittest
import uuid
import zlib

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)

MEMBER_PASSWORD = "RhemAliceFood public member fixture 2026!"


def png(width=2, height=3):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
    raw = b"".join(b"\x00" + b"\xff\x00\x00" * width for _ in range(height))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)) +
            chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))


class CatalogApiTests(unittest.TestCase):
    setUpClass = classmethod(security.SecurityApiTests.setUpClass.__func__)
    tearDownClass = classmethod(security.SecurityApiTests.tearDownClass.__func__)
    request = security.SecurityApiTests.request
    sign_in = security.SecurityApiTests.sign_in

    def setUp(self):
        self.token = self.sign_in()

    # ---------- helpers -------------------------------------------------
    def ok(self, method, path, body=None, token=None, status=200, headers=None):
        code, response_headers, row = self.request(method, path, body, token=token or self.token, headers=headers)
        self.assertEqual(status, code, (method, path, row))
        return row, response_headers

    def org(self):
        group, _ = self.ok("POST", "/v1/economic-groups", {"name": "Public group " + uuid.uuid4().hex[:6]}, status=201)
        company, _ = self.ok("POST", "/v1/companies", {"name": "Public company", "economic_group_id": group["id"]}, status=201)
        first, _ = self.ok("POST", "/v1/establishments", {"name": "Public unit A", "company_id": company["id"]}, status=201)
        second, _ = self.ok("POST", "/v1/establishments", {"name": "Public unit B", "company_id": company["id"]}, status=201)
        return company["id"], first["id"], second["id"]

    def catalog(self, company):
        base = "/v1/companies/" + company
        category, _ = self.ok("POST", base + "/categories", {"name": "Bebidas"}, status=201)
        unit, _ = self.ok("POST", base + "/units", {"code": "UN", "description": "Unidade"}, status=201)
        product, _ = self.ok("POST", base + "/products", {"code": "SUCO-1", "description": "Suco de laranja",
                                                          "category_id": category["id"], "unit_id": unit["id"]}, status=201)
        return category, unit, product

    def member(self, role_body, establishment=None):
        login = "public.member." + uuid.uuid4().hex[:8]
        user, _ = self.ok("POST", "/v1/users", {"login": login, "display_name": "Public member", "password": MEMBER_PASSWORD}, status=201)
        role, _ = self.ok("POST", "/v1/roles", role_body, status=201)
        body = {"user_id": user["id"], "role_id": role["id"]}
        if establishment:
            body["establishment_id"] = establishment
        self.ok("POST", "/v1/role-bindings", body, status=201)
        status, _, session = self.request("POST", "/v1/sessions", {"login": login, "password": MEMBER_PASSWORD})
        self.assertEqual(201, status)
        return user, role, session["token"]

    @contextmanager
    def database(self):
        connection = sqlite3.connect(Path(self.directory.name) / "rhemalice-food.sqlite3")
        try:
            yield connection
            connection.commit()
        finally:
            connection.close()

    # ---------- 3.1 access ----------------------------------------------
    def test_admin_contexts_and_permission_catalog(self):
        company, first, _ = self.org()
        contexts, _ = self.ok("GET", "/v1/me/contexts")
        self.assertTrue(contexts["installation"])
        self.assertIn("catalog.write", contexts["permissions"])
        self.assertIn(company, [c["id"] for c in contexts["companies"]])
        permissions, _ = self.ok("GET", "/v1/permissions")
        codes = {p["code"]: p["scope_kind"] for p in permissions["data"]}
        self.assertEqual("company", codes["catalog.write"])
        self.assertEqual("installation", codes["users.write"])

    def test_user_validation_and_duplicates(self):
        login = "public.dup." + uuid.uuid4().hex[:6]
        self.ok("POST", "/v1/users", {"login": login, "display_name": "Dup", "password": MEMBER_PASSWORD}, status=201)
        self.ok("POST", "/v1/users", {"login": login.upper(), "display_name": "Dup", "password": MEMBER_PASSWORD}, status=409)
        self.ok("POST", "/v1/users", {"login": "public.weak", "display_name": "Weak", "password": "short"}, status=422)
        self.ok("POST", "/v1/users", {"login": "x", "display_name": "Bad", "password": MEMBER_PASSWORD}, status=422)

    def test_role_scope_rules(self):
        company, _, _ = self.org()
        self.ok("POST", "/v1/roles", {"name": "Public bad", "scope_kind": "company", "company_id": company,
                                      "permissions": ["users.write"]}, status=422)
        self.ok("POST", "/v1/roles", {"name": "Public bad 2", "scope_kind": "establishment", "company_id": company,
                                      "permissions": ["catalog.write"]}, status=422)
        self.ok("POST", "/v1/roles", {"name": "Public bad 3", "scope_kind": "company", "company_id": company,
                                      "permissions": ["no.such"]}, status=422)
        role, headers = self.ok("POST", "/v1/roles", {"name": "Gerente público", "scope_kind": "company",
                                                      "company_id": company, "permissions": ["catalog.read"]}, status=201)
        updated, _ = self.ok("PUT", "/v1/roles/" + role["id"], {"name": "Gerente público", "active": True,
                             "permissions": ["catalog.read", "catalog.write"]}, headers={"If-Match": headers["ETag"]})
        self.assertEqual(["catalog.read", "catalog.write"], updated["permissions"])
        with self.database() as db:
            protected = db.execute("SELECT installation_role_id FROM bootstrap_state").fetchone()[0]
        self.ok("PUT", "/v1/roles/" + protected, {"name": "x", "active": False, "permissions": []},
                headers={"If-Match": '"1"'}, status=422)

    def test_company_member_is_isolated_and_read_only(self):
        company, first, _ = self.org()
        other, _, _ = self.org()
        self.catalog(company)
        other_category, _, other_product = self.catalog(other)
        _, _, member = self.member({"name": "Leitura " + uuid.uuid4().hex[:4], "scope_kind": "company",
                                    "company_id": company, "permissions": ["catalog.read"]})
        rows, _ = self.ok("GET", "/v1/companies/%s/products" % company, token=member)
        self.assertEqual(1, rows["meta"]["total"])
        self.ok("POST", "/v1/companies/%s/categories" % company, {"name": "Negado"}, token=member, status=403)
        self.ok("GET", "/v1/companies/%s/products" % other, token=member, status=403)
        # Tampered ID: a product of another company through an authorized route is not found.
        self.ok("GET", "/v1/companies/%s/products/%s" % (company, other_product["id"]), token=member, status=404)
        self.ok("GET", "/v1/users", token=member, status=403)
        self.ok("GET", "/v1/establishments/%s/tables" % first, token=member, status=403)
        contexts, _ = self.ok("GET", "/v1/me/contexts", token=member)
        self.assertFalse(contexts["installation"])
        self.assertEqual([company], [c["id"] for c in contexts["companies"]])
        with self.database() as db:
            denied = db.execute("SELECT count(*) FROM audit_events WHERE outcome='denied' AND action LIKE 'authorization.%'").fetchone()[0]
        self.assertGreater(denied, 0)

    def test_establishment_member_limited_to_branch(self):
        company, first, second = self.org()
        self.catalog(company)
        _, _, member = self.member({"name": "Garçom " + uuid.uuid4().hex[:4], "scope_kind": "establishment",
                                    "company_id": company, "permissions": ["floor.read", "floor.write", "catalog.read"]},
                                   establishment=first)
        room, _ = self.ok("POST", "/v1/establishments/%s/rooms" % first, {"name": "Salão"}, token=member, status=201)
        self.ok("GET", "/v1/establishments/%s/rooms" % second, token=member, status=403)
        # Branch users may read (never write) the company catalog.
        self.ok("GET", "/v1/companies/%s/products" % company, token=member)
        self.ok("POST", "/v1/companies/%s/units" % company, {"code": "KG", "description": "Quilo"}, token=member, status=403)
        # Inactive establishment blocks branch access immediately.
        _, headers, unit = self.request("GET", "/v1/establishments/" + first, token=self.token)
        self.ok("PUT", "/v1/establishments/" + first, {"name": unit["name"], "cnpj": None, "active": False},
                headers={"If-Match": headers["ETag"]})
        self.ok("GET", "/v1/establishments/%s/rooms" % first, token=member, status=403)
        self.assertTrue(room["id"])

    def test_deactivation_and_password_reset_revoke_sessions(self):
        company, _, _ = self.org()
        user, _, member = self.member({"name": "Caixa " + uuid.uuid4().hex[:4], "scope_kind": "company",
                                       "company_id": company, "permissions": ["catalog.read"]})
        self.ok("PUT", "/v1/users/%s/password" % user["id"], {"password": "Another public member password 1"}, status=204)
        self.ok("GET", "/v1/me/contexts", token=member, status=401)
        status, _, session = self.request("POST", "/v1/sessions", {"login": user["login"], "password": "Another public member password 1"})
        self.assertEqual(201, status)
        current, headers = self.ok("GET", "/v1/users/" + user["id"])
        self.ok("PUT", "/v1/users/" + user["id"], {"display_name": "Inativo", "active": False}, headers={"If-Match": headers["ETag"]})
        self.ok("GET", "/v1/me/contexts", token=session["token"], status=401)

    def test_self_protection(self):
        contexts, _ = self.ok("GET", "/v1/me/contexts")
        me, headers = self.ok("GET", "/v1/users/" + contexts["user_id"])
        self.ok("PUT", "/v1/users/" + me["id"], {"display_name": me["display_name"], "active": False},
                headers={"If-Match": headers["ETag"]}, status=422)
        bindings, _ = self.ok("GET", "/v1/users/%s/bindings" % me["id"])
        self.ok("DELETE", "/v1/role-bindings/" + bindings["data"][0]["id"], status=422)

    # ---------- 3.2 catalog ---------------------------------------------
    def test_catalog_rules_and_concurrency(self):
        company, _, _ = self.org()
        other, _, _ = self.org()
        category, unit, product = self.catalog(company)
        foreign_category, _, _ = self.catalog(other)
        base = "/v1/companies/" + company
        self.ok("POST", base + "/products", {"code": "suco-1", "description": "Duplicado", "category_id": category["id"],
                                             "unit_id": unit["id"]}, status=409)
        self.ok("POST", base + "/products", {"code": "X1", "description": "Outra empresa",
                                             "category_id": foreign_category["id"], "unit_id": unit["id"]}, status=422)
        self.ok("POST", base + "/products", {"code": "X2", "description": "Sem unidade", "category_id": category["id"]}, status=422)
        self.ok("POST", base + "/products", {"code": "X3", "description": "Extra", "category_id": category["id"],
                                             "unit_id": unit["id"], "price": 10}, status=422)
        path = base + "/categories/" + category["id"]
        self.ok("PUT", path, {"name": "Bebidas", "position": 1, "active": False}, status=428)
        self.ok("PUT", path, {"name": "Bebidas", "position": 1, "active": False}, headers={"If-Match": '"1"'})
        self.ok("PUT", path, {"name": "Bebidas", "position": 1, "active": True}, headers={"If-Match": '"1"'}, status=412)
        # New links to an inactive category are rejected.
        self.ok("POST", base + "/products", {"code": "X4", "description": "Inativa", "category_id": category["id"],
                                             "unit_id": unit["id"]}, status=422)
        filtered, _ = self.ok("GET", base + "/products?category_id=" + category["id"] + "&q=laranja")
        self.assertEqual(1, filtered["meta"]["total"])
        summary, _ = self.ok("GET", base + "/catalog-summary")
        self.assertEqual(1, summary["products"])
        self.ok("GET", "/v1/companies/%s/products/%s" % (other, product["id"]), status=404)
        with self.database() as db:
            self.assertGreater(db.execute("SELECT count(*) FROM audit_events WHERE action='products.create' "
                                          "AND company_id=? AND outcome='success'", [company]).fetchone()[0], 0)

    def test_product_images(self):
        company, _, _ = self.org()
        _, _, product = self.catalog(company)
        path = "/v1/companies/%s/products/%s/images" % (company, product["id"])
        content = png()
        image, headers = self.ok("POST", path, {"media_type": "image/png", "data_base64": base64.b64encode(content).decode()}, status=201)
        self.assertEqual((2, 3), (image["width"], image["height"]))
        self.ok("POST", path, {"media_type": "image/jpeg", "data_base64": base64.b64encode(content).decode()}, status=422)
        self.ok("POST", path, {"media_type": "image/png", "data_base64": base64.b64encode(b"<svg>not an image</svg>").decode()}, status=422)
        self.ok("POST", path, {"media_type": "image/png", "data_base64": "***"}, status=422)
        self.ok("POST", path, {"media_type": "image/png", "data_base64": base64.b64encode(content).decode(), "name": "../x"}, status=400)
        listing, _ = self.ok("GET", path)
        self.assertEqual(1, listing["meta"]["total"])
        content_path = "/v1/companies/%s/product-images/%s/content" % (company, image["id"])
        request = security.urllib.request.Request(self.url + content_path, headers={"Authorization": "Bearer " + self.token})
        with self.opener.open(request, timeout=8) as response:
            self.assertEqual("image/png", response.headers["Content-Type"])
            self.assertEqual(content, response.read())
        other, _, _ = self.org()
        self.ok("DELETE", "/v1/companies/%s/product-images/%s" % (other, image["id"]), status=404)
        self.ok("DELETE", "/v1/companies/%s/product-images/%s" % (company, image["id"]), status=204)
        self.ok("GET", "/v1/companies/%s/product-images/%s/content" % (company, image["id"]), status=404)
        stored = Path(self.directory.name) / "images" / (image["id"] + ".bin")
        self.assertFalse(stored.exists())

    # ---------- 3.3 menus and prices ------------------------------------
    def test_prices_menu_view_and_availability(self):
        company, first, second = self.org()
        _, _, product = self.catalog(company)
        base = "/v1/establishments/" + first
        price = {"product_id": product["id"], "channel": "salon", "valid_from": "2026-01-01T00:00:00Z",
                 "valid_until": "2026-07-01T00:00:00Z", "amount_cents": 1250}
        self.ok("POST", base + "/prices", price, status=201)
        self.ok("POST", base + "/prices", dict(price, valid_from="2026-06-30T23:59:59Z", valid_until=None), status=409)
        self.ok("POST", base + "/prices", dict(price, valid_from="2026-07-01T00:00:00Z", valid_until=None, amount_cents=1390), status=201)
        self.ok("POST", base + "/prices", dict(price, channel="delivery", amount_cents=12.5), status=422)
        self.ok("POST", base + "/prices", dict(price, channel="delivery", amount_cents=-1), status=422)
        self.ok("POST", base + "/prices", dict(price, channel="delivery", valid_until="2025-01-01T00:00:00Z"), status=422)
        # Same window in another establishment is independent.
        self.ok("POST", "/v1/establishments/%s/prices" % second, price, status=201)
        menu, _ = self.ok("POST", base + "/menus", {"name": "Salão", "channel": "salon"}, status=201)
        self.ok("POST", base + "/menu-items", {"menu_id": menu["id"], "product_id": product["id"], "position": 1}, status=201)
        self.ok("POST", base + "/menu-items", {"menu_id": menu["id"], "product_id": product["id"]}, status=409)
        other_menu, _ = self.ok("POST", "/v1/establishments/%s/menus" % second, {"name": "B", "channel": "salon"}, status=201)
        self.ok("POST", base + "/menu-items", {"menu_id": other_menu["id"], "product_id": product["id"]}, status=422)
        view, _ = self.ok("GET", base + "/menu-view?channel=salon&at=2026-03-01T12:00:00Z")
        self.assertEqual(1250, view["items"][0]["amount_cents"])
        view, _ = self.ok("GET", base + "/menu-view?channel=salon&at=2026-07-01T00:00:00Z")
        self.assertEqual(1390, view["items"][0]["amount_cents"])
        view, _ = self.ok("GET", base + "/menu-view?channel=salon&at=2025-12-31T23:59:59Z")
        self.assertIsNone(view["items"][0]["amount_cents"])  # no fallback price
        self.ok("POST", base + "/product-availability", {"product_id": product["id"], "available": False}, status=201)
        view, _ = self.ok("GET", base + "/menu-view?channel=salon&at=2026-03-01T12:00:00Z")
        self.assertEqual([], view["items"])
        self.ok("GET", base + "/menu-view?channel=pickup", status=422)

    # ---------- 3.4 floor -----------------------------------------------
    def test_rooms_and_tables(self):
        company, first, second = self.org()
        base = "/v1/establishments/" + first
        hall, _ = self.ok("POST", base + "/rooms", {"name": "Salão", "position": 1}, status=201)
        terrace, _ = self.ok("POST", base + "/rooms", {"name": "Varanda", "position": 2}, status=201)
        self.ok("POST", base + "/tables", {"room_id": hall["id"], "identification": "M01", "capacity": 4}, status=201)
        self.ok("POST", base + "/tables", {"room_id": hall["id"], "identification": "m01"}, status=409)
        self.ok("POST", base + "/tables", {"room_id": terrace["id"], "identification": "M01"}, status=201)
        self.ok("POST", base + "/tables", {"room_id": hall["id"], "identification": "M02", "capacity": 0}, status=422)
        self.ok("POST", base + "/tables", {"room_id": hall["id"], "identification": "M03", "status": "occupied"}, status=422)
        foreign, _ = self.ok("POST", "/v1/establishments/%s/rooms" % second, {"name": "Outro"}, status=201)
        self.ok("POST", base + "/tables", {"room_id": foreign["id"], "identification": "M09"}, status=422)
        tables, _ = self.ok("GET", base + "/tables?room_id=" + hall["id"])
        self.assertEqual(1, tables["meta"]["total"])
        self.assertIsNone(self.ok("POST", base + "/tables", {"room_id": hall["id"], "identification": "M04"}, status=201)[0]["capacity"])
        self.ok("GET", "/v1/establishments/%s/tables" % str(uuid.uuid4()), status=404)


    # ---------- concurrency regressions -----------------------------------
    def test_parallel_requests_keep_session_valid(self):
        # Regression: SQLite shared cache returned SQLITE_LOCKED (500) and the session clock
        # was read before the writer lock, revoking valid sessions under parallel use.
        company, first, _ = self.org()
        paths = ["/v1/me/contexts", "/v1/economic-groups", "/v1/companies/%s/products" % company,
                 "/v1/companies/%s/catalog-summary" % company, "/v1/establishments/%s/tables" % first,
                 "/v1/roles", "/v1/permissions"] * 6
        with concurrent.futures.ThreadPoolExecutor(8) as pool:
            statuses = list(pool.map(lambda path: self.request("GET", path, token=self.token)[0], paths))
        self.assertEqual([200] * len(paths), statuses)
        self.ok("GET", "/v1/me/contexts")

if __name__ == "__main__":
    unittest.main(verbosity=2)
