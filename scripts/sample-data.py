"""Generates RhemAliceFood.Infrastructure.SampleData.pas: synthetic restaurant data as a versioned
sample migration (history table sample_migrations). Applied only by `RhemAliceFood.AdminTool sample`.
Deterministic UUIDs (uuid5) keep the migration checksum stable. No users or credentials."""
import pathlib
import uuid

ROOT = pathlib.Path(__file__).resolve().parent.parent
TARGET = ROOT / "src/delphi/Infrastructure/Migrations/RhemAliceFood.Infrastructure.Migrations.SampleData.pas"
NS = uuid.UUID("6f0c1d2e-3b4a-4c5d-8e9f-0a1b2c3d4e5f")


def uid(key):
    return str(uuid.uuid5(NS, key))


def q(text):
    # SQL: valor entre aspas simples, aspas internas duplicadas. A conversão para literal
    # Pascal acontece em emit() (duplica todas as aspas da instrução inteira).
    return "'" + text.replace("'", "''") + "'"


def emit(statements):
    """Instruções como literais Pascal; cada uma quebrada em pedaços concatenados para não
    passar do limite de 1023 caracteres por linha do compilador."""
    out = []
    for statement in statements:
        chunks = [statement[i:i + 400] for i in range(0, len(statement), 400)]
        out.append("    " + " +\n    ".join("'" + c.replace("'", "''") + "'" for c in chunks))
    return ",\n".join(out)


rows = []


def insert(table, values):
    # "position" é palavra reservada no Firebird (ADR-0016).
    cols = ",".join('"POSITION"' if c == "position" else c for c in values)
    vals = ",".join(q(v) if isinstance(v, str) else ("NULL" if v is None else str(v)) for v in values.values())
    rows.append(f"INSERT INTO {table}({cols}) VALUES ({vals})")


GROUP, COMPANY = uid("group"), uid("company")
insert("economic_groups", {"id": GROUP, "name": "Grupo Sabor Brasil"})
insert("companies", {"id": COMPANY, "economic_group_id": GROUP, "name": "Restaurante Sabor da Casa"})
UNITS = {"centro": "Unidade Centro", "shopping": "Unidade Shopping"}
for key, name in UNITS.items():
    insert("establishments", {"id": uid("est-" + key), "company_id": COMPANY, "name": name, "cnpj": None})

CATEGORIES = [("entradas", "Entradas", 1), ("pratos", "Pratos principais", 2), ("bebidas", "Bebidas", 3),
              ("sobremesas", "Sobremesas", 4)]
for key, name, pos in CATEGORIES:
    insert("categories", {"id": uid("cat-" + key), "company_id": COMPANY, "name": name, "position": pos})
for code, desc in [("UN", "Unidade"), ("POR", "Porção"), ("LT", "Litro")]:
    insert("units", {"id": uid("unit-" + code), "company_id": COMPANY, "code": code, "description": desc})

PRODUCTS = [  # code, description, category, unit, price cents
    ("ENT01", "Bolinho de bacalhau (6 un.)", "entradas", "POR", 3290),
    ("ENT02", "Pastel de queijo (4 un.)", "entradas", "POR", 2490),
    ("ENT03", "Caldo de feijão", "entradas", "UN", 1890),
    ("PRA01", "Prato feito do dia", "pratos", "UN", 3200),
    ("PRA02", "Picanha grelhada com fritas", "pratos", "UN", 8990),
    ("PRA03", "Moqueca de peixe", "pratos", "UN", 7490),
    ("PRA04", "Feijoada completa", "pratos", "UN", 5990),
    ("BEB01", "Suco de laranja", "bebidas", "UN", 900),
    ("BEB02", "Refrigerante lata", "bebidas", "UN", 700),
    ("BEB03", "Água mineral", "bebidas", "UN", 500),
    ("BEB04", "Limonada suíça (1 L)", "bebidas", "LT", 1800),
    ("SOB01", "Pudim de leite", "sobremesas", "UN", 1490),
    ("SOB02", "Petit gâteau", "sobremesas", "UN", 2290),
]
for code, desc, cat, unit, _ in PRODUCTS:
    insert("products", {"id": uid("prod-" + code), "company_id": COMPANY, "code": code, "description": desc,
                        "category_id": uid("cat-" + cat), "unit_id": uid("unit-" + unit)})

