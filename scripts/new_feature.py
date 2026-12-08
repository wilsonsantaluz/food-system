"""Cria a parte do servidor de um cadastro por filial, copiando a fatia de ambientes (Floor.Room).

Uso: python scripts/new_feature.py --name Brand --plural Brands [--dry-run]

Gera domínio, casos de uso, repositório, contratos, controller e módulo, registra nos projetos
e no Bootstrap. Campos iniciais: nome e posição. Migração, permissões, testes e tela são manuais.
"""
import argparse
import re
import sys
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src" / "delphi"
BOM = b"\xef\xbb\xbf"

TEMPLATES = (
    ("Domain", "Room"),
    ("Application", "RoomPorts"),
    ("Application", "ListRooms"),
    ("Application", "GetRoom"),
    ("Application", "CreateRoom"),
    ("Application", "UpdateRoom"),
    ("Application", "DeleteRoom"),
    ("Infrastructure", "RoomRepository"),
    ("Api", "RoomContracts"),
    ("Api", "RoomsController"),
)

MODULE = """unit RhemAliceFood.Api.{plural}.Module;

// Composição da feature {plural}: cada caso de uso nasce por requisição, com conexão própria.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  T{plural}Module = class
  public
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Infrastructure.Core.Database,
  RhemAliceFood.Infrastructure.Organization.ScopeDirectory, RhemAliceFood.Infrastructure.Organization.Authorizer,
  RhemAliceFood.Application.{plural}.{name}Ports, RhemAliceFood.Infrastructure.{plural}.{name}Repository,
  RhemAliceFood.Application.{plural}.List{plural}, RhemAliceFood.Application.{plural}.Get{name},
  RhemAliceFood.Application.{plural}.Create{name}, RhemAliceFood.Application.{plural}.Update{name},
  RhemAliceFood.Application.{plural}.Delete{name};

procedure Add{name}Case(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: T{name}UseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, T{name}Repository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

class function T{plural}Module.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Context: TModuleContext;
begin
  Context := AContext;
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      Add{name}Case(ARequest, Context, TList{plural});
      Add{name}Case(ARequest, Context, TGet{name});
      Add{name}Case(ARequest, Context, TCreate{name});
      Add{name}Case(ARequest, Context, TUpdate{name});
      Add{name}Case(ARequest, Context, TDelete{name});
    end;
end;

end.
"""


def rename(text, name, plural):
    lower = plural.lower()
    text = text.replace("floor.", lower + ".").replace("Floor", plural)
    text = text.replace("'rooms", "'" + lower).replace("/rooms", "/" + lower)
    text = text.replace("Rooms", plural).replace("Room", name)
    text = text.replace("de ambiente", "de " + name).replace("// Ambiente.", "// %s." % name)
    return re.sub(r"\['\{[0-9A-F-]{36}\}'\]", lambda _: "['{%s}']" % str(uuid.uuid4()).upper(), text)


def insert_before(path, marker, lines):
    data = path.read_bytes()
    start = data.rfind(b"\n", 0, data.index(marker)) + 1
    eol = b"\r\n" if b"\r\n" in data else b"\n"
    path.write_bytes(data[:start] + b"".join(line.encode() + eol for line in lines) + data[start:])


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--name", required=True, help="entidade no singular, ex.: Brand")
    parser.add_argument("--plural", required=True, help="nome da feature, ex.: Brands")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    name, plural = args.name, args.plural
    for value in (name, plural):
        if not re.fullmatch(r"[A-Z][A-Za-z0-9]+", value):
            sys.exit("use PascalCase: " + value)
    if any((SRC / ring / plural).exists() for ring in ("Domain", "Application", "Infrastructure", "Api")):
        sys.exit("a feature %s já existe" % plural)

    files, units = {}, []
    for ring, suffix in TEMPLATES:
        source = SRC / ring / "Floor" / ("RhemAliceFood.%s.Floor.%s.pas" % (ring, suffix))
        unit = "RhemAliceFood.%s.%s.%s" % (ring, plural, rename(suffix, name, plural))
        text = rename(source.read_bytes().decode("utf-8-sig"), name, plural).replace("\r\n", "\n")
        files[SRC / ring / plural / (unit + ".pas")] = text
        units.append((unit, ring))
    module = "RhemAliceFood.Api.%s.Module" % plural
    files[SRC / "Api" / plural / (module + ".pas")] = MODULE.format(name=name, plural=plural)
    units.append((module, "Api"))

    for path in files:
        print(path.relative_to(ROOT))
    if args.dry_run:
        return
    for path, text in files.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(BOM + text.replace("\n", "\r\n").encode("utf-8"))

    insert_before(SRC / "RhemAliceFood.Server.dpr", b"RhemAliceFood.Api.Middlewares in ",
                  ["  %s in '%s\\%s\\%s.pas'," % (u, r, plural, u) for u, r in units])
    insert_before(SRC / "RhemAliceFood.Server.dproj", b"<DCCReference ",
                  ['        <DCCReference Include="%s\\%s\\%s.pas"/>' % (r, plural, u) for u, r in units])
    bootstrap = SRC / "Bootstrap" / "RhemAliceFood.Bootstrap.DependencyInjection.pas"
    insert_before(bootstrap, b"RhemAliceFood.Api.Floor.Module",
                  ["  %s, RhemAliceFood.Api.%s.%sController," % (module, plural, plural)])
    insert_before(bootstrap, b"TFloorModule.Compose(Context)", ["    T%sModule.Compose(Context)," % plural])
    insert_before(bootstrap, b"TRoomsController.Create", ["    T%sController.Create," % plural])

    table = plural.lower()
    print("\nFalta fazer:")
    print(" 1. nova migração com a tabela %s (modelo: rooms)" % table)
    print(" 2. permissões %s.read e %s.write no catálogo de permissões" % (table, table))
    print(" 3. campos próprios, testes de caso de uso e tela")


if __name__ == "__main__":
    main()
