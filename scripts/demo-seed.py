"""Idempotent demo data for RhemAlice-Food through the real API (never SQL).

Run by scripts/demo.ps1 against the DEMO database only. Creates what is missing, matching
records by natural keys (names, codes, logins). It never updates or deletes existing records,
so data entered manually by the owner is preserved. All data is fictitious.

Environment:
  RHEMALICE_FOOD_DEMO_URL        API base URL (http://127.0.0.1:<port>)
  RHEMALICE_FOOD_DEMO_LOGIN      administrator login created by the demo bootstrap
  RHEMALICE_FOOD_DEMO_PASSWORD   administrator password (also used for the demo users)
  RHEMALICE_FOOD_DEMO_IMAGES     folder with <PRODUCT CODE>.png illustrations (optional)
"""
import base64
import datetime
import json
import os
import pathlib
import re
import sys
import urllib.error
import urllib.parse
import urllib.request

URL = os.environ["RHEMALICE_FOOD_DEMO_URL"].rstrip("/")
LOGIN = os.environ["RHEMALICE_FOOD_DEMO_LOGIN"]
PASSWORD = os.environ["RHEMALICE_FOOD_DEMO_PASSWORD"]
IMAGES = pathlib.Path(os.environ.get("RHEMALICE_FOOD_DEMO_IMAGES", ""))
START = "2026-01-01T03:00:00Z"  # 01/01/2026 00:00 em Brasília
created = {}


class ApiError(Exception):
    pass


def call(method, path, body=None, token=None, version=None):
    data = None
    headers = {"Accept": "application/json"}
    if body is not None:
        data = json.dumps(body).encode("utf-8")
        headers["Content-Type"] = "application/json; charset=utf-8"
    if token:
        headers["Authorization"] = "Bearer " + token
    if version is not None:
        headers["If-Match"] = '"%d"' % version
    request = urllib.request.Request(URL + path, data=data, method=method, headers=headers)
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            raw = response.read()
            return json.loads(raw) if raw else None
    except urllib.error.HTTPError as error:
        raise ApiError(f"{method} {path} -> {error.code} {error.read().decode('utf-8', 'replace')}") from None


def count(kind):
    created[kind] = created.get(kind, 0) + 1


def list_all(token, path):
    items, page = [], 1
    sep = "&" if "?" in path else "?"
    while True:
        result = call("GET", f"{path}{sep}page={page}&page_size=100", token=token)
        items += result["data"]
        if len(items) >= result["meta"]["total"] or not result["data"]:
            return items
        page += 1


def ensure(token, path, match, body, kind):
    for item in list_all(token, path):
        if match(item):
            return item
    count(kind)
    item = call("POST", path, body, token)
    item["_created_now"] = True
    return item


def by_name(name):
    return lambda item: item.get("name", "").lower() == name.lower()


GROUP = "Grupo Sabor Brasil"
COMPANIES = [("Restaurante Sabor da Casa", ["Unidade Centro", "Unidade Shopping", "Unidade Praia"]),
             ("Sabor Express Lanches", ["Quiosque Aeroporto"])]
CATEGORIES = [("Entradas", 1), ("Pratos principais", 2), ("Bebidas", 3), ("Sobremesas", 4),
              ("Grelhados", 5), ("Massas", 6), ("Saladas", 7), ("Cafés", 8), ("Porções", 9)]