START = "2026-01-01T03:00:00Z"  # 01/01/2026 00:00 em Brasília
for unit_key in UNITS:
    est = uid("est-" + unit_key)
    channels = ["salon", "delivery"] if unit_key == "centro" else ["salon"]
    for channel in channels:
        menu = uid(f"menu-{unit_key}-{channel}")
        insert("menus", {"id": menu, "company_id": COMPANY, "establishment_id": est,
                         "name": "Cardápio do salão" if channel == "salon" else "Cardápio delivery", "channel": channel})
        for pos, (code, _, _, _, cents) in enumerate(PRODUCTS):
            if channel == "delivery" and code.startswith("SOB"):
                continue  # sobremesas só no salão
            insert("menu_items", {"id": uid(f"item-{unit_key}-{channel}-{code}"), "company_id": COMPANY,
                                  "establishment_id": est, "menu_id": menu, "product_id": uid("prod-" + code), "position": pos})
            amount = cents if channel == "salon" else (cents * 110 + 50) // 100  # delivery +10%, centavos inteiros
            insert("prices", {"id": uid(f"price-{unit_key}-{channel}-{code}"), "company_id": COMPANY,
                              "establishment_id": est, "product_id": uid("prod-" + code), "channel": channel,
                              "valid_from": START, "amount_cents": amount})
insert("product_availability", {"id": uid("avail-shopping-PRA03"), "company_id": COMPANY,
                                "establishment_id": uid("est-shopping"), "product_id": uid("prod-PRA03"), "available": 0})

ROOMS = {"centro": [("salao", "Salão principal", "M", 12, 4), ("varanda", "Varanda", "V", 6, 2), ("mezanino", "Mezanino", "Z", 4, 6)],
         "shopping": [("praca", "Praça de alimentação", "P", 8, 4)]}
for unit_key, rooms in ROOMS.items():
    est = uid("est-" + unit_key)
    for pos, (key, name, prefix, count, capacity) in enumerate(rooms, start=1):
        room = uid(f"room-{unit_key}-{key}")
        insert("rooms", {"id": room, "company_id": COMPANY, "establishment_id": est, "name": name, "position": pos})
        for n in range(1, count + 1):
            insert("dining_tables", {"id": uid(f"table-{unit_key}-{key}-{n}"), "company_id": COMPANY,
                                     "establishment_id": est, "room_id": room, "identification": f"{prefix}{n:02d}",
                                     "capacity": capacity, "position": n})

# ---------------------------------------------------------------------------
# Migração 2: operação demonstrativa (depósito, políticas de estoque e vendas
# históricas dos últimos dias). Reaplicável: cada INSERT só grava o que falta.
# ---------------------------------------------------------------------------

EST = {"centro": uid("est-centro"), "shopping": uid("est-shopping")}
WAREHOUSE = {key: uid("wh-" + key) for key in EST}
OPERATOR = uid("demo-operator")
FISCAL = {"DIN": "01", "PIX": "17", "DEB": "04", "CRE": "03", "VR": "11", "VA": "10"}
PAY_METHODS = ["DIN", "PIX", "DEB", "CRE", "VR"]
PRODUCT_BY_CODE = {code: (desc, unit, cents) for code, desc, _, unit, cents in PRODUCTS}
HISTORY_DAYS = 7
ops = []


class Raw(str):
    """Expressão SQL gravada sem aspas."""


def days_ago(days, hour=None):
    value = ("(CAST(EXTRACT(YEAR FROM CURRENT_DATE - {d}) AS VARCHAR(4)) || '-' || "
             "LPAD(CAST(EXTRACT(MONTH FROM CURRENT_DATE - {d}) AS VARCHAR(2)),2,'0') || '-' || "
             "LPAD(CAST(EXTRACT(DAY FROM CURRENT_DATE - {d}) AS VARCHAR(2)),2,'0'))").format(d=days)
    return Raw(value + (" || 'T%02d:00:00Z'" % hour if hour is not None else ""))


