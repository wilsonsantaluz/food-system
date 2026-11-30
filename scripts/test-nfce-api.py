"""NFC-e (Fase 8) contra a API real com a SEFAZ simulada (RHEMALICE_FOOD_FISCAL_SIMULATOR=1).

A montagem, a assinatura e a validação do XML são reais (ACBr, certificado autoassinado gerado na
hora); só as respostas da SEFAZ vêm de <dados>/fiscal-simulator.txt. Cenários: autorizada (100),
rejeitada e retransmitida com o mesmo número, sem comunicação (contingência offline e depois
autorizada), duplicidade (consulta e adota o protocolo), denegada, cancelamento, consulta e
inutilização. Nunca usa o banco real nem a SEFAZ.
"""
import importlib.util
import os
from pathlib import Path
import random
import unittest
import uuid

os.environ["RHEMALICE_FOOD_FISCAL_SIMULATOR"] = "1"

_spec = importlib.util.spec_from_file_location("test_fiscal_api", Path(__file__).with_name("test-fiscal-api.py"))
fiscal_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(fiscal_api)


def make_legacy_pfx(cnpj, password):
    """Como fiscal_api.make_pfx, mas com chave num CSP clássico: o WinCrypt do ACBr assina com
    CryptoAPI (certificados A1 ICP-Brasil vêm assim); chave CNG dá erro 80090014."""
    import base64, subprocess, tempfile
    target = Path(tempfile.mkdtemp(prefix="RhemAliceFood.Pfx.")) / "a1.pfx"
    script = (
        f"$c = New-SelfSignedCertificate -Subject 'CN=RHEMALICE TESTE:{cnpj}' -CertStoreLocation Cert:\CurrentUser\My "
        f"-KeyExportPolicy Exportable -NotAfter (Get-Date).AddYears(1) -KeySpec KeyExchange "
        f"-Provider 'Microsoft Enhanced RSA and AES Cryptographic Provider'; "
        f"Export-PfxCertificate -Cert $c -FilePath '{target}' "
        f"-Password (ConvertTo-SecureString -String '{password}' -Force -AsPlainText) | Out-Null; "
        f"Remove-Item $c.PSPath")
    subprocess.run(["powershell", "-NoProfile", "-Command", script], check=True, capture_output=True, timeout=60)
    data = target.read_bytes()
    target.unlink()
    return base64.b64encode(data).decode("ascii")


