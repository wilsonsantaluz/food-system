"""Parâmetros fiscais da filial (NFC-e) e dados fiscais do produto, contra a API real.

O certificado A1 de teste é autoassinado, gerado na hora pelo Windows (New-SelfSignedCertificate)
com o padrão ICP-Brasil "NOME:CNPJ" no CN, e removido do repositório do usuário em seguida.
"""
import base64
import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest
import uuid

import fbdb

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)

CNPJ = "11222333000181"
OTHER_CNPJ = "11444777000161"


def cnpj_from(base12):
    digits = [int(c) for c in base12]
    for weights in ([5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2], [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]):
        rest = sum(d * w for d, w in zip(digits, weights)) % 11
        digits.append(0 if rest < 2 else 11 - rest)
    return "".join(map(str, digits))


def make_pfx(cnpj, password):
    target = Path(tempfile.mkdtemp(prefix="RhemAliceFood.Pfx.")) / "a1.pfx"
    script = (
        f"$c = New-SelfSignedCertificate -Subject 'CN=RHEMALICE TESTE:{cnpj}' -CertStoreLocation Cert:\\CurrentUser\\My "
        f"-KeyExportPolicy Exportable -NotAfter (Get-Date).AddYears(1); "
        f"Export-PfxCertificate -Cert $c -FilePath '{target}' "
        f"-Password (ConvertTo-SecureString -String '{password}' -Force -AsPlainText) | Out-Null; "
        f"Remove-Item $c.PSPath")
    subprocess.run(["powershell", "-NoProfile", "-Command", script], check=True, capture_output=True, timeout=60)
    data = target.read_bytes()
    target.unlink()
    return base64.b64encode(data).decode("ascii")


