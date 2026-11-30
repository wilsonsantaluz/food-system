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
    return "''" + text.replace("'", "''''") + "''"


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

body = ",\n".join(f"    '{r}'" for r in rows)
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
  ])];
end;

end.
""").replace("\n", "\r\n").encode("utf-8"))
print("ok", len(rows), "statements")