class NfceApiTests(unittest.TestCase):
    setUpClass = classmethod(fiscal_api.FiscalApiTests.setUpClass.__func__)
    tearDownClass = classmethod(fiscal_api.FiscalApiTests.tearDownClass.__func__)
    request = fiscal_api.FiscalApiTests.request
    sign_in = fiscal_api.FiscalApiTests.sign_in
    setUp = fiscal_api.FiscalApiTests.setUp
    ok = fiscal_api.FiscalApiTests.ok
    full = fiscal_api.FiscalApiTests.full

    def scenarios(self, *lines):
        (Path(self.directory.name) / "fiscal-simulator.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")

    def fixture(self, nfce=True):
        suffix = uuid.uuid4().hex[:6]
        cnpj = fiscal_api.cnpj_from("".join(random.choice("0123456789") for _ in range(8)) + "0001")
        group = self.ok("POST", "/v1/economic-groups", {"name": "NFC-e " + suffix}, status=201)[1]
        company = self.ok("POST", "/v1/companies", {"name": "Empresa " + suffix, "economic_group_id": group["id"]},
                          status=201)[1]
        unit = self.ok("POST", "/v1/establishments", {"name": "Filial", "company_id": company["id"], "cnpj": cnpj},
                       status=201)[1]
        cbase, ebase = f"/v1/companies/{company['id']}", f"/v1/establishments/{unit['id']}"
        category = self.ok("POST", cbase + "/categories", {"name": "Pratos"}, status=201)[1]
        measure = self.ok("POST", cbase + "/units", {"code": "UN", "description": "Unidade"}, status=201)[1]
        self.ok("POST", cbase + "/tax-profiles", {"name": "Simples padrão", "ncm": "21069090", "cfop": "5102",
                                                   "origin": "0", "icms_cst": "102", "pis_cst": "49",
                                                   "cofins_cst": "49", "is_default": True}, status=201)
        menu = self.ok("POST", ebase + "/menus", {"name": "Salão", "channel": "salon"}, status=201)[1]
        products = {}
        for code, name, cents in [("P1", "Parmegiana", 4590), ("P2", "Refrigerante", 700)]:
            product = self.ok("POST", cbase + "/products", {"code": code, "description": name,
                                                             "category_id": category["id"],
                                                             "unit_id": measure["id"]}, status=201)[1]
            products[code] = product["id"]
            self.ok("POST", ebase + "/prices", {"product_id": product["id"], "channel": "salon",
                                                 "valid_from": "2020-01-01T00:00:00Z", "amount_cents": cents},
                    status=201)
            self.ok("POST", ebase + "/menu-items", {"menu_id": menu["id"], "product_id": product["id"]}, status=201)
        methods = self.ok("GET", cbase + "/payment-methods?page_size=100")[1]["data"]
        self.pm = {m["code"]: m["id"] for m in methods}
        path = ebase + "/fiscal-settings"
        self.ok("PUT", path, {"environment": "homologation", "nfce_enabled": False})
        headers, _ = self.ok("PUT", path, self.full(csc_token="ABCDEF0123456789ABCDEF0123456789"),
                             headers={"If-Match": '"1"'})
        password = "Fixture A1 " + uuid.uuid4().hex[:6]
        headers, _ = self.ok("PUT", path + "/certificate", {"pfx_base64": make_legacy_pfx(cnpj, password),
                                                            "password": password})
        if nfce:
            self.ok("PUT", path, self.full(nfce_enabled=True), headers={"If-Match": headers["ETag"]})
        self.ok("POST", ebase + "/cash-sessions", {"opening_cents": 0}, status=201)
        return dict(ebase=ebase, cbase=cbase, products=products, docs=ebase + "/fiscal/documents", cnpj=cnpj)

    def paid_order(self, f, discount=0):
        orders = f["ebase"] + "/orders"
        order = self.ok("POST", orders, {"channel": "counter"}, status=201)[1]
        path = orders + "/" + order["id"]
        self.ok("POST", path + "/items", {"product_id": f["products"]["P1"], "quantity": 2}, status=201)
        order = self.ok("POST", path + "/items", {"product_id": f["products"]["P2"]}, status=201)[1]
        body = {"discount_cents": discount, "discount_reason": "cortesia"} if discount else {}
        order = self.ok("POST", path + "/close", body, headers={"If-Match": '"%d"' % order["version"]})[1]
        order = self.ok("POST", path + "/payments", {"payment_method_id": self.pm["DIN"],
                                                     "amount_cents": order["total_cents"] + 1000,
                                                     "idempotency_key": uuid.uuid4().hex}, status=200)[1]
        self.assertEqual("paid", order["status"])
        return path, order

    def test_authorized_on_payment_with_danfe_and_cancel(self):
        f = self.fixture()
        self.scenarios("authorize")
        path, order = self.paid_order(f, discount=500)
        # O pagamento que quita emite a NFC-e na hora (gancho do pagamento).
        self.assertEqual("authorized", order["fiscal"]["status"])
        doc = self.ok("GET", f["docs"] + "/" + order["fiscal"]["document_id"])[1]
        self.assertEqual((100, 1, 1, "normal", "homologation"), (doc["status_code"], doc["number"], doc["series"],
                                                                 doc["emission_type"], doc["environment"]))
        self.assertEqual(44, len(doc["access_key"]))
        self.assertTrue(doc["access_key"].startswith("35"))
        self.assertIn(f["cnpj"], doc["access_key"])
        self.assertTrue(doc["protocol"])
        self.assertIn("qrcode", (doc["qr_code"] or "").lower() + (doc["consult_url"] or "").lower())
        self.assertEqual(order["total_cents"], doc["total_cents"])
        import urllib.request
        raw = urllib.request.Request(self.url + f["docs"] + "/" + doc["id"] + "/xml",
                                     headers={"Authorization": "Bearer " + self.token})
        with self.opener.open(raw, timeout=10) as response:
            xml = response.read().decode("utf-8")
        self.assertIn("<nfeProc", xml)
        self.assertIn("<Signature", xml)
        self.assertIn(doc["access_key"], xml)
        # Emitir de novo devolve a mesma nota (não reenvia nota que já tem protocolo).
        again = self.ok("POST", path + "/nfce", status=200)[1]
        self.assertEqual(doc["id"], again["id"])
        # DANFE NFC-e na fila de impressão.
        jobs = self.ok("GET", f["ebase"] + "/print-jobs?order_id=" + order["id"])[1]["data"]
        danfe = [j for j in jobs if j["kind"] == "fiscal"]
        self.assertEqual(1, len(danfe))
        for text in ["DANFE NFC-e", "SEM VALOR FISCAL", "Protocolo de autorização: " + doc["protocol"],
                     "[QR]", "Desconto R$", "Troco R$"]:
            self.assertIn(text, danfe[0]["content"])
        # Consulta: continua autorizada.
        consulted = self.ok("POST", f["docs"] + "/" + doc["id"] + "/consult")[1]
        self.assertEqual((100, "authorized"), (consulted["event"]["status_code"], consulted["status"]))
        # Cancelamento: justificativa de 15+ caracteres; evento 135.
        self.assertEqual("invalid_field:reason", self.ok("POST", f["docs"] + "/" + doc["id"] + "/cancel",
                                                         {"reason": "curto"}, status=422)[1]["error"])
        self.scenarios("reject:573:Duplicidade de evento")
        refused = self.ok("POST", f["docs"] + "/" + doc["id"] + "/cancel",
                          {"reason": "Cliente desistiu da compra"}, status=422)[1]
        self.assertTrue(refused["error"].startswith("fiscal_rejected:573"))
        cancelled = self.ok("POST", f["docs"] + "/" + doc["id"] + "/cancel",
                            {"reason": "Cliente desistiu da compra"})[1]
        self.assertEqual(("cancelled", 135), (cancelled["status"], cancelled["event"]["status_code"]))
        self.assertTrue(cancelled["cancel_protocol"])
        consulted = self.ok("POST", f["docs"] + "/" + doc["id"] + "/consult")[1]
        self.assertEqual((101, "cancelled"), (consulted["event"]["status_code"], consulted["status"]))
        self.assertEqual("document_not_authorized", self.ok("POST", f["docs"] + "/" + doc["id"] + "/cancel",
                                                            {"reason": "Cliente desistiu da compra"},
                                                            status=409)[1]["error"])

    def test_rejection_contingency_duplicate_and_denial(self):
        f = self.fixture()
        # Rejeição: fica "rejected" com código e motivo; retransmite com o mesmo número.
        self.scenarios("reject:778:Informado NCM inexistente")
        _, order = self.paid_order(f)
        doc = self.ok("GET", f["docs"] + "/" + order["fiscal"]["document_id"])[1]
        self.assertEqual(("rejected", 778), (doc["status"], doc["status_code"]))
        self.assertIn("NCM inexistente", doc["status_reason"])
        self.assertEqual([doc["id"]], [d["id"] for d in self.ok("GET", f["docs"] + "?status=rejected")[1]["data"]])
        self.scenarios("authorize")
        fixed = self.ok("POST", f["docs"] + "/" + doc["id"] + "/retransmit")[1]
        self.assertEqual(("authorized", doc["number"], 2), (fixed["status"], fixed["number"], fixed["attempts"]))
        self.assertEqual("document_not_retransmittable",
                         self.ok("POST", f["docs"] + "/" + doc["id"] + "/retransmit", status=409)[1]["error"])

        # Sem comunicação: contingência offline (tpEmis 9) com DANFE; depois, retransmissão em lote.
        self.scenarios("offline")
        _, order = self.paid_order(f)
        doc = self.ok("GET", f["docs"] + "/" + order["fiscal"]["document_id"])[1]
        self.assertEqual(("contingency", "offline_contingency", 2), (doc["status"], doc["emission_type"],
                                                                      doc["number"]))
        self.assertTrue(doc["contingency_at"])
        self.assertEqual("9", doc["access_key"][34])  # tpEmis na chave de acesso
        danfe = [j for j in self.ok("GET", f["ebase"] + "/print-jobs?order_id=" + order["id"])[1]["data"]
                 if j["kind"] == "fiscal"]
        self.assertIn("EMITIDA EM CONTINGÊNCIA", danfe[0]["content"])
        self.assertEqual([doc["id"]], [d["id"] for d in self.ok("GET", f["docs"] + "?status=open")[1]["data"]])
        self.scenarios("offline")
        summary = self.ok("POST", f["docs"] + "/retransmit-pending")[1]
        self.assertEqual({"processed": 1, "authorized": 0, "contingency": 1, "pending": 0, "rejected": 0}, summary)
        self.scenarios("authorize")
        summary = self.ok("POST", f["docs"] + "/retransmit-pending")[1]
        self.assertEqual(1, summary["authorized"])
        later = self.ok("GET", f["docs"] + "/" + doc["id"])[1]
        self.assertEqual(("authorized", doc["access_key"], "offline_contingency"),
                         (later["status"], later["access_key"], later["emission_type"]))
        # A contingência já imprimiu o DANFE: a autorização posterior não imprime outro.
        danfe = [j for j in self.ok("GET", f["ebase"] + "/print-jobs?order_id=" + order["id"])[1]["data"]
                 if j["kind"] == "fiscal"]
        self.assertEqual(1, len(danfe))

        # Duplicidade (204): consulta a chave e adota o protocolo (gb_dfe).
        self.scenarios("duplicate", "authorize")
        _, order = self.paid_order(f)
        doc = self.ok("GET", f["docs"] + "/" + order["fiscal"]["document_id"])[1]
        self.assertEqual(("authorized", 100), (doc["status"], doc["status_code"]))
        self.assertTrue(doc["protocol"])

        # Serviço paralisado (108) também vai para contingência.
        self.scenarios("paralyzed")
        _, order = self.paid_order(f)
        self.assertEqual("contingency", order["fiscal"]["status"])

        # Denegada: o número fica usado; o pedido pode receber outra nota.
        self.scenarios("deny")
        path, order = self.paid_order(f)
        self.assertEqual("denied", order["fiscal"]["status"])
        self.scenarios("authorize")
        other = self.ok("POST", path + "/nfce", status=201)[1]
        self.assertEqual("authorized", other["status"])
        self.assertEqual(order["fiscal"]["number"] + 1, other["number"])

    def test_invalidation_permissions_and_disabled(self):
        f = self.fixture()
        self.scenarios("authorize")
        _, order = self.paid_order(f)
        used = order["fiscal"]["number"]
        inv = f["ebase"] + "/fiscal/invalidations"
        self.assertEqual("numbers_in_use", self.ok("POST", inv, {"series": 1, "first_number": used,
                                                                 "reason": "Numeração pulada por falha"},
                                                   status=409)[1]["error"])
        self.assertEqual("invalid_field:reason", self.ok("POST", inv, {"first_number": 50, "reason": "curto"},
                                                         status=422)[1]["error"])
        done = self.ok("POST", inv, {"series": 1, "first_number": 50, "last_number": 52,
                                     "reason": "Numeração pulada por falha"}, status=201)[1]
        self.assertEqual(("authorized", 102, 50, 52), (done["status"], done["status_code"], done["first_number"],
                                                        done["last_number"]))
        self.assertEqual([done["id"]], [i["id"] for i in self.ok("GET", inv)[1]["data"]])
        # Pedido não pago não emite; filial sem NFC-e ativa: o pagamento passa sem nota.
        orders = f["ebase"] + "/orders"
        open_order = self.ok("POST", orders, {"channel": "counter"}, status=201)[1]
        self.assertEqual("order_not_paid", self.ok("POST", orders + "/" + open_order["id"] + "/nfce",
                                                   status=409)[1]["error"])
        g = self.fixture(nfce=False)
        _, order = self.paid_order(g)
        self.assertIsNone(order["fiscal"])
        self.assertEqual("nfce_disabled", self.ok("POST", g["ebase"] + "/orders/" + order["id"] + "/nfce",
                                                  status=409)[1]["error"])
        # Isolamento: documento de outra filial é 404.
        self.ok("GET", g["docs"] + "/" + order.get("id", "x"), status=404)


if __name__ == "__main__":
    unittest.main(verbosity=2)
