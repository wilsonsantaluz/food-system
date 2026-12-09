"""Pagamento em maquininha contra a API real: simulador e adaptador Smart TEF (provedor falso local).

Banco temporário. Nenhuma transação financeira real; não é homologação.
"""
import http.server
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import threading
import time
import unittest
import uuid

_spec = importlib.util.spec_from_file_location("test_orders_api", Path(__file__).with_name("test-orders-api.py"))
orders_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(orders_api)
security = orders_api.security


class FakeSmartTef(http.server.BaseHTTPRequestHandler):
    """Responde como a documentação: charge_id, value em reais e payment_status."""
    cards = {}
    seen = []

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        FakeSmartTef.seen.append((self.path, body, self.headers["Authorization"],
                                  self.headers["ocp-apim-subscription-key"]))
        status, answer = 200, {}
        if self.path == "/commands/order/create":
            card = {"payment_identifier": str(uuid.uuid4()), "payment_status": "PDT", "charge_id": body["charge_id"],
                    "value": str(body["value"])}
            FakeSmartTef.cards[body["charge_id"]] = card
            answer = card
        elif self.path == "/pooling/order/get":
            card = FakeSmartTef.cards.get(body["charge_id"])
            if card:
                answer = [card]
            else:
                status, answer = 400, {"status": 400, "data": {"message": "payment order not found"}}
        else:
            answer = {"payment_status": "CAN_ERP"}
        data = json.dumps(answer).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass


