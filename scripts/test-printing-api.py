"""Impressão por setor (Fase 6) contra a API real: setores e categorias por setor, comanda de
produção gerada no envio (um trabalho por setor, só com setor ativo), resultado informado pelo
Desktop, reimpressão marcada, pré-conta e comprovante manuais, permissões e isolamento.

Reaproveita as fixtures de test-options-api.py (pedido de salão com complementos) num banco
temporário. Nunca usa o banco real.
"""
import datetime
import importlib.util
from pathlib import Path
import unittest

_spec = importlib.util.spec_from_file_location("test_options_api", Path(__file__).with_name("test-options-api.py"))
options_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(options_api)
_spec = importlib.util.spec_from_file_location("test_cash_api", Path(__file__).with_name("test-cash-api.py"))
cash_api = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cash_api)


class PrintingApiTests(unittest.TestCase):
    setUpClass = classmethod(options_api.OptionsApiTests.setUpClass.__func__)
    tearDownClass = classmethod(options_api.OptionsApiTests.tearDownClass.__func__)
    request = options_api.OptionsApiTests.request
    sign_in = options_api.OptionsApiTests.sign_in
    setUp = options_api.OptionsApiTests.setUp
    ok = options_api.OptionsApiTests.ok
    fixture = options_api.OptionsApiTests.fixture
    options_fixture = options_api.OptionsApiTests.options_fixture
    pay = cash_api.CashApiTests.pay
    member = cash_api.CashApiTests.member

    def printing_fixture(self):
        """Pedido de salão aberto, categoria Bebidas com o produto Suco e o setor Cozinha."""
        cbase, path, products, group, options = self.options_fixture()
        ebase = path.rsplit("/orders", 1)[0]
        drinks = self.ok("POST", cbase + "/categories", {"name": "Bebidas"}, status=201)[1]
        measure = self.ok("GET", cbase + "/units")[1]["data"][0]
        juice = self.ok("POST", cbase + "/products", {"code": "S1", "description": "Suco de laranja",
                                                      "category_id": drinks["id"], "unit_id": measure["id"]},
                        status=201)[1]
        self.ok("POST", ebase + "/prices", {"product_id": juice["id"], "channel": "salon",
                                             "valid_from": "2020-01-01T00:00:00Z", "amount_cents": 900}, status=201)
        menu = self.ok("GET", ebase + "/menus")[1]["data"][0]
        self.ok("POST", ebase + "/menu-items", {"menu_id": menu["id"], "product_id": juice["id"]}, status=201)
        dishes = self.ok("GET", "/v1/companies/" + cbase.rsplit("/", 1)[1] + "/products/" + products["P1"])[1]
        return dict(cbase=cbase, ebase=ebase, path=path, products=products, options=options, juice=juice,
                    drinks=drinks, dishes_category=dishes["category_id"], jobs=ebase + "/print-jobs")

    def test_sectors_and_production_jobs(self):
        f = self.printing_fixture()
        ebase, path, jobs = f["ebase"], f["path"], f["jobs"]
        sectors = ebase + "/production-sectors"
        # Sem setor ativo a filial não imprime: o envio não gera trabalho (PR-03).
        self.ok("POST", path + "/items", {"product_id": f["juice"]["id"]}, status=201)
        self.ok("POST", path + "/send")
        self.assertEqual([], self.ok("GET", jobs)[1]["data"])

        kitchen = self.ok("POST", sectors, {"name": "Cozinha", "printer_host": "192.168.0.50",
                                            "printer_port": 9100}, status=201)[1]
        self.assertEqual((48, 9100), (kitchen["paper_columns"], kitchen["printer_port"]))
        self.ok("POST", sectors, {"name": "cozinha"}, status=409)  # nome único na filial
        self.assertEqual("invalid_field:paper_columns",
                         self.ok("POST", sectors, {"name": "Bar", "paper_columns": 20}, status=422)[1]["error"])
        bar = self.ok("POST", sectors, {"name": "Bar", "printer_name": "EPSON TM-T20", "paper_columns": 32},
                      status=201)[1]
        links = ebase + "/sector-categories"
        self.ok("POST", links, {"category_id": f["dishes_category"], "production_sector_id": kitchen["id"]},
                status=201)
        self.ok("POST", links, {"category_id": f["dishes_category"], "production_sector_id": bar["id"]},
                status=409)  # uma categoria vai para um setor só

        # Prato com adicional (Cozinha) e suco sem categoria vinculada (trabalho sem setor).
        self.ok("POST", path + "/items", {"product_id": f["products"]["P1"], "quantity": 2, "note": "bem passado",
                                           "options": [{"option_id": f["options"][0]["id"], "quantity": 1}]},
                status=201)
        self.ok("POST", path + "/items", {"product_id": f["juice"]["id"]}, status=201)
        self.ok("POST", path + "/send")
        pending = self.ok("GET", jobs + "?status=pending")[1]["data"]
        self.assertEqual(["Cozinha", "Produção"], sorted(j["sector_name"] for j in pending))
        job = next(j for j in pending if j["sector_name"] == "Cozinha")
        self.assertEqual(("production", "auto", False, "192.168.0.50", 9100, 1),
                         (job["kind"], job["origin"], job["reprint"], job["printer_host"], job["printer_port"],
                          job["order_number"]))
        self.assertIn("COZINHA", job["content"])
        self.assertIn("2x PARMEGIANA", job["content"])
        self.assertIn("  + 2x P1", job["content"])  # subitem guarda o total (2 pratos x 1)
        self.assertIn("Obs.: bem passado", job["content"])
        self.assertNotIn("SUCO", job["content"])
        loose = next(j for j in pending if j["sector_name"] == "Produção")
        self.assertIsNone(loose["production_sector_id"])
        self.assertIn("1x SUCO DE LARANJA", loose["content"])
        self.assertTrue(all(len(line) <= 48 for line in job["content"].splitlines()))

        # A categoria de bebidas passa a ir para o Bar (bobina de 32 colunas).
        self.ok("POST", links, {"category_id": f["drinks"]["id"], "production_sector_id": bar["id"]}, status=201)
        self.ok("POST", path + "/items", {"product_id": f["juice"]["id"]}, status=201)
        self.ok("POST", path + "/send")
        bar_job = self.ok("GET", jobs + "?status=pending")[1]["data"][-1]
        self.assertEqual(("Bar", "EPSON TM-T20", 32), (bar_job["sector_name"], bar_job["printer_name"],
                                                      bar_job["paper_columns"]))
        self.assertTrue(all(len(line) <= 32 for line in bar_job["content"].splitlines()))

        # Resultado informado pelo Desktop: falha pode ser repetida; impresso é final.
        jid = jobs + "/" + job["id"]
        failed = self.ok("POST", jid + "/result", {"status": "failed", "error": "sem papel"})[1]
        self.assertEqual(("failed", 1, "sem papel"), (failed["status"], failed["attempts"], failed["last_error"]))
        self.assertIn(job["id"], [j["id"] for j in self.ok("GET", jobs + "?status=open")[1]["data"]])
        printed = self.ok("POST", jid + "/result", {"status": "printed"})[1]
        self.assertEqual(("printed", 2, None), (printed["status"], printed["attempts"], printed["last_error"]))
        self.assertIsNotNone(printed["printed_at"])
        # 015: created_at do gatilho (utc_now no banco) e printed_at (Delphi) estão ambos em UTC.
        stamp = lambda text: datetime.datetime.fromisoformat(text.replace("Z", "+00:00"))
        now = datetime.datetime.now(datetime.timezone.utc)
        self.assertLess(abs((stamp(printed["created_at"]) - now).total_seconds()), 300)
        self.assertLess(abs((stamp(printed["printed_at"]) - now).total_seconds()), 300)
        self.assertEqual("job_already_printed",
                         self.ok("POST", jid + "/result", {"status": "failed"}, status=409)[1]["error"])
        self.assertEqual("invalid_field:status",
                         self.ok("POST", jid + "/result", {"status": "done"}, status=422)[1]["error"])

        # PR-04: reimpressão é um trabalho novo, manual e marcado.
        copy = self.ok("POST", jid + "/reprint", status=201)[1]
        self.assertEqual(("manual", True, job["id"], "pending"),
                         (copy["origin"], copy["reprint"], copy["reprint_of"], copy["status"]))
        self.assertTrue(copy["content"].lstrip().startswith("*** REIMPRESSÃO ***"))
        self.assertEqual(1, copy["content"].count("REIMPRESSÃO"))
        again = self.ok("POST", jobs + "/" + copy["id"] + "/reprint", status=201)[1]
        self.assertEqual(1, again["content"].count("REIMPRESSÃO"))

        # Produção manual: reimprime tudo o que foi enviado, por setor.
        manual = self.ok("POST", path + "/print", {"kind": "production"}, status=201)[1]["data"]
        self.assertEqual(["Bar", "Cozinha"], sorted(j["sector_name"] for j in manual))
        self.assertTrue(all(j["reprint"] and j["origin"] == "manual" for j in manual))
        listed = self.ok("GET", jobs + "?order_id=" + path.rsplit("/", 1)[1] + "&limit=200")[1]["data"]
        self.assertEqual(7, len(listed))  # 2 + 1 enviados, 2 reimpressões, 2 manuais
        self.ok("GET", jobs + "?status=queued", status=422)
        self.ok("GET", jobs + "?limit=0", status=422)

    def test_bill_receipt_permissions_and_isolation(self):
        f = self.printing_fixture()
        ebase, path, jobs = f["ebase"], f["path"], f["jobs"]
        self.assertEqual("nothing_sent", self.ok("POST", path + "/print", {"kind": "production"},
                                                 status=409)[1]["error"])
        self.ok("POST", path + "/items", {"product_id": f["products"]["P1"],
                                           "options": [{"option_id": f["options"][0]["id"], "quantity": 1}]},
                status=201)
        self.assertEqual("nothing_paid", self.ok("POST", path + "/print", {"kind": "receipt"},
                                                 status=409)[1]["error"])
        self.assertEqual("invalid_field:kind", self.ok("POST", path + "/print", {"kind": "fiscal"},
                                                       status=422)[1]["error"])
        bill = self.ok("POST", path + "/print", {"kind": "bill"}, status=201)[1]["data"]
        self.assertEqual(1, len(bill))
        text = bill[0]["content"]
        self.assertEqual(("bill", None), (bill[0]["kind"], bill[0]["production_sector_id"]))
        for expected in ["PRÉ-CONTA", "Mesa: 1", "1x Parmegiana", "45,90", "+ 1x P1", "1,50", "TOTAL",
                         "NÃO É DOCUMENTO FISCAL"]:
            self.assertIn(expected, text)

        # Comprovante depois do pagamento, com forma e troco.
        order = self.ok("GET", path)[1]
        order = self.ok("POST", path + "/close", {"service_fee": False},
                        headers={"If-Match": '"%d"' % order["version"]})[1]
        self.ok("POST", ebase + "/cash-sessions", {"opening_cents": 0}, status=201)
        self.pay(path, "DIN", order["total_cents"] + 500)
        receipt = self.ok("POST", path + "/print", {"kind": "receipt"}, status=201)[1]["data"][0]
        self.assertIn("COMPROVANTE DE PAGAMENTO", receipt["content"])
        self.assertIn("Troco", receipt["content"])
        self.assertIn("5,00", receipt["content"])

        # Permissões: leitura sem escrita; sem leitura, nada.
        establishment = ebase.rsplit("/", 1)[1]
        _, reader = self.member(establishment, ["print_jobs.read"])
        code, _, _ = self.request("GET", jobs, token=reader)
        self.assertEqual(200, code)
        code, _, payload = self.request("POST", jobs + "/" + receipt["id"] + "/result", {"status": "printed"},
                                        token=reader)
        self.assertEqual(403, code, payload)
        _, outsider = self.member(establishment, ["orders.read"])
        self.assertEqual(403, self.request("GET", jobs, token=outsider)[0])
        self.assertEqual(403, self.request("GET", ebase + "/production-sectors", token=outsider)[0])

        # Isolamento: trabalho de outra filial é 404.
        other = self.printing_fixture()
        self.ok("GET", other["jobs"] + "/" + receipt["id"], status=404)
        self.ok("POST", other["jobs"] + "/" + receipt["id"] + "/reprint", status=404)
        self.ok("POST", other["ebase"] + "/orders/" + path.rsplit("/", 1)[1] + "/print", {"kind": "bill"},
                status=404)


if __name__ == "__main__":
    unittest.main(verbosity=2)
