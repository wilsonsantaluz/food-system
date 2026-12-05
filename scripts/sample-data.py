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

const
  SampleCompanyId = '{COMPANY}';

implementation

class function TSampleMigrations.All: TArray<TMigration>;
begin
  Result := [TMigration.New(1, '001_sample_restaurant', [
{body}
  ]), TMigration.New(2, '002_sample_operations', [
{ops_body}
  ])];
end;

end.
""").replace("\n", "\r\n").encode("utf-8"))
print("ok", len(rows), "statements +", len(ops), "operations")