def op_insert(table, values):
    cols, vals, key = [], [], None
    for column, value in values.items():
        cols.append('"POSITION"' if column == "position" else column)
        if isinstance(value, Raw):
            vals.append(str(value))
        elif isinstance(value, str):
            vals.append(q(value))
        elif value is None:
            vals.append("NULL")
        else:
            vals.append(str(value))
        if column == "id":
            key = value
    sql = f"INSERT INTO {table}({','.join(cols)}) SELECT {','.join(vals)} FROM RDB$DATABASE"
    if key is not None:
        sql += f" WHERE NOT EXISTS (SELECT 1 FROM {table} WHERE id = {q(key)})"
    ops.append(sql)


def op_counter(establishment, days, last):
    ops.append("UPDATE OR INSERT INTO order_counters(establishment_id, business_date, last_number) VALUES "
               f"({q(establishment)}, {days_ago(days)}, {last}) MATCHING (establishment_id, business_date)")


for key, est in EST.items():
    op_insert("stock_warehouses", {"id": WAREHOUSE[key], "company_id": COMPANY, "establishment_id": est,
                                   "code": "DEP", "name": "Depósito principal", "is_default": 1})
    for code, _, _, unit, _ in PRODUCTS:
        op_insert("stock_policies", {"id": uid(f"policy-{key}-{code}"), "company_id": COMPANY,
                                     "establishment_id": est, "product_id": uid("prod-" + code),
                                     "mode": "direct", "base_unit_id": uid("unit-" + unit),
                                     "minimum_milli": 5000, "allow_negative": 1})

ITEM_SETS = [
    [("PRA02", 1), ("BEB02", 2), ("SOB01", 1)],
    [("ENT01", 1), ("PRA04", 1), ("BEB04", 1)],
    [("PRA01", 2), ("BEB01", 2)],
    [("PRA03", 1), ("BEB03", 2), ("SOB02", 1)],
    [("ENT02", 1), ("ENT03", 1), ("BEB02", 1)],
    [("PRA02", 1), ("PRA01", 1), ("BEB03", 1)],
]
PLANS = {"centro": [("salon", "salao", 12), ("counter", None, 0), ("salon", "varanda", 6)],
         "shopping": [("salon", "praca", 8), ("salon", "praca", 8)]}

for key, est in EST.items():
    for days in range(1, HISTORY_DAYS + 1):
        for index, (channel, room, total) in enumerate(PLANS[key]):
            order_key = f"order-{key}-{days}-{index}"
            table_id = uid(f"table-{key}-{room}-{((days + index) % total) + 1}") if room else None
            items = ITEM_SETS[(days * 3 + index) % len(ITEM_SETS)]
            subtotal = sum(PRODUCT_BY_CODE[code][2] * quantity for code, quantity in items)
            op_insert("orders", {"id": uid(order_key), "company_id": COMPANY, "establishment_id": est,
                                 "business_date": days_ago(days), "order_number": index + 1, "channel": channel,
                                 "table_id": table_id, "status": "paid", "people": 2 if channel == "salon" else None,
                                 "opened_by": OPERATOR, "closed_by": OPERATOR,
                                 "opened_at": days_ago(days, 20), "closed_at": days_ago(days, 21),
                                 "paid_at": days_ago(days, 21), "subtotal_cents": subtotal,
                                 "total_cents": subtotal, "paid_cents": subtotal, "version": 3})
            for line, (code, quantity) in enumerate(items, start=1):
                description, unit, cents = PRODUCT_BY_CODE[code]
                op_insert("order_items", {"id": uid(f"item-{order_key}-{line}"), "order_id": uid(order_key),
                                          "line_number": line, "company_id": COMPANY,
                                          "product_id": uid("prod-" + code), "code": code,
                                          "description": description, "unit_code": unit, "quantity": quantity,
                                          "unit_price_cents": cents, "total_cents": cents * quantity,
                                          "status": "sent", "created_by": OPERATOR,
                                          "sent_at": days_ago(days, 20)})
            method = PAY_METHODS[(days * 2 + index) % len(PAY_METHODS)]
            op_insert("order_payments", {
                "id": uid(f"pay-{order_key}"), "order_id": uid(order_key), "amount_cents": subtotal,
                "idempotency_key": f"hist-{order_key}",
                "payment_method_id": Raw(f"(SELECT m.id FROM payment_methods m WHERE m.company_id = {q(COMPANY)}"
                                         f" AND LOWER(m.code) = {q(method.lower())})"),
                "fiscal_code": FISCAL[method], "created_by": OPERATOR})
        op_counter(est, days, len(PLANS[key]))