UNITS = [("UN", "Unidade"), ("POR", "Porção"), ("LT", "Litro"), ("KG", "Quilograma"), ("GAR", "Garrafa")]
PRODUCTS = [  # code, description, category, unit, price (cents)
    ("ENT01", "Bolinho de bacalhau (6 un.)", "Entradas", "POR", 3290),
    ("ENT02", "Pastel de queijo (4 un.)", "Entradas", "POR", 2490),
    ("ENT03", "Caldo de feijão", "Entradas", "UN", 1890),
    ("PRA01", "Prato feito do dia", "Pratos principais", "UN", 3200),
    ("PRA02", "Picanha grelhada com fritas", "Pratos principais", "UN", 8990),
    ("PRA03", "Moqueca de peixe", "Pratos principais", "UN", 7490),
    ("PRA04", "Feijoada completa", "Pratos principais", "UN", 5990),
    ("BEB01", "Suco de laranja", "Bebidas", "UN", 900),
    ("BEB02", "Refrigerante lata", "Bebidas", "UN", 700),
    ("BEB03", "Água mineral", "Bebidas", "UN", 500),
    ("BEB04", "Limonada suíça (1 L)", "Bebidas", "LT", 1800),
    ("SOB01", "Pudim de leite", "Sobremesas", "UN", 1490),
    ("SOB02", "Petit gâteau", "Sobremesas", "UN", 2290),
    ("GRL01", "Picanha na brasa", "Grelhados", "POR", 11900),
    ("GRL02", "Fraldinha ao chimichurri", "Grelhados", "POR", 8900),
    ("GRL03", "Frango grelhado com legumes", "Grelhados", "UN", 4590),
    ("MAS01", "Lasanha à bolonhesa", "Massas", "UN", 5490),
    ("MAS02", "Espaguete ao sugo", "Massas", "UN", 3990),
    ("MAS03", "Risoto de cogumelos", "Massas", "UN", 6290),
    ("SAL01", "Salada Caesar", "Saladas", "UN", 3690),
    ("SAL02", "Salada caprese", "Saladas", "UN", 3490),
    ("CAF01", "Café expresso", "Cafés", "UN", 690),
    ("CAF02", "Cappuccino", "Cafés", "UN", 1190),
    ("BEB05", "Cerveja long neck", "Bebidas", "GAR", 1290),
    ("BEB06", "Água com gás", "Bebidas", "UN", 600),
    ("SOB03", "Brownie com sorvete", "Sobremesas", "UN", 2490),
    ("SOB04", "Mousse de maracujá", "Sobremesas", "UN", 1690),
    ("SOB05", "Torta de limão", "Sobremesas", "UN", 1890),
    ("POR01", "Batata frita", "Porções", "POR", 2890),
    ("POR02", "Mandioca frita", "Porções", "POR", 2690),
]
# establishment -> rooms (name, prefix, tables, seats, active)
ROOMS = {
    "Unidade Centro": [("Salão principal", "M", 24, 4, True), ("Varanda", "V", 6, 2, True), ("Mezanino", "Z", 4, 6, True),
                       ("Espaço VIP", "VIP", 8, 6, True), ("Salão de eventos", "E", 16, 8, False)],
    "Unidade Shopping": [("Praça de alimentação", "P", 18, 4, True), ("Deck", "D", 6, 4, True)],
    "Unidade Praia": [("Quiosque", "Q", 10, 4, True), ("Pé na areia", "A", 12, 4, True)],
    "Quiosque Aeroporto": [("Balcão", "B", 8, 2, True)],
}
MENUS = {  # establishment -> [(name, channel, price factor %)]
    "Unidade Centro": [("Cardápio do salão", "salon", 100), ("Cardápio delivery", "delivery", 110)],
    "Unidade Shopping": [("Cardápio do salão", "salon", 105)],
    "Unidade Praia": [("Cardápio de verão", "salon", 110)],
}
ROLES = [  # name, scope, wanted permission codes
    ("Gerente de loja", "company", ["catalog.read", "catalog.write", "menus.read", "menus.write", "prices.read",
                                     "prices.write", "floor.read", "floor.write", "establishments.read", "users.read"]),
    ("Atendente de salão", "establishment", ["floor.read", "catalog.read", "menus.read", "prices.read"]),
    ("Caixa", "establishment", ["catalog.read", "prices.read", "menus.read"]),
]
USERS = [  # login, display name, role, establishment (None = empresa)
    ("ana.gerente", "Ana Souza", "Gerente de loja", None),
    ("bruno.atendente", "Bruno Lima", "Atendente de salão", "Unidade Centro"),
    ("carla.caixa", "Carla Mendes", "Caixa", "Unidade Shopping"),
    ("diego.atendente", "Diego Ramos", "Atendente de salão", "Unidade Praia"),
]
# Operação de HOJE (histórico dos dias anteriores vem da migração de exemplo).
# channel, mesa, produtos, forma de pagamento (None = comanda deixada aberta).
TODAY_ORDERS = {
    "Unidade Centro": [
        ("salon", "M01", ["ENT01", "ENT02", "PRA01", "PRA02", "PRA03", "PRA04", "GRL01", "GRL02",
                          "MAS01", "MAS02"], "PIX"),
        ("counter", None, ["SAL01", "SAL02", "CAF01", "CAF02", "BEB05", "BEB06", "POR01", "POR02",
                           "SOB03", "SOB04"], "DIN"),
        ("salon", "V06", ["ENT01", "BEB02"], None),
    ],
    "Unidade Shopping": [
        ("salon", "P01", ["ENT03", "BEB01", "BEB03", "BEB04", "GRL03", "MAS03", "SOB01", "SOB02",
                          "SOB05", "BEB02"], "DEB"),
        ("salon", "P02", ["PRA01", "BEB02"], None),
    ],
}


