"""Maquininha simulada e NFC-e (SEFAZ simulada), bloqueio em produção e operadores concorrentes.

Banco temporário. Não é homologação fiscal nem do Smart TEF.
"""
import importlib.util
from pathlib import Path
import threading
import unittest
import urllib.request
import uuid

_spec = importlib.util.spec_from_file_location("test_nfce_api", Path(__file__).with_name("test-nfce-api.py"))
nfce_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(nfce_api)
Base = nfce_api.NfceApiTests


class CardFiscalTests(unittest.TestCase):
    setUpClass = Base.__dict__["setUpClass"]
    tearDownClass = Base.__dict__["tearDownClass"]
    request, sign_in, setUp, ok, full = Base.request, Base.sign_in, Base.setUp, Base.ok, Base.full
    scenarios, fixture = Base.scenarios, Base.fixture

    def terminals(self, f):
        view = self.ok("PUT", f["ebase"] + "/payment-integration", {
            "enabled": True, "environment": "simulation",
            "terminals": [{"name": "A", "active": True}, {"name": "B", "active": True}],
            "methods": [{"payment_method_id": self.pm["CRE"], "kind": "CREDIT"}]})[1]
        return sorted(view["terminals"], key=lambda t: t["name"])

    def closed_order(self, f):
        orders = f["ebase"] + "/orders"
        order = self.ok("POST", orders, {"channel": "counter"}, status=201)[1]
        path = orders + "/" + order["id"]
        order = self.ok("POST", path + "/items", {"product_id": f["products"]["P1"]}, status=201)[1]
        order = self.ok("POST", path + "/close", {}, headers={"If-Match": '"%d"' % order["version"]})[1]
        return path, order["total_cents"]

    def charge_body(self, terminal, amount):
        return {"payment_method_id": self.pm["CRE"], "terminal_id": terminal["id"], "amount_cents": amount,
                "installments": 1, "idempotency_key": uuid.uuid4().hex}

    def approve(self, f, terminal, path, amount):
        intent = self.ok("POST", path + "/card-payments", self.charge_body(terminal, amount), status=201)[1]
        status, _, body = self.request(
            "POST", f"/v1/payment-simulator/{terminal['simulator_key']}/charges/{intent['id']}", {"action": "approve"})
        self.assertEqual(200, status, body)
        return self.ok("POST", f"{f['ebase']}/card-payments/{intent['id']}/sync", {})[1]

    def test_simulated_payment_emits_in_homologation_and_is_blocked_in_production(self):
        f = self.fixture()
        terminal = self.terminals(f)[0]
        self.scenarios("authorize")
        path, total = self.closed_order(f)
        self.assertEqual("recorded", self.approve(f, terminal, path, total)["status"])
        order = self.ok("GET", path)[1]
        self.assertEqual("authorized", order["fiscal"]["status"])
        raw = urllib.request.Request(f"{self.url}{f['docs']}/{order['fiscal']['document_id']}/xml",
                                     headers={"Authorization": "Bearer " + self.token})
        with self.opener.open(raw, timeout=10) as response:
            xml = response.read().decode("utf-8")
        # Nada de dado de adquirente inventado vai para a nota.
        self.assertNotIn("<tpIntegra>1</tpIntegra>", xml)
        self.assertNotIn("<cAut>", xml)

        # Quitado na simulação sem nota; depois a filial passa a emitir em produção.
        settings = f["ebase"] + "/fiscal-settings"
        etag = self.ok("GET", settings)[0]["ETag"]
        etag = self.ok("PUT", settings, self.full(nfce_enabled=False), headers={"If-Match": etag})[0]["ETag"]
        pending, total = self.closed_order(f)
        self.assertEqual("recorded", self.approve(f, terminal, pending, total)["status"])
        open_path, open_total = self.closed_order(f)
        self.ok("PUT", settings, self.full(nfce_enabled=True, environment="production"), headers={"If-Match": etag})
        self.assertEqual("simulated_payment_in_production",
                         self.ok("POST", pending + "/nfce", status=409)[1]["error"])
        self.assertEqual("simulator_forbidden_in_production", self.ok(
            "POST", open_path + "/card-payments", self.charge_body(terminal, open_total), status=409)[1]["error"])
        self.assertEqual(404, self.request("GET", f"/v1/payment-simulator/{terminal['simulator_key']}")[0])

    def test_refund_cancels_the_nfce(self):
        f = self.fixture()
        terminal = self.terminals(f)[0]
        self.scenarios("authorize")
        path, total = self.closed_order(f)
        intent = self.approve(f, terminal, path, total)
        document = self.ok("GET", path)[1]["fiscal"]["document_id"]
        command = f"{f['ebase']}/card-payments/{intent['id']}/"
        self.ok("POST", command + "refund", {})
        status, _, body = self.request("POST", f"/v1/payment-simulator/{terminal['simulator_key']}/charges/"
                                       f"{intent['id']}", {"action": "refund_approve"})
        self.assertEqual(200, status, body)
        done = self.ok("POST", command + "sync", {})[1]
        self.assertEqual("refunded", done["status"])
        self.assertFalse(done["reason"], done)
        self.assertEqual("cancelled", self.ok("GET", f["docs"] + "/" + document)[1]["status"])
        self.assertEqual("closing", self.ok("GET", path)[1]["status"])

        # Cobrado de novo, o pedido ganha uma nota nova; a cancelada fica no histórico.
        self.assertEqual("recorded", self.approve(f, terminal, path, total)["status"])
        order = self.ok("GET", path)[1]
        self.assertEqual("paid", order["status"])
        self.assertNotEqual(document, order["fiscal"]["document_id"])
        self.assertEqual("authorized", order["fiscal"]["status"])
        self.assertEqual("cancelled", self.ok("GET", f["docs"] + "/" + document)[1]["status"])
        # E continua valendo uma única nota viva por pedido.
        again = self.ok("POST", path + "/nfce")[1]
        self.assertEqual(order["fiscal"]["document_id"], again["id"])

    def test_two_operators_cannot_reserve_the_same_balance(self):
        f = self.fixture(nfce=False)
        terminals = self.terminals(f)
        for _ in range(5):
            path, total = self.closed_order(f)
            answers, gate = [], threading.Barrier(2)

            def send(terminal):
                body = self.charge_body(terminal, total)
                gate.wait()
                answers.append(self.request("POST", path + "/card-payments", body, token=self.token))

            threads = [threading.Thread(target=send, args=(t,)) for t in terminals]
            for thread in threads:
                thread.start()
            for thread in threads:
                thread.join()
            self.assertEqual(1, sum(a[0] == 201 for a in answers), answers)
            self.assertEqual([409], [a[0] for a in answers if a[0] != 201], answers)
            # Libera as duas maquininhas para a próxima rodada.
            intent = next(a[2] for a in answers if a[0] == 201)
            self.ok("POST", f"{f['ebase']}/card-payments/{intent['id']}/cancel", {})

del Base  # senão o unittest roda de novo a suíte de NFC-e inteira

if __name__ == "__main__":
    unittest.main()