# ---------------------------------------------------------------------------
# Migração 3: cardápio de demonstração completo (guarnições com tamanhos e preço próprio, itens para
# compartilhar, grupos de opções e fotos). Migrações 1 e 2 ficam intactas (checksum de quem já as aplicou).
# Cada INSERT só grava o que falta; produtos novos usam códigos GUA/COM/PRB/LAN, sem colidir com cadastros manuais.
# ---------------------------------------------------------------------------
import hashlib
from PIL import Image

m3 = []


def m3_insert(table, values):
    before = len(ops)
    op_insert(table, values)
    m3.extend(ops[before:])
    del ops[before:]


for key, name, pos in [("guarnicoes", "Guarnições", 5), ("compartilhar", "Para compartilhar", 6),
                       ("lanches", "Lanches", 7)]:
    m3_insert("categories", {"id": uid("cat-" + key), "company_id": COMPANY, "name": name, "position": pos})

SIZES = [("1", "Serve até 1 pessoa"), ("2", "Serve até 2 pessoas"), ("4", "Serve de 3 a 4 pessoas")]
SIZED = [  # code, description, prices por tamanho (centavos)
    ("GUA01", "Arroz branco", (500, 800, 1400)),
    ("GUA02", "Feijão tropeiro", (700, 1200, 2000)),
    ("GUA03", "Mandioca frita", (800, 1400, 2400)),
    ("GUA04", "Batata frita", (900, 1600, 2700)),
]
PLAIN = [  # code, description, categoria, unidade, preço
    ("COM01", "Tábua de frios", "compartilhar", "POR", 6890),
    ("COM02", "Isca de peixe", "compartilhar", "POR", 5490),
    ("COM03", "Calabresa acebolada", "compartilhar", "POR", 3990),
    ("COM04", "Pastel de carne (12 un.)", "compartilhar", "POR", 4290),
    ("PRB01", "Executivo de frango grelhado", "pratos", "UN", 3490),
    ("PRB02", "Executivo de bife acebolado", "pratos", "UN", 3690),
    ("LAN01", "Hambúrguer artesanal", "lanches", "UN", 2890),
]
for code, desc, _ in SIZED:
    m3_insert("products", {"id": uid("prod-" + code), "company_id": COMPANY, "code": code, "description": desc,
                           "category_id": uid("cat-guarnicoes"), "unit_id": uid("unit-POR")})
    for pos, (skey, sname) in enumerate(SIZES, start=1):
        m3_insert("product_sizes", {"id": uid(f"size-{code}-{skey}"), "company_id": COMPANY,
                                    "product_id": uid("prod-" + code), "name": sname, "position": pos})
for code, desc, cat, unit, _ in PLAIN:
    m3_insert("products", {"id": uid("prod-" + code), "company_id": COMPANY, "code": code, "description": desc,
                           "category_id": uid("cat-" + cat), "unit_id": uid("unit-" + unit)})