def operations(token, establishments, company_ids, products):
    """Estoque, caixa e comandas de hoje nos pontos que têm depósito padrão."""
    main_company = company_ids[COMPANIES[0][0]]
    methods = {m["code"].upper(): m["id"] for m in
               list_all(token, f"/v1/companies/{main_company}/payment-methods?active=true")}
    products_by_code = {code: products[code] for code, *_ in PRODUCTS if code in products}
    for unit_name, orders in TODAY_ORDERS.items():
        establishment = establishments.get(unit_name)
        if not establishment or not products_by_code:
            continue
        est = "/v1/establishments/" + establishment["id"]
        warehouses = call("GET", est + "/stock-warehouses?page_size=100&active=true", token=token)["data"]
        warehouse = next((w for w in warehouses if w.get("is_default")), warehouses[0] if warehouses else None)
        if warehouse is None:
            continue  # sem depósito (ex.: unidade criada só para demonstração visual)
        slug = re.sub(r"[^a-z0-9]+", "-", unit_name.lower()).strip("-")
        receive_stock(token, est, warehouse, slug, products_by_code)
        open_cash(token, est)
        create_today_orders(token, est, slug, orders, products_by_code, methods)


def receive_stock(token, est, warehouse, slug, products_by_code):
    lines = []
    for code, _, _, _, cents in PRODUCTS:
        product = products_by_code.get(code)
        if product:
            lines.append({"product_id": product["id"], "unit_id": product["unit_id"],
                          "quantity_milli": 20000, "unit_cost_cents": max(50, cents * 40 // 100)})
    try:
        call("POST", est + "/stock/receipts", {
            "warehouse_id": warehouse["id"], "supplier_name": "Distribuidora Demo",
            "document": "NF-DEMO", "idempotency_key": "demo-stock-" + slug, "lines": lines}, token)
        count("entradas de estoque")
    except ApiError as error:
        if "-> 409" not in str(error):  # entrada já lançada em execução anterior
            raise


def open_cash(token, est):
    try:
        call("POST", est + "/cash-sessions", {"opening_cents": 20000,
                                              "note": "Abertura demonstrativa"}, token)
        count("caixas abertos")
    except ApiError as error:
        if "-> 409" not in str(error):  # caixa já aberto
            raise


def create_today_orders(token, est, slug, plans, products_by_code, methods):
    today = datetime.date.today().isoformat()
    existing = call("GET", est + "/orders?limit=200", token=token)["data"]
    if any(order.get("business_date") == today for order in existing):
        return  # a operação de hoje já foi semeada
    tables = {t["identification"].upper(): t["id"] for t in list_all(token, est + "/tables")}
    paid = 0
    for channel, table, codes, method in plans:
        body = {"channel": channel}
        if table:
            body["table_id"] = tables[table]
            body["people"] = 2
        order = call("POST", est + "/orders", body, token)
        for code in codes:
            product = products_by_code.get(code)
            if product:
                call("POST", f"{est}/orders/{order['id']}/items",
                     {"product_id": product["id"], "quantity": 1}, token)
        count("comandas")
        if method is None:
            continue  # comanda aberta mantém a ocupação visível no salão
        fresh = call("GET", f"{est}/orders/{order['id']}", token=token)
        call("POST", f"{est}/orders/{order['id']}/close", {"service_fee": False}, token, fresh["version"])
        fresh = call("GET", f"{est}/orders/{order['id']}", token=token)
        payment_method_id = methods.get(method)
        if not payment_method_id or fresh["balance_cents"] <= 0:
            continue
        paid += 1
        call("POST", f"{est}/orders/{order['id']}/payments", {
            "payment_method_id": payment_method_id, "amount_cents": fresh["balance_cents"],
            "idempotency_key": f"demo-{slug}-{paid}-{order['id'][:8]}"}, token)


def main():
    if IMAGES.name and not IMAGES.is_dir():
        raise SystemExit(f"Pasta de ilustrações inexistente: {IMAGES}")
    token = call("POST", "/v1/sessions", {"login": LOGIN, "password": PASSWORD})["token"]
    try:
        seed(token)
    finally:
        call("DELETE", "/v1/sessions/current", token=token)
    summary = ", ".join(f"{k}: {v}" for k, v in sorted(created.items())) or "nada novo (base já completa)"
    print("Demonstração atualizada. Criados -> " + summary)


def seed(token):
    group = ensure(token, "/v1/economic-groups", by_name(GROUP), {"name": GROUP}, "grupos")
    establishments = {}
    company_ids = {}
    for company_name, units in COMPANIES:
        company = ensure(token, "/v1/companies", by_name(company_name),
                         {"name": company_name, "economic_group_id": group["id"]}, "empresas")
        company_ids[company_name] = company["id"]
        for unit in units:
            establishments[unit] = ensure(
                token, "/v1/establishments",
                lambda e, u=unit, c=company["id"]: e["name"].lower() == u.lower() and e["company_id"] == c,
                {"name": unit, "company_id": company["id"], "cnpj": None}, "estabelecimentos")

    main_company = company_ids[COMPANIES[0][0]]
    base = "/v1/companies/" + main_company
    categories = {name: ensure(token, base + "/categories", by_name(name), {"name": name, "position": pos}, "categorias")
                  for name, pos in CATEGORIES}
    units = {code: ensure(token, base + "/units", lambda u, c=code: u["code"].lower() == c.lower(),
                          {"code": code, "description": desc}, "unidades") for code, desc in UNITS}
    products = {}
    for code, description, category, unit, _ in PRODUCTS:
        products[code] = ensure(token, base + "/products", lambda p, c=code: p["code"].lower() == c.lower(),
                                {"code": code, "description": description, "category_id": categories[category]["id"],
                                 "unit_id": units[unit]["id"]}, "produtos")
        image = IMAGES / f"{code}.png" if IMAGES.name else None
        if image and image.exists():
            path = f"{base}/products/{products[code]['id']}/images"
            if call("GET", path, token=token)["meta"]["total"] == 0:
                call("POST", path, {"media_type": "image/png",
                                    "data_base64": base64.b64encode(image.read_bytes()).decode()}, token)
                count("imagens")

    for unit_name, menus in MENUS.items():
        est = "/v1/establishments/" + establishments[unit_name]["id"]
        prices = list_all(token, est + "/prices")
        priced = {(p["product_id"], p["channel"]) for p in prices}
        for menu_name, channel, factor in menus:
            menu = ensure(token, est + "/menus", lambda m, n=menu_name, ch=channel: m["name"].lower() == n.lower()
                          and m["channel"] == ch, {"name": menu_name, "channel": channel}, "cardápios")
            items = {i["product_id"] for i in list_all(token, est + "/menu-items") if i["menu_id"] == menu["id"]}
            for position, (code, _, category, _, cents) in enumerate(PRODUCTS):
                if channel == "delivery" and category in ("Sobremesas", "Cafés"):
                    continue  # itens que não viajam bem ficam só no salão
                product_id = products[code]["id"]
                if product_id not in items:
                    call("POST", est + "/menu-items", {"menu_id": menu["id"], "product_id": product_id,
                                                       "position": position}, token)
                    count("itens de cardápio")
                if (product_id, channel) not in priced:
                    amount = (cents * factor + 50) // 100
                    call("POST", est + "/prices", {"product_id": product_id, "channel": channel,
                                                   "valid_from": START, "amount_cents": amount}, token)
                    priced.add((product_id, channel))
                    count("preços")

    for unit_name, rooms in ROOMS.items():
        est = "/v1/establishments/" + establishments[unit_name]["id"]
        tables = list_all(token, est + "/tables")
        for position, (room_name, prefix, total, seats, active) in enumerate(rooms, start=1):
            room = ensure(token, est + "/rooms", by_name(room_name), {"name": room_name, "position": position}, "ambientes")
            existing = {t["identification"].lower() for t in tables if t["room_id"] == room["id"]}
            for n in range(1, total + 1):
                ident = f"{prefix}{n:02d}"
                if ident.lower() not in existing:
                    call("POST", est + "/tables", {"room_id": room["id"], "identification": ident,
                                                   "capacity": seats, "position": n}, token)
                    count("mesas")
            if not active and room.get("_created_now"):
                # Ambiente demonstrativo inativo: somente quando criado agora (não altera escolhas do proprietário).
                fresh = call("GET", f"{est}/rooms/{room['id']}", token=token)
                call("PUT", f"{est}/rooms/{room['id']}", {"name": room_name, "position": position, "active": False},
                     token, fresh["version"])
                count("ambientes inativados")

    codes = {p["code"] for p in call("GET", "/v1/permissions", token=token)["data"]}
    roles = {}
    existing_roles = list_all(token, "/v1/roles")
    for name, scope, wanted in ROLES:
        found = [r for r in existing_roles if r["name"].lower() == name.lower()]
        if found:
            roles[name] = found[0]
            continue
        permissions = [c for c in wanted if c in codes]
        while True:
            try:
                roles[name] = call("POST", "/v1/roles", {"name": name, "scope_kind": scope, "company_id": main_company,
                                                         "permissions": permissions}, token)
                count("perfis")
                break
            except ApiError as error:
                # A API recusa permissões fora do escopo do perfil: remove a indicada e tenta de novo.
                match = re.search(r"permission_scope_mismatch:([\w.]+)", str(error))
                if not match or match.group(1) not in permissions:
                    raise
                permissions.remove(match.group(1))
    for login, display, role, unit in USERS:
        found = [u for u in list_all(token, "/v1/users?q=" + urllib.parse.quote(login)) if u["login"] == login]
        if found:
            user = found[0]
        else:
            user = call("POST", "/v1/users", {"login": login, "display_name": display, "password": PASSWORD}, token)
            count("usuários")
        bindings = call("GET", f"/v1/users/{user['id']}/bindings", token=token)["data"]
        if not any(b["role_id"] == roles[role]["id"] for b in bindings):
            body = {"user_id": user["id"], "role_id": roles[role]["id"]}
            if unit:
                body["establishment_id"] = establishments[unit]["id"]
            call("POST", "/v1/role-bindings", body, token)
            count("vínculos")

    operations(token, establishments, company_ids, products)


if __name__ == "__main__":
    try:
        main()
    except ApiError as error:
        print("Falha na API: " + str(error), file=sys.stderr)
        sys.exit(1)