class FiscalApiTests(unittest.TestCase):
    setUpClass = classmethod(security.SecurityApiTests.setUpClass.__func__)
    tearDownClass = classmethod(security.SecurityApiTests.tearDownClass.__func__)
    request = security.SecurityApiTests.request
    sign_in = security.SecurityApiTests.sign_in

    def setUp(self):
        self.token = self.sign_in()

    def ok(self, method, path, body=None, status=200, headers=None):
        code, response_headers, payload = self.request(method, path, body, token=self.token, headers=headers)
        self.assertEqual(status, code, (method, path, payload))
        return response_headers, payload

    def establishment(self, cnpj):
        group = self.ok("POST", "/v1/economic-groups", {"name": "Fiscal " + uuid.uuid4().hex[:6]}, status=201)[1]
        company = self.ok("POST", "/v1/companies", {"name": "Empresa fiscal", "economic_group_id": group["id"]},
                          status=201)[1]
        body = {"name": "Filial fiscal", "company_id": company["id"]}
        if cnpj:
            body["cnpj"] = cnpj
        unit = self.ok("POST", "/v1/establishments", body, status=201)[1]
        return company["id"], unit["id"]

    def full(self, **changes):
        body = {"legal_name": "RHEMALICE TESTE LTDA", "trade_name": "Rhem Teste", "state_registration": "123456789",
                "tax_regime": 1, "zip_code": "01001000", "street": "Praca da Se", "street_number": "100",
                "district": "Se", "city": "Sao Paulo", "city_code": "3550308", "state": "SP",
                "environment": "homologation", "nfce_enabled": False, "nfce_series": 1, "nfce_next_number": 1,
                "csc_id": "1"}
        body.update(changes)
        return body

    def test_settings_lifecycle_secrets_and_nfce_requirements(self):
        _, unit = self.establishment(CNPJ)
        path = f"/v1/establishments/{unit}/fiscal-settings"
        self.ok("GET", path, status=404)
        headers, created = self.ok("PUT", path, {"environment": "homologation", "nfce_enabled": False})
        self.assertEqual('"1"', headers["ETag"])
        self.assertIsNone(created["certificate"])
        self.assertFalse(created["csc_configured"])
        self.ok("PUT", path, self.full(), status=428)
        _, failed = self.ok("PUT", path, self.full(nfce_enabled=True), status=422, headers={"If-Match": '"1"'})
        self.assertEqual("fiscal_required:csc_token", failed["error"])
        token = "ABCDEF0123456789ABCDEF0123456789"
        headers, saved = self.ok("PUT", path, self.full(csc_token=token), headers={"If-Match": '"1"'})
        self.assertTrue(saved["csc_configured"])
        self.assertNotIn("csc_token", saved)
        self.assertEqual('"2"', headers["ETag"])

        password = "Fixture A1 " + uuid.uuid4().hex[:6]
        _, wrong = self.ok("PUT", path + "/certificate", {"pfx_base64": make_pfx(CNPJ, password),
                                                           "password": "wrong"}, status=422)
        self.assertEqual("invalid_certificate_password", wrong["error"])
        _, other = self.ok("PUT", path + "/certificate", {"pfx_base64": make_pfx(OTHER_CNPJ, password),
                                                           "password": password}, status=422)
        self.assertEqual("certificate_document_mismatch", other["error"])
        headers, with_certificate = self.ok("PUT", path + "/certificate",
                                            {"pfx_base64": make_pfx(CNPJ, password), "password": password})
        self.assertEqual(CNPJ, with_certificate["certificate"]["document"])
        self.assertIn(CNPJ, with_certificate["certificate"]["subject"])
        self.assertGreater(with_certificate["certificate"]["expires_at"], "2026")
        _, enabled = self.ok("PUT", path, self.full(nfce_enabled=True), headers={"If-Match": headers["ETag"]})
        self.assertTrue(enabled["nfce_enabled"])
        self.assertEqual(enabled, self.ok("GET", path)[1])

        with fbdb.connect(Path(self.directory.name)) as db:
            sizes = db.execute("SELECT OCTET_LENGTH(csc_token), OCTET_LENGTH(certificate), "
                               "OCTET_LENGTH(certificate_password) FROM establishment_fiscal "
                               "WHERE establishment_id=?", [unit]).fetchone()
            # DPAPI acrescenta cabeçalho e MAC: o blob é maior que o segredo e diferente dele.
            self.assertGreater(sizes[0], len(token) + 100)
            self.assertGreater(sizes[2], len(password) + 100)
            plain = db.execute("SELECT COUNT(*) FROM establishment_fiscal WHERE establishment_id=? AND "
                               "POSITION(CAST(? AS VARCHAR(64) CHARACTER SET OCTETS) IN csc_token) > 0",
                               [unit, token]).fetchone()[0]
            self.assertEqual(0, plain)
            audited = db.execute("SELECT COUNT(*) FROM audit_events WHERE action IN "
                                 "('fiscal.settings.save','fiscal.certificate.save')").fetchone()[0]
            self.assertGreaterEqual(audited, 3)

    def test_service_status_requires_certificate_and_hides_provider_errors(self):
        cnpj = cnpj_from("987654320001")
        _, unit = self.establishment(cnpj)
        path = f"/v1/establishments/{unit}/fiscal-settings"
        status = f"/v1/establishments/{unit}/fiscal/status"
        self.ok("GET", status, status=404)
        self.ok("PUT", path, self.full())
        self.assertEqual("fiscal_required:certificate", self.ok("GET", status, status=422)[1]["error"])
        password = "Fixture A1 " + uuid.uuid4().hex[:6]
        self.ok("PUT", path + "/certificate", {"pfx_base64": make_pfx(cnpj, password), "password": password})
        # Certificado autoassinado: a SEFAZ (ou a falta de rede) recusa; a API responde 502 sem detalhes.
        _, failed = self.ok("GET", status, status=502)
        self.assertEqual("fiscal_provider_unavailable", failed["error"])
        self.assertEqual({"error", "request_id"}, set(failed))
        logs = "".join(p.read_text(encoding="utf-8", errors="replace")
                       for p in Path(self.directory.name).rglob("*.log"))
        detail = [line for line in logs.splitlines() if failed["request_id"] in line and "fiscal_provider" in line]
        self.assertEqual(1, len(detail), "detalhe do provider deve ir para o log do servidor")
        self.assertNotIn(password, logs)
        print("\n    log:", detail[0][:300])

    def test_settings_validation(self):
        _, unit = self.establishment(None)
        path = f"/v1/establishments/{unit}/fiscal-settings"
        self.assertEqual("invalid_field:state", self.ok("PUT", path, self.full(state="XX"), status=422)[1]["error"])
        self.assertEqual("invalid_field:city_code",
                         self.ok("PUT", path, self.full(city_code="123"), status=422)[1]["error"])
        self.ok("PUT", path, self.full(environment="sandbox"), status=422)
        self.ok("PUT", path, self.full(unknown=1), status=400)
        self.ok("GET", f"/v1/establishments/{uuid.uuid4()}/fiscal-settings", status=404)

    def test_product_fiscal_data(self):
        company, _ = self.establishment(None)
        base = f"/v1/companies/{company}"
        category = self.ok("POST", base + "/categories", {"name": "Pizzas"}, status=201)[1]
        unit = self.ok("POST", base + "/units", {"code": "UN", "description": "Unidade"}, status=201)[1]
        product = self.ok("POST", base + "/products", {"code": "P1", "description": "Calabresa",
                                                        "category_id": category["id"], "unit_id": unit["id"]},
                          status=201)[1]
        body = {"product_id": product["id"], "ncm": "19059090", "cfop": "5102", "origin": "0", "icms_cst": "102",
                "pis_cst": "49", "cofins_cst": "49"}
        created = self.ok("POST", base + "/product-fiscal", body, status=201)[1]
        self.assertFalse(created["service_fee_exempt"])
        self.assertIsNone(created["cest"])
        self.assertEqual("invalid_field:ncm",
                         self.ok("POST", base + "/product-fiscal", dict(body, ncm="1905"), status=422)[1]["error"])
        self.ok("POST", base + "/product-fiscal", body, status=409)
        listed = self.ok("GET", base + "/product-fiscal?product_id=" + product["id"])[1]
        self.assertEqual(1, listed["meta"]["total"])
        # Perfis tributários: um padrão por empresa; o produto pode ter só o perfil (sem NCM/CFOP).
        food = self.ok("POST", base + "/tax-profiles", {"name": "Alimentação - Simples", "ncm": "21069090",
                                                        "cfop": "5102", "icms_cst": "102", "is_default": True},
                       status=201)[1]
        self.assertEqual(0, food["icms_rate_bps"])
        self.ok("POST", base + "/tax-profiles", {"name": "Outro padrão", "cfop": "5102", "icms_cst": "102",
                                                 "is_default": True}, status=409)
        self.ok("POST", base + "/tax-profiles", {"name": "Inválido", "cfop": "5102", "icms_cst": "101"}, status=422)
        drinks = self.ok("POST", base + "/tax-profiles", {"name": "Bebidas ST", "cfop": "5405", "icms_cst": "500"},
                         status=201)[1]
        other = self.ok("POST", base + "/products", {"code": "P2", "description": "Refrigerante",
                                                      "category_id": category["id"], "unit_id": unit["id"]},
                        status=201)[1]
        only_profile = self.ok("POST", base + "/product-fiscal", {"product_id": other["id"],
                                                                  "tax_profile_id": drinks["id"]}, status=201)[1]
        self.assertIsNone(only_profile["ncm"])
        self.assertEqual(drinks["id"], only_profile["tax_profile_id"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