for unit_key in UNITS:
    est = uid("est-" + unit_key)
    channels = ["salon", "delivery"] if unit_key == "centro" else ["salon"]
    for channel in channels:
        menu = uid(f"menu-{unit_key}-{channel}")
        factor = (lambda c: c) if channel == "salon" else (lambda c: (c * 110 + 50) // 100)
        position = 100
        for code, _, amounts in SIZED:
            position += 1
            m3_insert("menu_items", {"id": uid(f"item-{unit_key}-{channel}-{code}"), "company_id": COMPANY,
                                     "establishment_id": est, "menu_id": menu, "product_id": uid("prod-" + code),
                                     "position": position})
            for (skey, _), cents in zip(SIZES, amounts):
                m3_insert("prices", {"id": uid(f"price-{unit_key}-{channel}-{code}-{skey}"), "company_id": COMPANY,
                                     "establishment_id": est, "product_id": uid("prod-" + code), "channel": channel,
                                     "valid_from": START, "amount_cents": factor(cents),
                                     "size_id": uid(f"size-{code}-{skey}")})
        for code, _, _, _, cents in PLAIN:
            position += 1
            m3_insert("menu_items", {"id": uid(f"item-{unit_key}-{channel}-{code}"), "company_id": COMPANY,
                                     "establishment_id": est, "menu_id": menu, "product_id": uid("prod-" + code),
                                     "position": position})
            m3_insert("prices", {"id": uid(f"price-{unit_key}-{channel}-{code}"), "company_id": COMPANY,
                                 "establishment_id": est, "product_id": uid("prod-" + code), "channel": channel,
                                 "valid_from": START, "amount_cents": factor(cents)})

# Grupos de opções: (chave, pergunta, min respostas, max respostas, min qtd, max qtd, itens[(descrição, adicional)])
GROUPS = [
    ("guarnicoes", "Escolha as guarnições", 1, 2, 1, 2,
     [("Arroz", 0), ("Feijão tropeiro", 0), ("Farofa", 0), ("Batata frita", 0), ("Salada", 0)]),
    ("ponto", "Ponto da carne", 1, 1, 1, 1, [("Mal passada", 0), ("Ao ponto", 0), ("Bem passada", 0)]),
    ("adicionais", "Deseja adicionais?", 0, 3, 0, 5, [("Ovo frito", 300), ("Queijo", 400), ("Bacon", 500)]),
]
LINKS = {"PRB01": ["guarnicoes", "adicionais"], "PRB02": ["ponto", "guarnicoes", "adicionais"],
         "LAN01": ["ponto", "adicionais"]}
for key, question, min_a, max_a, min_q, max_q, items in GROUPS:
    m3_insert("option_groups", {"id": uid("grp-" + key), "company_id": COMPANY, "question": question,
                                "min_answers": min_a, "max_answers": max_a, "min_quantity": min_q,
                                "max_quantity": max_q})
    for pos, (description, extra) in enumerate(items, start=1):
        m3_insert("option_group_items", {"id": uid(f"opt-{key}-{pos}"), "company_id": COMPANY,
                                         "option_group_id": uid("grp-" + key), "description": description,
                                         "additional_cents": extra, "included": 1 if extra == 0 else 0,
                                         "position": pos})
for code, keys in LINKS.items():
    for pos, key in enumerate(keys, start=1):
        m3_insert("product_option_groups", {"id": uid(f"link-{code}-{key}"), "company_id": COMPANY,
                                            "product_id": uid("prod-" + code), "option_group_id": uid("grp-" + key),
                                            "position": pos})

# Fotos (assets/demo-images/<CÓDIGO>.jpg): só entram no produto que ainda não tem imagem. O AdminTool copia
# o arquivo para <banco>\images\<id>.bin; a tabela guarda tamanho, dimensões e SHA-256.
IMAGES_DIR = ROOT / "assets" / "demo-images"
IMAGE_FILES = []  # (id, código)
image_ops = {}
for photo in sorted(IMAGES_DIR.glob("*.jpg")):
    code = photo.stem
    data = photo.read_bytes()
    with Image.open(photo) as image:
        width, height = image.size
    image_id = uid("img-" + code)
    IMAGE_FILES.append((image_id, code))
    ops.append("INSERT INTO product_images(id,company_id,product_id,media_type,byte_size,width,height,sha256,"
               f"\"POSITION\",created_at) SELECT {q(image_id)},{q(COMPANY)},{q(uid('prod-' + code))},'image/jpeg',"
               f"{len(data)},{width},{height},{q(hashlib.sha256(data).hexdigest())},0,'2026-01-01T03:00:00.000Z' "
               f"FROM RDB$DATABASE WHERE EXISTS (SELECT 1 FROM products WHERE id = {q(uid('prod-' + code))}) "
               f"AND NOT EXISTS (SELECT 1 FROM product_images WHERE id = {q(image_id)} "
               f"OR product_id = {q(uid('prod-' + code))})")
    image_ops[code] = ops.pop()
M4_CODES = {"CAM01", "PIZ01"}  # produtos criados na migração 4: a foto entra nela (o produto precisa já existir)
m3.extend(stmt for code, stmt in image_ops.items() if code not in M4_CODES)
m3_body = emit(m3)
image_consts = ",\n".join(f"    (Id: '{i}'; Code: '{c}')" for i, c in IMAGE_FILES)

# ---------------------------------------------------------------------------
# Migração 4: porção de camarão com grade (4, 8 e 12) e pizzaria (tamanho, sabores, borda e molhos), para
# apresentar o produto a restaurantes e pizzarias. Mesmo padrão da migração 3: só grava o que falta.
# ---------------------------------------------------------------------------
m4 = []


def m4_insert(table, values):
    before = len(ops)
    op_insert(table, values)
    m4.extend(ops[before:])
    del ops[before:]


m4_insert("categories", {"id": uid("cat-pizzas"), "company_id": COMPANY, "name": "Pizzas", "position": 8})
SIZED4 = [  # código, descrição, categoria, [(chave, nome, centavos)]
    ("CAM01", "Porção de camarão", "pratos",
     [("4", "4 camarões", 3800), ("8", "8 camarões", 6800), ("12", "12 camarões", 9800)]),
    ("PIZ01", "Pizza", "pizzas",
     [("p", "Pequena (4 fatias)", 3490), ("m", "Média (6 fatias)", 4890), ("g", "Grande (8 fatias)", 6290)]),
]
for code, desc, cat, sizes in SIZED4:
    m4_insert("products", {"id": uid("prod-" + code), "company_id": COMPANY, "code": code, "description": desc,
                           "category_id": uid("cat-" + cat), "unit_id": uid("unit-POR" if code == "CAM01" else "unit-UN")})
    for pos, (skey, sname, _) in enumerate(sizes, start=1):
        m4_insert("product_sizes", {"id": uid(f"size-{code}-{skey}"), "company_id": COMPANY,
                                    "product_id": uid("prod-" + code), "name": sname, "position": pos})
for unit_key in UNITS:
    est = uid("est-" + unit_key)
    for channel in (["salon", "delivery"] if unit_key == "centro" else ["salon"]):
        menu = uid(f"menu-{unit_key}-{channel}")
        factor = (lambda c: c) if channel == "salon" else (lambda c: (c * 110 + 50) // 100)
        for position, (code, _, _, sizes) in enumerate(SIZED4, start=200):
            m4_insert("menu_items", {"id": uid(f"item-{unit_key}-{channel}-{code}"), "company_id": COMPANY,
                                     "establishment_id": est, "menu_id": menu, "product_id": uid("prod-" + code),
                                     "position": position})
            for skey, _, cents in sizes:
                m4_insert("prices", {"id": uid(f"price-{unit_key}-{channel}-{code}-{skey}"), "company_id": COMPANY,
                                     "establishment_id": est, "product_id": uid("prod-" + code), "channel": channel,
                                     "valid_from": START, "amount_cents": factor(cents),
                                     "size_id": uid(f"size-{code}-{skey}")})
GROUPS4 = [
    ("preparo-camarao", "Como deseja o preparo?", 1, 1, 1, 1,
     [("Alho e óleo", 0), ("À milanesa", 0), ("Empanado no coco", 0)]),
    ("sabores", "Escolha até 2 sabores", 1, 2, 1, 2,
     [("Mussarela", 0), ("Calabresa", 0), ("Portuguesa", 0), ("Frango com catupiry", 0),
      ("Quatro queijos", 400), ("Filé com cheddar", 1000), ("Camarão", 1200)]),
    ("borda", "Deseja borda recheada?", 0, 1, 0, 1, [("Catupiry", 800), ("Cheddar", 800), ("Chocolate", 1000)]),
    ("molhos", "Molhos extras", 0, 3, 0, 3,
     [("Molho de alho", 200), ("Barbecue", 200), ("Pimenta da casa", 200), ("Maionese temperada", 200)]),
]
for key, question, min_a, max_a, min_q, max_q, items in GROUPS4:
    m4_insert("option_groups", {"id": uid("grp-" + key), "company_id": COMPANY, "question": question,
                                "min_answers": min_a, "max_answers": max_a, "min_quantity": min_q,
                                "max_quantity": max_q})
    for pos, (description, extra) in enumerate(items, start=1):
        m4_insert("option_group_items", {"id": uid(f"opt-{key}-{pos}"), "company_id": COMPANY,
                                         "option_group_id": uid("grp-" + key), "description": description,
                                         "additional_cents": extra, "included": 1 if extra == 0 else 0,
                                         "position": pos})
for code, keys in {"CAM01": ["preparo-camarao"], "PIZ01": ["sabores", "borda", "molhos"]}.items():
    for pos, key in enumerate(keys, start=1):
        m4_insert("product_option_groups", {"id": uid(f"link-{code}-{key}"), "company_id": COMPANY,
                                            "product_id": uid("prod-" + code), "option_group_id": uid("grp-" + key),
                                            "position": pos})
m4.extend(stmt for code, stmt in image_ops.items() if code in M4_CODES)
m4_body = emit(m4)
m5_body = emit([  # migração 5: textos de venda (composição) exibidos no cardápio do tablet
    "UPDATE products SET composition = " + q(text) + " WHERE id = " + q(uid("prod-" + code))
    + " AND composition IS NULL"
    for code, text in [
        ("ENT01", "Seis bolinhos dourados de bacalhau do Porto com batata e salsa, crocantes por fora e macios por dentro. Acompanham molho tártaro da casa."),
        ("ENT02", "Quatro pastéis fritos na hora, massa fina e sequinha, recheados com muito queijo mussarela derretido. Servidos bem quentinhos."),
        ("ENT03", "Caldo cremoso de feijão carioca batido com bacon, calabresa e cheiro-verde. Vem com torradas e fica ótimo para começar."),
        ("PRA01", "O prato do dia da casa: arroz soltinho, feijão caseiro, farofa, salada fresca e a carne escolhida pelo chef. Feito na hora, bem servido."),
        ("PRA02", "Picanha grelhada no ponto da sua preferência, fatiada na hora, com fritas douradas, vinagrete e farofa de ovos. Serve bem duas pessoas."),
        ("PRA03", "Moqueca capixaba de peixe fresco com pimentões, tomate, coentro e leite de coco, cozida na panela de barro. Acompanha arroz e pirão."),
        ("PRA04", "Feijoada completa com feijão preto cozido por horas, carnes selecionadas, linguiça e bacon. Acompanha arroz, couve, farofa e laranja."),
        ("BEB01", "Suco de laranja espremido na hora, sem adição de açúcar e bem gelado."),
        ("BEB02", "Refrigerante em lata de 350 ml, servido gelado."),
        ("BEB03", "Água mineral sem gás, garrafa de 500 ml, servida gelada."),
        ("BEB04", "Limão batido com leite condensado e gelo: cremoso, refrescante e na medida certa. Jarra de 1 litro que serve bem duas pessoas."),
        ("SOB01", "Pudim de leite condensado cremoso, sem furinhos, com calda de caramelo dourada. Receita da casa."),
        ("SOB02", "Bolinho quente de chocolate com o centro derretendo, servido com sorvete de creme. Sai do forno na hora, leva uns 12 minutos."),
        ("GUA01", "Arroz branco soltinho, feito na hora com alho e um fio de óleo. Escolha o tamanho conforme o número de pessoas."),
        ("GUA02", "Feijão tropeiro mineiro com bacon, linguiça, farinha de mandioca, ovos e couve. Tradicional, bem temperado e servido quentinho."),
        ("GUA03", "Mandioca frita sequinha e dourada, macia por dentro e crocante por fora, com sal na medida."),
        ("GUA04", "Batatas fritas crocantes por fora e macias por dentro, sequinhas e bem quentes, salgadas na medida."),
        ("COM01", "Tábua farta de frios: presunto, salame, queijo prato, queijo minas, azeitonas e tomatinhos, com torradas. Ótima para dividir."),
        ("COM02", "Iscas de peixe empanadas e fritas na hora, crocantes e suculentas, com limão e molho tártaro."),
        ("COM03", "Calabresa fatiada e salteada com muita cebola até dourar, servida na chapa quente com pão italiano."),
        ("COM04", "Doze pastéis de carne moída temperada, fritos na hora, massa leve e crocante. Perfeito para dividir com a mesa."),
        ("PRB01", "Peito de frango grelhado e suculento, temperado com ervas, com arroz, feijão, batata sauté e salada. Prato executivo servido rápido."),
        ("PRB02", "Bife acebolado macio e bem temperado, com arroz, feijão, batata frita e salada. Prato executivo completo e bem servido."),
        ("LAN01", "Hambúrguer artesanal de 180 g, pão brioche macio, queijo derretido, alface, tomate e molho da casa. Acompanha batata frita."),
        ("CAM01", "Camarões graúdos limpos e preparados na hora, crocantes ou ao alho e óleo conforme sua escolha, com limão. Escolha 4, 8 ou 12 unidades."),
        ("PIZ01", "Massa artesanal de fermentação lenta, molho de tomate fresco e queijo mussarela de verdade, assada no forno. Monte com até 2 sabores."),
    ]
])

m6_body = emit([  # migração 6: cartões-comanda REST-001..REST-020 em cada unidade (o tablet e o PDV exigem comanda)
    "INSERT INTO tab_cards(id, company_id, establishment_id, code, code_key) SELECT "
    + ", ".join([q(uid(f"card-{unit_key}-{n}")), q(COMPANY), q(uid("est-" + unit_key)), q(f"REST-{n:03d}"), q(f"REST{n}")])
    + " FROM RDB$DATABASE WHERE NOT EXISTS (SELECT 1 FROM tab_cards WHERE establishment_id = "
    + q(uid("est-" + unit_key)) + " AND code_key = " + q(f"REST{n}") + ")"
    for unit_key in UNITS for n in range(1, 21)
])

body = emit(rows)
ops_body = emit(ops)
TARGET.write_bytes(("﻿" + f"""unit RhemAliceFood.Infrastructure.Migrations.SampleData;

// GERADO por scripts\\sample-data.py - não editar manualmente.
// Dados SINTÉTICOS de um restaurante de exemplo (empresa, filiais, catálogo, cardápios,
// preços, ambientes e mesas) como migração versionada de exemplo. Histórico próprio em
// sample_migrations: nunca interfere nas migrações de produção. Aplicada somente por
// "RhemAliceFood.AdminTool sample". Não cria usuários nem credenciais.

interface

uses
  RhemAliceFood.Infrastructure.Migrations.Runner;

type
  TSampleMigrations = class
  public
    class function All: TArray<TMigration>; static;
  end;

type
  TSampleImage = record
    Id, Code: string;
  end;

const
  SampleCompanyId = '{COMPANY}';
  // Fotos de demonstração: <pasta demo-images>\\<Code>.jpg vira <banco>\\images\\<Id>.bin.
  SampleImages: array[0..{len(IMAGE_FILES)-1}] of TSampleImage = (
{image_consts});

implementation

class function TSampleMigrations.All: TArray<TMigration>;
begin
  Result := [TMigration.New(1, '001_sample_restaurant', [
{body}
  ]), TMigration.New(2, '002_sample_operations', [
{ops_body}
  ]), TMigration.New(3, '003_sample_menu_options', [
{m3_body}
  ]), TMigration.New(4, '004_sample_pizzaria_camarao', [
{m4_body}
  ]), TMigration.New(5, '005_sample_composition', [
{m5_body}
  ]), TMigration.New(6, '006_sample_tab_cards', [
{m6_body}
  ])];
end;

end.
""").replace("\n", "\r\n").encode("utf-8"))
print("ok", len(rows), "statements +", len(ops), "operations +", len(m3), "menu/options")
