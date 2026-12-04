"""Offline consistency checks for the versioned OpenAPI contract (stdlib only)."""
import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parent.parent
SPEC = json.loads((ROOT / "docs/openapi.json").read_text(encoding="utf-8"))
METHODS = {"get", "post", "put", "patch", "delete", "head", "options"}


class ContractTests(unittest.TestCase):
    def test_local_references_resolve(self):
        def walk(value):
            if isinstance(value, dict):
                if "$ref" in value:
                    reference = value["$ref"]
                    self.assertTrue(reference.startswith("#/"))
                    current = SPEC
                    for part in reference[2:].split("/"):
                        current = current[part.replace("~1", "/").replace("~0", "~")]
                for child in value.values():
                    walk(child)
            elif isinstance(value, list):
                for child in value:
                    walk(child)
        walk(SPEC)

    def test_implemented_operations_match_current_increment(self):
        implemented = []
        for path, item in SPEC["paths"].items():
            for method, operation in item.items():
                if method in METHODS and operation["x-implementation-status"] == "implemented":
                    implemented.append((method, path))
        core = {("get", "/health"), ("post", "/v1/sessions"), ("get", "/v1/sessions/current"),
                ("delete", "/v1/sessions/current"), ("get", "/v1/me/contexts"),
                ("post", "/v1/companies/{company_id}/products"), ("get", "/v1/establishments/{establishment_id}/menu-view")}
        self.assertTrue(core <= set(implemented), core - set(implemented))
        for path, item in SPEC["paths"].items():
            for method, operation in item.items():
                if method in METHODS:
                    self.assertIn(operation["x-implementation-status"], {"implemented", "planned"}, (method, path))

    def test_operational_operations_are_documented(self):
        implemented = {(method, path) for path, item in SPEC["paths"].items()
                       for method, operation in item.items()
                       if method in METHODS and operation["x-implementation-status"] == "implemented"}
        required = {
            ("get", "/v1/establishments/{establishment_id}/orders"),
            ("post", "/v1/establishments/{establishment_id}/orders"),
            ("post", "/v1/establishments/{establishment_id}/orders/{order_id}/payments"),
            ("post", "/v1/establishments/{establishment_id}/orders/{order_id}/close"),
            ("get", "/v1/establishments/{establishment_id}/cash-sessions/current"),
            ("post", "/v1/establishments/{establishment_id}/cash-sessions"),
            ("get", "/v1/establishments/{establishment_id}/service-requests"),
            ("get", "/v1/establishments/{establishment_id}/print-jobs"),
            ("get", "/v1/establishments/{establishment_id}/fiscal-settings"),
            ("post", "/v1/establishments/{establishment_id}/orders/{order_id}/nfce"),
            ("get", "/v1/establishments/{establishment_id}/production/board"),
            ("post", "/v1/establishments/{establishment_id}/production/items/{item_id}/start"),
            ("post", "/v1/establishments/{establishment_id}/production/items/{item_id}/deliver"),
            ("post", "/v1/establishments/{establishment_id}/orders/{order_id}/items/{item_id}/quantity"),
            ("get", "/v1/establishments/{establishment_id}/salon/board"),
            ("get", "/v1/establishments/{establishment_id}/orders/{order_id}/timeline"),
            ("post", "/v1/establishments/{establishment_id}/orders/{order_id}/production-pending/{item_id}/resolve"),
            ("get", "/v1/establishments/{establishment_id}/public-panel/settings"),
            ("put", "/v1/establishments/{establishment_id}/public-panel/settings"),
            ("post", "/v1/establishments/{establishment_id}/orders/{order_id}/tracking-token"),
            ("post", "/v1/establishments/{establishment_id}/orders/{order_id}/tracking-receipt"),
            ("post", "/v1/public/panel/pairing"),
            ("get", "/v1/public/panel"),
            ("post", "/v1/public/tracking/session"),
            ("get", "/v1/public/tracking"),
        }
        self.assertTrue(required <= implemented, sorted(required - implemented))
        payment = SPEC["paths"]["/v1/establishments/{establishment_id}/orders/{order_id}/payments"]["post"]
        self.assertIn("idempotency_key", payment["x-idempotency"])
        close = SPEC["paths"]["/v1/establishments/{establishment_id}/orders/{order_id}/close"]["post"]
        self.assertEqual("orders.close", close["x-permission"])
        self.assertTrue(any(parameter["name"] == "If-Match" for parameter in close["parameters"]))
        start = SPEC["paths"]["/v1/establishments/{establishment_id}/production/items/{item_id}/start"]["post"]
        self.assertEqual("production.start", start["x-permission"])
        self.assertTrue(any(parameter["name"] == "If-Match" for parameter in start["parameters"]))
        resolve = SPEC["paths"][
            "/v1/establishments/{establishment_id}/orders/{order_id}/production-pending/{item_id}/resolve"]["post"]
        self.assertEqual("orders.cancel_item", resolve["x-permission"])
        self.assertTrue(any(parameter["name"] == "If-Match" for parameter in resolve["parameters"]))
        panel = SPEC["paths"]["/v1/establishments/{establishment_id}/public-panel/settings"]["put"]
        self.assertEqual("terminals.write", panel["x-permission"])
        self.assertTrue(any(parameter["name"] == "If-Match" for parameter in panel["parameters"]))
        issue = SPEC["paths"][
            "/v1/establishments/{establishment_id}/orders/{order_id}/tracking-token"]["post"]
        self.assertEqual("tracking.issue", issue["x-permission"])
        revoke = SPEC["paths"][
            "/v1/establishments/{establishment_id}/orders/{order_id}/tracking-token"]["delete"]
        self.assertEqual("tracking.revoke", revoke["x-permission"])
        receipt = SPEC["paths"][
            "/v1/establishments/{establishment_id}/orders/{order_id}/tracking-receipt"]["post"]
        self.assertEqual("print_jobs.write", receipt["x-permission"])
        self.assertEqual(["tracking.issue"], receipt["x-additional-permissions"])
        self.assertIn("base_url", receipt["requestBody"]["content"]["application/json"]["schema"]["properties"])

    def test_business_operations_require_authentication_and_permission(self):
        for path, item in SPEC["paths"].items():
            if path == "/health" or path.startswith("/v1/sessions") or path.startswith("/v1/public/"):
                continue
            for method, operation in item.items():
                if method not in METHODS:
                    continue
                with self.subTest(path=path, method=method):
                    security = operation.get("security", SPEC["security"])
                    self.assertTrue(security)
                    self.assertTrue(all(requirement for requirement in security))
                    self.assertIn("x-permission", operation)
                    if method in {"post", "put", "patch", "delete"}:
                        for requirement in security:
                            if "BrowserSession" in requirement:
                                self.assertIn("CsrfToken", requirement)

    def test_updates_require_optimistic_precondition(self):
        for item in SPEC["paths"].values():
            if "put" in item:
                operation = item["put"]
                if operation.get("x-precondition", "").startswith("not-required:"):
                    continue  # exceção documentada com justificativa no próprio contrato
                matches = [p for p in operation["parameters"] if p["name"] == "If-Match"]
                self.assertEqual(1, len(matches))
                self.assertTrue(matches[0]["required"])
                self.assertIn("412", operation["responses"])
                self.assertIn("428", operation["responses"])

    def test_operation_ids_are_unique(self):
        identifiers = [operation["operationId"] for item in SPEC["paths"].values()
                       for method, operation in item.items() if method in METHODS]
        self.assertEqual(len(set(identifiers)), len(identifiers))

    def test_server_is_loopback(self):
        self.assertEqual("http://127.0.0.1:8090", SPEC["servers"][0]["url"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