class CardPaymentsApiTests(unittest.TestCase):
    request = security.SecurityApiTests.request
    sign_in = security.SecurityApiTests.sign_in
    ok = orders_api.OrdersApiTests.ok
    fixture = orders_api.OrdersApiTests.fixture
    pay = orders_api.OrdersApiTests.pay

    @classmethod
    def setUpClass(cls):
        cls.fake = http.server.ThreadingHTTPServer(("127.0.0.1", 0), FakeSmartTef)
        threading.Thread(target=cls.fake.serve_forever, daemon=True).start()
        os.environ["RHEMALICE_FOOD_SMARTTEF_URL"] = f"http://127.0.0.1:{cls.fake.server_port}"
        security.SecurityApiTests.setUpClass.__func__(cls)

    @classmethod
    def tearDownClass(cls):
        security.SecurityApiTests.tearDownClass.__func__(cls)
        cls.fake.shutdown()
        cls.fake.server_close()

    def setUp(self):
        self.token = self.sign_in()
        self.orders, self.products, self.tables = self.fixture()
        self.base = self.orders.rsplit("/orders", 1)[0]
        self.cash = self.ok("POST", self.base + "/cash-sessions", {"opening_cents": 0}, status=201)[1]
        self.configure("simulation")

    def configure(self, environment, **extra):
        current = self.ok("GET", self.base + "/payment-integration")[1]
        terminals = [{"id": t["id"], "name": t["name"], "serial_pos": t["serial_pos"], "active": True}
                     for t in current["terminals"]]
        terminals = terminals or [{"name": "Caixa", "serial_pos": "POS1", "active": True},
                                  {"name": "Varanda", "serial_pos": "POS2", "active": True}]
        for terminal in terminals:
            if not terminal.get("serial_pos"):
                terminal.pop("serial_pos", None)
        body = dict({"enabled": True, "environment": environment, "terminals": terminals,
                     "methods": [{"payment_method_id": self.pm["CRE"], "kind": "CREDIT"},
                                 {"payment_method_id": self.pm["PIX"], "kind": "PIX"}]}, **extra)
        view = self.ok("PUT", self.base + "/payment-integration", body)[1]
        self.terminals = sorted(view["terminals"], key=lambda t: t["name"])
        return view

    def order(self, table=0, close=True):
        order = self.ok("POST", self.orders, {"channel": "salon", "table_id": self.tables[table]}, status=201)[1]
        path = f"{self.orders}/{order['id']}"
        order = self.ok("POST", path + "/items", {"product_id": self.products["P2"], "quantity": 4}, status=201)[1]
        if close:
            self.close(path, order)
        return path

    def close(self, path, order):
        self.ok("POST", path + "/close", {"service_fee": False}, headers={"If-Match": '"%d"' % order["version"]})

    def charge(self, path, amount, terminal=0, code="CRE", status=201, **extra):
        body = dict({"payment_method_id": self.pm[code], "terminal_id": self.terminals[terminal]["id"],
                     "amount_cents": amount, "installments": 1, "idempotency_key": uuid.uuid4().hex}, **extra)
        return self.ok("POST", path + "/card-payments", body, status=status)[1]

    def act(self, intent, action, terminal=0):
        key = self.terminals[terminal]["simulator_key"]
        status, _, body = self.request("POST", f"/v1/payment-simulator/{key}/charges/{intent['id']}",
                                       {"action": action})
        self.assertEqual(200, status, body)
        return body

    def command(self, intent, verb, status=200):
        return self.ok("POST", f"{self.base}/card-payments/{intent['id']}/{verb}", {}, status=status)[1]

    def read(self, path):
        return self.ok("GET", path)[1]

    def test_approve_decline_partial_and_idempotency(self):
        path = self.order()
        key = uuid.uuid4().hex
        intent = self.charge(path, 1000, idempotency_key=key)
        self.assertEqual("pending", intent["status"])
        # Mesmo pedido repetido devolve a mesma cobrança; terminal ocupado recusa outra.
        self.assertEqual(intent["id"], self.charge(path, 1000, idempotency_key=key)["id"])
        self.assertEqual("terminal_busy", self.charge(path, 100, status=409)["error"])
        # Saldo reservado: não passa em outra maquininha nem no recebimento manual.
        self.assertEqual("card_amount_exceeds_balance", self.charge(path, 2000, terminal=1, status=409)["error"])
        self.assertEqual("card_payment_pending", self.pay(path, "DIN", 2800, status=409)["error"])
        self.assertEqual(0, self.read(path)["paid_cents"])
        self.act(intent, "duplicate")
        order = self.read(path)
        self.assertEqual((1000, 1, "closing"), (order["paid_cents"], len(order["payments"]), order["status"]))
        self.assertEqual("recorded", self.command(intent, "sync")["status"])
        self.assertEqual(1, len(self.read(path)["payments"]))
        declined = self.charge(path, 1800)
        self.act(declined, "decline")
        self.assertEqual("declined", self.command(declined, "sync")["status"])
        busy = self.charge(path, 1800)
        self.act(busy, "busy")
        self.assertEqual("terminal_busy", self.command(busy, "sync")["reason"])
        cancelled = self.charge(path, 1800)
        self.assertEqual("cancelled", self.command(cancelled, "cancel")["status"])
        # Pagamento manual continua e quita a comanda.
        self.assertEqual("paid", self.pay(path, "DIN", 1800)["status"])

    def test_items_delayed_approval_and_background_follow_up(self):
        path = self.order()
        item = self.read(path)["items"][0]
        intent = self.charge(path, 700, items=[{"item_id": item["id"], "quantity": 1}])
        self.act(intent, "delay")
        self.assertEqual("processing", self.command(intent, "sync")["status"])
        # Ninguém consulta: o acompanhamento do servidor lança a aprovação atrasada.
        for _ in range(60):
            if self.read(path)["paid_cents"]:
                break
            time.sleep(1)
        order = self.read(path)
        self.assertEqual(700, order["paid_cents"])
        self.assertEqual(1, order["items"][0]["paid_quantity"])

    def close_cash(self, status=200):
        session = self.ok("GET", f"{self.base}/cash-sessions/{self.cash['id']}")[1]
        code, _, body = self.request("POST", f"{self.base}/cash-sessions/{self.cash['id']}/close",
                                     {"counted": []}, token=self.token,
                                     headers={"If-Match": '"%d"' % session["version"]})
        self.assertEqual(status, code, body)
        return body

    def expected(self, code="CRE"):
        totals = self.ok("GET", f"{self.base}/cash-sessions/{self.cash['id']}")[1]["totals"]
        return sum(t["expected_cents"] for t in totals if t["payment_method_id"] == self.pm[code])

    def test_pending_charge_blocks_cash_close_and_refund_undoes_the_receipt(self):
        path = self.order()
        intent = self.charge(path, 2800, installments=3)
        self.command(intent, "refund", status=409)
        self.assertEqual("cash_card_pending", self.close_cash(status=409)["error"])
        self.act(intent, "approve")
        self.assertEqual("paid", self.read(path)["status"])
        self.assertEqual(2800, self.expected())
        # Contas a receber: uma linha por parcela, somando o valor da venda.
        listed = self.ok("GET", f"{self.base}/receivables")[1]["data"]
        self.assertEqual([(1, 934, "pending"), (2, 933, "pending"), (3, 933, "pending")],
                         sorted((r["installment"], r["gross_cents"], r["status"]) for r in listed))
        self.assertEqual("refund_pending", self.command(intent, "refund")["status"])
        self.assertEqual("cash_card_pending", self.close_cash(status=409)["error"])
        self.act(intent, "refund_approve")
        order = self.read(path)
        self.assertEqual(("closing", 0, 0), (order["status"], order["paid_cents"], len(order["payments"])))
        self.assertEqual(0, self.expected())
        # Repetir a consulta não estorna duas vezes; a comanda volta a receber.
        self.assertEqual("refunded", self.command(intent, "sync")["status"])
        self.assertEqual(0, self.expected())
        after = self.ok("GET", f"{self.base}/receivables")[1]
        self.assertEqual(({"cancelled"}, 0), ({r["status"] for r in after["data"]}, after["pending_cents"]))
        self.assertEqual("paid", self.pay(path, "DIN", 2800)["status"])
        self.close_cash()

    def test_manual_entry_can_be_blocked_per_establishment(self):
        path = self.order()
        self.assertEqual("closing", self.pay(path, "CRE", 100)["status"])
        self.assertTrue(self.configure("simulation", block_manual=True)["block_manual"])
        self.assertEqual("card_manual_blocked", self.pay(path, "CRE", 100, status=409)["error"])
        self.assertEqual("closing", self.pay(path, "DIN", 100)["status"])
        self.assertFalse(self.configure("simulation")["block_manual"])

    def test_timeout_isolation_and_late_approval(self):
        path = self.order()
        intent = self.charge(path, 1000)
        self.act(intent, "timeout")
        self.assertEqual("pending", self.command(intent, "sync")["status"])
        time.sleep(31)
        self.assertEqual("unknown", self.command(intent, "sync")["status"])
        self.assertEqual("card_payment_unknown", self.charge(path, 500, terminal=1, status=409)["error"])
        # A chave de outra filial (outro terminal) não age sobre a cobrança.
        mine, base = self.terminals, self.base
        self.orders, self.products, self.tables = self.fixture()
        self.base = self.orders.rsplit("/orders", 1)[0]
        self.configure("simulation")
        self.assertEqual(409, self.request(
            "POST", f"/v1/payment-simulator/{self.terminals[0]['simulator_key']}/charges/{intent['id']}",
            {"action": "approve"})[0])
        self.command(intent, "sync", status=404)
        self.terminals, self.base = mine, base
        self.act(intent, "approve")
        self.assertEqual("recorded", self.command(intent, "sync")["status"])

    def test_smart_tef_adapter_against_fake_provider(self):
        self.assertFalse(self.ok("GET", self.base + "/payment-integration")[1]["has_credentials"])
        view = self.configure("homologation", store_token="token-loja", gateway_key="chave-gateway")
        self.assertTrue(view["has_credentials"])
        self.assertNotIn("token-loja", json.dumps(view))
        # Filial fora da simulação: a maquininha virtual deixa de existir.
        self.assertEqual(404, self.request("GET", f"/v1/payment-simulator/{self.terminals[0]['simulator_key']}")[0])
        path = self.order()
        intent = self.charge(path, 2800)
        self.assertEqual("pending", intent["status"])
        sent = [s for s in FakeSmartTef.seen if s[0] == "/commands/order/create"][-1]
        self.assertEqual((28, "CREDIT", intent["id"], "CRD_UNICO", "POS1"),
                         tuple(sent[1][k] for k in ("value", "payment_type", "charge_id", "order_type", "serial_pos")))
        self.assertEqual(("Bearer token-loja", "chave-gateway"), sent[2:])
        FakeSmartTef.cards[intent["id"]].update(payment_status="CNC", nsu_host="123456", autorization_code="A1B2",
                                                card_brand="VISA", acquirer="REDE")
        done = self.command(intent, "sync")
        self.assertEqual(("recorded", "123456", "A1B2", "VISA"),
                         (done["status"], done["nsu"], done["authorization_code"], done["brand"]))
        order = self.read(path)
        self.assertEqual(("paid", "123456"), (order["status"], order["payments"][0]["reference"]))

    def test_pending_charge_survives_server_restart(self):
        path = self.order()
        intent = self.charge(path, 2800)
        cls = type(self)
        cls.process.communicate(input="\n", timeout=8)
        cls.process = subprocess.Popen([str(security.BIN / "RhemAliceFood.Server.exe")], stdin=subprocess.PIPE,
                                       stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, encoding="utf-8",
                                       errors="replace", env=cls.env)
        for _ in range(100):
            try:
                with cls.opener.open(cls.url + "/health", timeout=1):
                    break
            except OSError:
                time.sleep(0.1)
        self.act(intent, "approve")
        self.assertEqual("paid", self.read(path)["status"])


if __name__ == "__main__":
    unittest.main()
