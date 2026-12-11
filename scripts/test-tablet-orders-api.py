"""Envio de pedidos pelo tablet da mesa (Fase 9.4) contra a API real, em banco temporário.

Atendimento resolvido pela credencial do terminal; envio em lote transacional e idempotente
(chave do terminal, conteúdo conferido por hash); validação no servidor com as regras de pedidos
(cardápio do salão, preço vigente, complementos, limites); mudança de preço; comanda encerrada;
revogação; isolamento entre mesas e filiais; concorrência com o Desktop e com o duplo toque; fila
de produção sem duplicidade; itens visíveis na comanda do Desktop com a origem; cache condicional
das fotos (ETag/304 só com credencial válida). Nunca usa o banco real.
"""
import concurrent.futures
import importlib.util
from pathlib import Path
import unittest
import uuid

_spec = importlib.util.spec_from_file_location("test_terminals_api", Path(__file__).with_name("test-terminals-api.py"))
terminals = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(terminals)


class _Shared:
    # Fora do namespace do módulo: o unittest não executa de novo os testes de terminais.
    cls = terminals.TerminalsApiTests


SUBMIT = "/v1/tablet/orders/submissions"


class TabletOrdersApiTests(unittest.TestCase):
    request = _Shared.cls.request
    sign_in = _Shared.cls.sign_in
    ok = _Shared.cls.ok
    tablet = _Shared.cls.tablet
    tablet_raw = _Shared.cls.tablet_raw
    fixture = _Shared.cls.fixture
    terminal = _Shared.cls.terminal
    code = _Shared.cls.code
    pair = _Shared.cls.pair
    identity = _Shared.cls.identity
    db = _Shared.cls.db
    setUp = _Shared.cls.setUp

    @classmethod
    def setUpClass(cls):
        _Shared.cls.setUpClass.__func__(cls)

    @classmethod
    def tearDownClass(cls):
        _Shared.cls.tearDownClass.__func__(cls)

    @classmethod
    def stop_server(cls):
        _Shared.cls.stop_server.__func__(cls)

    @classmethod
    def start_server(cls):
        _Shared.cls.start_server.__func__(cls)

    # ---- auxiliares -------------------------------------------------------------------------

    def catalog(self, units):
        """Prato com ponto obrigatório e adicionais; suco simples; pizza meio a meio (média)."""
        center = units[0]
        cbase = "/v1/companies/" + center["company"]["id"]
        dishes = self.ok("POST", cbase + "/categories", {"name": "Pratos", "position": 1}, status=201)[1]
        drinks = self.ok("POST", cbase + "/categories", {"name": "Bebidas", "position": 2}, status=201)[1]
        unit = self.ok("POST", cbase + "/units", {"code": "UN", "description": "Unidade"}, status=201)[1]
        p = {}
        for code, category in (("BURGER", dishes), ("SUCO", drinks), ("PIZZA", dishes), ("CALABRESA", dishes),
                               ("MARGUERITA", dishes)):
            p[code] = self.ok("POST", cbase + "/products", {"code": code, "description": code.title(),
                                                           "category_id": category["id"], "unit_id": unit["id"]},
                              status=201)[1]["id"]
        prices = {}
        for code, cents in (("BURGER", 3000), ("SUCO", 900), ("PIZZA", 0), ("CALABRESA", 4000), ("MARGUERITA", 5001)):
            prices[code] = self.ok("POST", center["base"] + "/prices", {
                "product_id": p[code], "channel": "salon", "valid_from": "2020-01-01T00:00:00Z",
                "amount_cents": cents}, status=201)[1]
        menu = self.ok("POST", center["base"] + "/menus", {"name": "Salão", "channel": "salon"}, status=201)[1]
        for position, code in enumerate(("BURGER", "SUCO", "PIZZA"), 1):
            self.ok("POST", center["base"] + "/menu-items", {"menu_id": menu["id"], "product_id": p[code],
                                                              "position": position}, status=201)
        # Sabores ficam fora do cardápio exibido, mas com preço vigente (média da pizza).
        for code in ("CALABRESA", "MARGUERITA"):
            self.ok("POST", center["base"] + "/menu-items", {"menu_id": menu["id"], "product_id": p[code],
                                                              "position": 9}, status=201)
        point = self.ok("POST", cbase + "/option-groups", {"question": "Ponto", "min_answers": 1, "max_answers": 1,
                                                           "min_quantity": 1, "max_quantity": 1,
                                                           "pricing": "additional"}, status=201)[1]
        extras = self.ok("POST", cbase + "/option-groups", {"question": "Adicionais", "min_answers": 0,
                                                            "max_answers": 2, "min_quantity": 0, "max_quantity": 3,
                                                            "pricing": "additional"}, status=201)[1]
        flavors = self.ok("POST", cbase + "/option-groups", {"question": "Sabores", "min_answers": 1,
                                                             "max_answers": 2, "min_quantity": 1, "max_quantity": 2,
                                                             "pricing": "average"}, status=201)[1]
        o = {}
        for group, name, cents, included, product in (
                (point, "Mal passado", 0, True, None), (point, "Ao ponto", 0, True, None),
                (extras, "Bacon", 500, False, None), (extras, "Queijo", 300, False, None),
                (flavors, "Calabresa", 0, True, p["CALABRESA"]), (flavors, "Marguerita", 0, True, p["MARGUERITA"])):
            body = {"option_group_id": group["id"], "description": name, "additional_cents": cents,
                    "included": included}
            if product:
                body["product_id"] = product
            o[name] = self.ok("POST", cbase + "/option-group-items", body, status=201)[1]["id"]
        for product, group in (("BURGER", point), ("BURGER", extras), ("PIZZA", flavors)):
            self.ok("POST", cbase + "/product-option-groups", {"product_id": p[product],
                                                               "option_group_id": group["id"]}, status=201)
        # Produção: pratos na Cozinha.
        kitchen = self.ok("POST", center["base"] + "/production-sectors", {"name": "Cozinha"}, status=201)[1]
        self.ok("POST", center["base"] + "/sector-categories", {"category_id": dishes["id"],
                                                                 "production_sector_id": kitchen["id"]}, status=201)
        return p, o, prices

    def setup_table(self):
        units = self.fixture()
        products, options, prices = self.catalog(units)
        unit = units[0]
        secret = self.pair(self.code(unit, self.terminal(unit))["code"])[0]
        # Fase 9.7/9.9: o terminal é flutuante; o atendimento começa com o PIN do garçom e o
        # código da mesa. Cada cenário usa um PIN próprio (a exclusividade é da instalação).
        self.pin = "%06d" % (uuid.uuid4().int % 900000 + 100000)
        self.employee(unit, self.pin)
        return units, unit, products, options, prices, secret

    def employee(self, unit, pin, permissions=("orders.read", "orders.open_table")):
        user = self.ok("POST", "/v1/users", {"login": "garcom." + uuid.uuid4().hex[:8],
                                             "display_name": "Garçom " + uuid.uuid4().hex[:4],
                                             "password": "RhemAliceFood employee fixture 2026!"}, status=201)[1]
        role = self.ok("POST", "/v1/roles", {"name": "Garçom " + uuid.uuid4().hex[:6],
                                             "scope_kind": "establishment",
                                             "company_id": unit["company"]["id"],
                                             "permissions": list(permissions)}, status=201)[1]
        self.ok("POST", "/v1/role-bindings", {"user_id": user["id"], "role_id": role["id"],
                                              "establishment_id": unit["id"]}, status=201)
        self.ok("PUT", f"/v1/users/{user['id']}/pin", {"pin": pin}, status=204)
        return user

    def attend(self, secret, unit, table_index=0, pin=None, status=201):
        """Inicia/assume o atendimento da mesa como garçom (Fase 9.7)."""
        body = {"pin": pin or self.pin,
                "table_code": unit["tables"][table_index]["identification"]}
        code, _, payload = self.tablet("POST", "/v1/tablet/session", body, cookie=secret)
        self.assertEqual(status, code, payload)
        return payload.get("session")

    def open_order(self, unit, table_index=0):
        """Comanda do salão aberta pelo código de um cartão (comanda obrigatória); lembra o código do pedido."""
        if not hasattr(self, "codes"):
            self.codes, self.carded, self.last_code = {}, set(), None
        if unit["id"] not in self.carded:
            self.ok("POST", unit["base"] + "/tab-card-batches",
                    {"prefix": "REST-", "from_number": 1, "to_number": 40, "width": 3}, status=201)
            self.carded.add(unit["id"])
        code = "REST-%03d" % (len(self.codes) + 1)
        order = self.ok("POST", unit["base"] + "/orders", {"channel": "salon", "tab_code": code,
                                                           "table_id": unit["tables"][table_index]["id"]},
                        status=201)[1]
        self.codes[order["id"]] = code
        self.last_code = code
        return order

    def order(self, unit, order_id):
        return self.ok("GET", f"{unit['base']}/orders/{order_id}")[1]

    def attendance(self, secret, **kwargs):
        path = "/v1/tablet/attendance"
        if getattr(self, "last_code", None):
            path += "?tab_code=" + self.last_code
        code, _, body = self.tablet("GET", path, cookie=secret, **kwargs)
        self.assertEqual(200, code, body)
        return body["attendance"]

    def submit(self, secret, attendance_id, items, key=None, **kwargs):
        body = {"idempotency_key": key or str(uuid.uuid4()), "attendance_id": attendance_id, "items": items}
        code = getattr(self, "codes", {}).get(attendance_id)
        if code:  # comanda obrigatória: o envio é pelo código do cartão, não pela comanda da sessão
            body["attendance_id"], body["tab_code"] = None, code
        return self.tablet("POST", SUBMIT, body, cookie=secret, **kwargs)

    def burger(self, o, extras=(), note=None, quantity=1, point="Ao ponto"):
        line = {"product_id": self.products["BURGER"], "quantity": quantity,
                "options": [{"option_id": o[point], "quantity": 1}] +
                           [{"option_id": o[name], "quantity": 1} for name in extras],
                "expected_total_cents": quantity * (3000 + sum({"Bacon": 500, "Queijo": 300}[n] for n in extras))}
        if note is not None:
            line["note"] = note
        return line

    def juice(self, quantity=1):
        return {"product_id": self.products["SUCO"], "quantity": quantity, "expected_total_cents": 900 * quantity}

    def jobs(self, unit):
        return self.ok("GET", unit["base"] + "/print-jobs")[1]["data"]

    # ---- cenários ---------------------------------------------------------------------------

    def test_submit_batch_idempotent_and_visible_on_desktop(self):
        units, unit, self.products, o, _, secret = self.setup_table()
        # Sem comanda aberta na mesa: o tablet não abre comanda (regra de abertura do funcionário).
        self.assertIsNone(self.attendance(secret))
        code, _, body = self.submit(secret, str(uuid.uuid4()), [self.juice()])
        self.assertEqual((409, "attendance_changed"), (code, body["error"]))

        order = self.open_order(unit)
        # O garçom inicia o atendimento na mesa; a sessão assume a comanda já aberta.
        self.attend(secret, unit)
        # Item lançado pelo garçom e ainda não enviado: o envio do tablet não o manda à produção.
        self.ok("POST", f"{unit['base']}/orders/{order['id']}/items", {"product_id": self.products["SUCO"]},
                status=201)
        attendance = self.attendance(secret)
        self.assertEqual((order["id"], order["number"], "open"),
                         (attendance["id"], attendance["number"], attendance["status"]))

        # Mesmo produto com personalizações diferentes = linhas distintas; pizza meio a meio pela média.
        pizza = {"product_id": self.products["PIZZA"], "quantity": 1,
                 "options": [{"option_id": o["Calabresa"], "quantity": 1}, {"option_id": o["Marguerita"], "quantity": 1}],
                 "expected_total_cents": 4501}  # (4000 + 5001) / 2 arredondado
        items = [self.burger(o, ["Bacon"], note="sem cebola"), self.burger(o, quantity=2, point="Mal passado"),
                 self.juice(2), pizza]
        key = str(uuid.uuid4())
        code, _, created = self.submit(secret, attendance["id"], items, key=key)
        self.assertEqual(201, code, created)
        self.assertFalse(created["replayed"])
        self.assertEqual((order["id"], order["number"], key), (created["attendance_id"], created["order_number"],
                                                               created["idempotency_key"]))
        self.assertEqual(3500 + 6000 + 1800 + 4501, created["total_cents"])
        main = [i for i in created["items"] if i["kind"] == "product"]
        self.assertEqual(["Burger", "Burger", "Suco", "Pizza"], [i["description"] for i in main])
        self.assertTrue(all(i["status"] == "sent" for i in created["items"]))
        self.assertEqual("sem cebola", main[0]["note"])

        # A mesma comanda do Desktop: itens do tablet enviados, com origem; o do garçom segue pendente.
        current = self.order(unit, order["id"])
        by_origin = {}
        for item in current["items"]:
            by_origin.setdefault(item["origin"], []).append(item)
        self.assertEqual(["pending"], [i["status"] for i in by_origin["staff"]])
        self.assertEqual(len(created["items"]), len(by_origin["tablet"]))
        self.assertEqual(900 + created["total_cents"], current["subtotal_cents"])
        # item do garçom + assunção da mesa pela sessão + envio do tablet.
        self.assertEqual(order["version"] + 3, current["version"])
        jobs = self.jobs(unit)
        self.assertEqual(["Cozinha", "Produção"], sorted(j["sector_name"] for j in jobs))
        self.assertTrue(all("(tablet)" in j["content"] for j in jobs), [j["content"] for j in jobs])
        with self.db() as connection:
            rows = connection.execute("SELECT terminal_id, created_by FROM print_jobs WHERE order_id = ?",
                                      [order["id"]]).fetchall()
            self.assertEqual({(self.identity(secret)[1]["terminal_id"], None)}, set(rows))
            audit = connection.execute("SELECT COUNT(*) FROM audit_events WHERE action = 'tablet.orders.submit' "
                                       "AND establishment_id = ?", [unit["id"]]).fetchone()
            self.assertEqual(1, audit[0])

        # Duplo toque / reenvio após timeout: mesmo resultado, nada duplicado, nada reimpresso.
        code, _, replay = self.submit(secret, attendance["id"], items, key=key)
        self.assertEqual(200, code, replay)
        self.assertTrue(replay["replayed"])
        self.assertEqual((created["id"], created["total_cents"]), (replay["id"], replay["total_cents"]))
        self.assertEqual(len(current["items"]), len(self.order(unit, order["id"])["items"]))
        self.assertEqual(len(jobs), len(self.jobs(unit)))
        code, _, status = self.tablet("GET", f"{SUBMIT}/{key}", cookie=secret)
        self.assertEqual((200, created["id"]), (code, status["id"]))
        self.assertEqual(404, self.tablet("GET", f"{SUBMIT}/{uuid.uuid4()}", cookie=secret)[0])
        # Mesma chave com outro conteúdo: recusada.
        code, _, body = self.submit(secret, attendance["id"], [self.juice()], key=key)
        self.assertEqual((409, "idempotency_key_reused"), (code, body["error"]))
        # A chave é do terminal: outro tablet da filial não vê o envio.
        other = self.pair(self.code(unit, self.terminal(unit, 1))["code"])[0]
        self.assertEqual(404, self.tablet("GET", f"{SUBMIT}/{key}", cookie=other)[0])

    def test_attendance_requires_waiter_session_before_submit(self):
        units, unit, self.products, o, _, secret = self.setup_table()
        settings = unit["base"] + "/tablet-settings"
        # Autoatendimento não substitui a sessão do garçom: sem mesa associada não há atendimento.
        self.assertIsInstance(self.ok("GET", settings)[1]["self_open"], bool)
        code, _, body = self.tablet("GET", "/v1/tablet/attendance", cookie=secret)
        self.assertEqual((200, None), (code, body["attendance"]))
        self.assertEqual(422, self.request("PUT", settings, {"self_open": "sim"}, token=self.token)[0])
        self.assertEqual(400, self.request("PUT", settings, {"self_open": True, "x": 1}, token=self.token)[0])

        # Mesmo com o autoatendimento ligado, terminal sem sessão não abre comanda.
        self.assertEqual({"self_open": True}, self.ok("PUT", settings, {"self_open": True})[1])
        code, _, body = self.submit(secret, None, [self.juice()])
        self.assertEqual((409, "attendance_required"), (code, body["error"]))
        self.assertIsNone(self.attendance(secret))
        with self.db() as connection:
            self.assertEqual(0, connection.execute("SELECT COUNT(*) FROM orders WHERE establishment_id=?",
                                                   [unit["id"]]).fetchone()[0])

        # O garçom inicia a sessão (PIN + código da mesa): a sessão não abre comanda; quem abre é o cartão.
        self.ok("POST", unit["base"] + "/tab-card-batches",
                {"prefix": "REST-", "from_number": 1, "to_number": 5, "width": 3}, status=201)
        self.attend(secret, unit)
        self.assertIsNone(self.attendance(secret))
        code, _, body = self.submit(secret, None, [self.juice()])
        self.assertEqual((422, "required_field:tab_code"), (code, body["error"]))

        def send(key, quantity, card="REST-001"):
            return self.tablet("POST", SUBMIT, {"idempotency_key": key, "attendance_id": None, "tab_code": card,
                                                "items": [self.juice(quantity)]}, cookie=secret)

        key = str(uuid.uuid4())
        code, _, created = send(key, 2)
        self.assertEqual(201, code, created)
        self.assertEqual(1800, created["total_cents"])
        order = self.order(unit, created["attendance_id"])
        self.assertEqual((unit["tables"][0]["id"], "salon", "REST-001"),
                         (order["table_id"], order["channel"], order["tab_name"]))
        # Reenvio da mesma chave (resposta perdida): mesma submissão, nada duplicado.
        code, _, replay = send(key, 2)
        self.assertEqual((200, created["id"]), (code, replay["id"]))
        # Outro envio com o mesmo cartão entra na mesma comanda, sem abrir outra.
        code, _, second = send(str(uuid.uuid4()), 1)
        self.assertEqual((201, created["attendance_id"]), (code, second["attendance_id"]))
        self.assertEqual(2700, self.order(unit, created["attendance_id"])["subtotal_cents"])
        # Um único envio de cartão = uma comanda com nome (a que o garçom abriu ao iniciar a mesa não tem cartão).
        with self.db() as connection:
            self.assertEqual(1, connection.execute("SELECT COUNT(*) FROM orders WHERE establishment_id=? "
                                                   "AND tab_card_id IS NOT NULL", [unit["id"]]).fetchone()[0])

    def test_validation_is_atomic_and_prices_come_from_server(self):
        units, unit, self.products, o, prices, secret = self.setup_table()
        order = self.open_order(unit)
        self.attend(secret, unit)
        before = self.order(unit, order["id"])
        # Segunda linha sem a pergunta obrigatória: 422 com o índice; nada da primeira é gravado.
        missing = {"product_id": self.products["BURGER"], "quantity": 1, "expected_total_cents": 3000}
        code, _, body = self.submit(secret, order["id"], [self.juice(), missing])
        self.assertEqual(422, code, body)
        self.assertTrue(body["error"].startswith("option_group_limits:"), body)
        self.assertEqual(1, body["item_index"])
        # Três adicionais num grupo de no máximo dois.
        too_many = self.burger(o, ["Bacon", "Queijo"])
        too_many["options"].append({"option_id": o["Mal passado"], "quantity": 1})
        code, _, body = self.submit(secret, order["id"], [too_many])
        self.assertEqual((422, 0), (code, body["item_index"]))
        # Campos de preço, mesa ou comanda vindos do cliente são recusados.
        forged = dict(self.juice(), unit_price_cents=1)
        self.assertEqual((400, "invalid_fields"),
                         (lambda r: (r[0], r[2]["error"]))(self.submit(secret, order["id"], [forged])))
        code, _, body = self.tablet("POST", SUBMIT, {"idempotency_key": str(uuid.uuid4()), "attendance_id": order["id"],
                                                     "table_id": unit["tables"][1]["id"], "items": [self.juice()]},
                                    cookie=secret)
        self.assertEqual(400, code, body)
        for bad in ({"quantity": 0}, {"quantity": 100}, {"note": "x" * 141}, {"expected_total_cents": -1}):
            self.assertEqual(422, self.submit(secret, order["id"], [dict(self.juice(), **bad)])[0], bad)
        self.assertEqual(422, self.submit(secret, order["id"], [self.juice()] * 51)[0])
        self.assertEqual(422, self.submit(secret, order["id"], [self.juice()], key="curta")[0])
        self.assertEqual(422, self.submit(secret, order["id"], [])[0])

        # Preço manipulado (abaixo do vigente): nada é gravado; o servidor informa o valor oficial.
        cheap = dict(self.juice(2), expected_total_cents=2)
        code, _, body = self.submit(secret, order["id"], [self.burger(o), cheap])
        self.assertEqual((409, "price_changed"), (code, body["error"]))
        self.assertEqual([{"index": 1, "expected_total_cents": 2, "total_cents": 1800, "unit_price_cents": 900}],
                         body["items"])
        self.assertEqual(before["items"], self.order(unit, order["id"])["items"])
        self.assertEqual([], self.jobs(unit))

        # Preço alterado no Desktop enquanto o produto está no carrinho: nova confirmação.
        path = f"{unit['base']}/prices/{prices['SUCO']['id']}"
        headers, price = self.ok("GET", path)
        body = {k: v for k, v in price.items() if k in ("product_id", "channel", "valid_from", "valid_until", "active")}
        self.ok("PUT", path, dict(body, amount_cents=950), headers={"If-Match": headers["ETag"]})
        code, _, body = self.submit(secret, order["id"], [self.juice()])
        self.assertEqual((409, "price_changed", 950), (code, body["error"], body["items"][0]["total_cents"]))
        # Consumidor confirma o valor novo: envio aceito pelo preço vigente.
        code, _, created = self.submit(secret, order["id"], [dict(self.juice(), expected_total_cents=950)])
        self.assertEqual((201, 950), (code, created["total_cents"]), created)

        # Produto desativado durante a seleção.
        self.ok("POST", unit["base"] + "/product-availability", {"product_id": self.products["BURGER"],
                                                                 "available": False}, status=201)
        code, _, body = self.submit(secret, order["id"], [self.juice(), self.burger(o)])
        self.assertEqual((422, "product_not_in_menu", 1), (code, body["error"], body["item_index"]))
        self.assertEqual(1, len([i for i in self.order(unit, order["id"])["items"] if i["origin"] == "tablet"]))

    def test_attendance_closed_revoked_and_isolated(self):
        units, unit, self.products, o, _, secret = self.setup_table()
        order = self.open_order(unit)
        self.attend(secret, unit)
        # A comanda acompanha o cartão dentro da filial (coberto em test-tablet-cards-api.py); em outra filial
        # o mesmo código não existe, então o terminal de lá não alcança a comanda daqui.
        beach = self.pair(self.code(units[1], self.terminal(units[1]))["code"])[0]
        beach_pin = "%06d" % (uuid.uuid4().int % 900000 + 100000)
        self.employee(units[1], beach_pin)
        self.attend(beach, units[1], pin=beach_pin)
        code, _, body = self.submit(beach, order["id"], [self.juice()])
        self.assertEqual((422, "tab_card_unknown"), (code, body["error"]))
        # Sem cookie, HTTP da rede e sem CSRF.
        self.assertEqual(401, self.submit(None, order["id"], [self.juice()])[0])
        self.assertEqual((403, "https_required"),
                         (lambda r: (r[0], r[2]["error"]))(self.submit(secret, order["id"], [self.juice()], https=False)))
        code, _, body = self.tablet("GET", "/v1/tablet/attendance", cookie=secret, https=False)
        self.assertEqual(403, code)
        body = {"idempotency_key": str(uuid.uuid4()), "attendance_id": order["id"], "items": [self.juice()]}
        code, _, _ = self.request("POST", SUBMIT, body, headers={"Cookie": "rf_terminal=" + secret,
                                                                  "X-Forwarded-Proto": "https"})
        self.assertEqual(403, code)
        # O token administrativo não envia pelo tablet.
        code, _, _ = self.request("POST", SUBMIT, body, token=self.token,
                                  headers={"X-Forwarded-Proto": "https", "X-RhemAlice-Terminal": "1"})
        self.assertEqual(401, code)

        # Comanda em fechamento: nada é incluído; reabrir permite de novo.
        self.assertEqual(201, self.submit(secret, order["id"], [self.juice()])[0])
        current = self.order(unit, order["id"])
        closed = self.ok("POST", f"{unit['base']}/orders/{order['id']}/close", {},
                         headers={"If-Match": '"%d"' % current["version"]})[1]
        self.assertEqual("closing", self.attendance(secret)["status"])
        code, _, body = self.submit(secret, order["id"], [self.juice()])
        self.assertEqual((409, "attendance_closed"), (code, body["error"]))
        self.assertEqual(len(current["items"]), len(self.order(unit, order["id"])["items"]))
        # Atendimento seguinte: requisição atrasada do atendimento anterior é recusada.
        self.ok("POST", f"{unit['base']}/orders/{order['id']}/reopen", {},
                headers={"If-Match": '"%d"' % closed["version"]})
        reopened = self.order(unit, order["id"])
        self.ok("POST", f"{unit['base']}/orders/{order['id']}/items/{current['items'][0]['id']}/cancel",
                {"reason": "teste"})
        reopened = self.order(unit, order["id"])
        self.ok("POST", f"{unit['base']}/orders/{order['id']}/cancel", {"reason": "mesa liberada"},
                headers={"If-Match": '"%d"' % reopened["version"]})
        self.assertIsNone(self.attendance(secret))
        new_order = self.open_order(unit)
        self.attend(secret, unit)
        self.assertEqual(new_order["id"], self.attendance(secret)["id"])
        # O cartão da comanda cancelada está livre: o envio com ele abre outra comanda e não toca a atual.
        code, _, body = self.submit(secret, order["id"], [self.juice()])
        self.assertEqual(201, code, body)
        self.assertNotIn(body["attendance_id"], (order["id"], new_order["id"]))
        self.assertEqual([], self.order(unit, new_order["id"])["items"])

        # Revogação durante o atendimento: o próximo envio já é recusado (e o cookie apagado).
        terminal_id = self.identity(secret)[1]["terminal_id"]
        self.ok("POST", f"{unit['terminals']}/{terminal_id}/revoke")
        code, headers, body = self.submit(secret, new_order["id"], [self.juice()])
        self.assertEqual((401, "invalid_terminal"), (code, body["error"]))
        self.assertIn("Max-Age=0", headers["Set-Cookie"])
        self.assertEqual(401, self.tablet("GET", "/v1/tablet/attendance", cookie=secret)[0])
        self.assertEqual([], self.order(unit, new_order["id"])["items"])

    def test_concurrency_double_tap_and_desktop(self):
        units, unit, self.products, o, _, secret = self.setup_table()
        order = self.open_order(unit)
        self.attend(secret, unit)
        items = [self.burger(o, ["Queijo"]), self.juice()]
        key = str(uuid.uuid4())
        with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
            results = list(pool.map(lambda _: self.submit(secret, order["id"], items, key=key)[0:3:2], range(8)))
        codes = sorted(code for code, _ in results)
        self.assertEqual(1, codes.count(201), results)
        self.assertTrue(set(codes) <= {200, 201, 503}, codes)  # 503 database_busy: o tablet repete
        self.assertEqual(1, len({body["id"] for code, body in results if code in (200, 201)}))
        self.assertEqual(4, len(self.order(unit, order["id"])["items"]))  # burger + queijo + ponto + suco
        # Um lote: uma comanda por setor (Cozinha e a de itens sem setor), sem duplicar pelo reenvio.
        self.assertEqual(["Cozinha", "Produção"], sorted(j["sector_name"] for j in self.jobs(unit)))

        # Desktop e tablet lançando ao mesmo tempo: nada se perde, linhas únicas, total coerente.
        def desktop(_):
            return self.ok("POST", f"{unit['base']}/orders/{order['id']}/items", {"product_id": self.products["SUCO"]},
                           status=201)[1]["id"]

        def tablet(_):
            return self.submit(secret, order["id"], [self.juice()])[0]

        with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
            staff = list(pool.map(desktop, range(5)))
            tablet_codes = list(pool.map(tablet, range(5)))
        self.assertEqual([201] * 5, tablet_codes)
        current = self.order(unit, order["id"])
        self.assertEqual(4 + 5 + 5, len(current["items"]))
        self.assertEqual(len(current["items"]), len({i["line"] for i in current["items"]}))
        self.assertEqual(sum(i["total_cents"] for i in current["items"]), current["subtotal_cents"])
        # Os lançamentos do garçom continuam pendentes (o envio do tablet só manda os seus itens).
        self.assertEqual(["pending"] * 5, [i["status"] for i in current["items"] if i["origin"] == "staff"])
        self.assertEqual([order["id"]] * 5, staff)

    def test_photo_conditional_cache_requires_terminal(self):
        units = self.fixture()
        _, images, _ = _Shared.cls.menu_catalog(self, units)
        secret = self.pair(self.code(units[0], self.terminal(units[0]))["code"])[0]
        menu = self.tablet("GET", "/v1/tablet/menu", cookie=secret)[2]
        url = next(i["image_url"] for i in menu["items"] if i["image_url"])
        code, headers, content = self.tablet_raw(url, secret)
        self.assertEqual(200, code)
        self.assertRegex(headers["ETag"], '^"[0-9a-f]{64}"$')
        self.assertEqual("private, no-cache", headers["Cache-Control"])
        etag = headers["ETag"]
        code, headers, content = self.conditional(url, secret, etag)
        self.assertEqual((304, b""), (code, content))
        self.assertEqual(etag, headers["ETag"])
        self.assertEqual(200, self.conditional(url, secret, '"outra"')[0])
        # Sem credencial (ou revogada), nem o 304 sai.
        self.assertEqual(401, self.conditional(url, None, etag)[0])
        terminal_id = self.identity(secret)[1]["terminal_id"]
        self.ok("POST", f"{units[0]['terminals']}/{terminal_id}/revoke")
        self.assertEqual(401, self.conditional(url, secret, etag)[0])

    def conditional(self, path, cookie, etag):
        headers = {"X-Forwarded-For": self.ip, "X-Forwarded-Proto": "https", "If-None-Match": etag}
        if cookie:
            headers["Cookie"] = "rf_terminal=" + cookie
        request = terminals.urllib.request.Request(self.url + path, headers=headers)
        try:
            response = self.opener.open(request, timeout=8)
        except terminals.urllib.error.HTTPError as error:
            response = error
        with response:
            return response.status, dict(response.headers), response.read()


if __name__ == "__main__":
    unittest.main(verbosity=2)

