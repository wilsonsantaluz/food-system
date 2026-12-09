"""Validação por perfis (Web-Visual, Fast, Regression, Full) com tempos, isolamento e paralelismo.

Uso (a partir da raiz do repositório):
  python scripts/validate.py --profile web-visual [--visual-route /admin]
  python scripts/validate.py --profile fast [--changed]
  python scripts/validate.py --profile regression [--changed]
  python scripts/validate.py --profile full

- Web-Visual: só o front-end contra o ambiente de desenvolvimento já no ar. Não compila Delphi,
  não prepara banco, não roda suítes Python nem Playwright operacional: Vitest + inspeção
  localizada (DOM/estilo/hover/foco/transbordo) e captura recortada quando pedida.
- Fast: compilação incremental (-M) e suítes diretamente ligadas aos arquivos alterados. Quando
  só o front mudou, faz checagem de tipos em vez do build de produção.
- Regression: as suítes do Fast + dependências dos módulos afetados (sem infraestrutura pesada,
  salvo quando o próprio módulo de infraestrutura mudou). O roteiro operacional completo só entra
  quando há alteração de API/Delphi ou do fluxo de tablet — nunca por ajuste visual administrativo.
- Full: compilação completa, DUnitX, todas as suítes Python, Vitest, Playwright, HTTPS e infraestrutura.

Cada suíte roda em processo próprio, com diretório de dados/porta/log temporários e configuração
isolada do servidor instalado. As suítes Python independentes rodam em paralelo; Delphi, Web,
infraestrutura e capturas de Desktop são coordenados pelo runner (nunca compile em paralelo).
O relatório (JSON + Markdown) fica em build/validation/<perfil>-<timestamp>/.
"""
from __future__ import annotations

import argparse
import concurrent.futures
import datetime as dt
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS = ROOT / "scripts"
DEFAULT_BUILD = ROOT / "build" / "validation" / "delphi"
TIMING_TAG = "[[TIMING]] "

# --------------------------------------------------------------------------------------------
# Catálogo de suítes
# --------------------------------------------------------------------------------------------
# group: api (servidor + banco temporário), static (sem servidor), infra (elevado/netsh),
# visual-evidence (capturas GUI, sob demanda — fora dos perfis automáticos).
# needs_build: exige os binários Delphi do diretório de build.
SUITES: dict[str, dict] = {
    "test-contracts.py": {"group": "static", "needs_build": False},
    "test-installer.py": {"group": "infra", "needs_build": True, "timeout": 1200},
    "test-release.py": {"group": "static", "needs_build": False},
    "test-sample-data.py": {"group": "api", "needs_build": True},
    "test-security-api.py": {"group": "api", "needs_build": True},
    "test-organization-api.py": {"group": "api", "needs_build": True},
    "test-catalog-api.py": {"group": "api", "needs_build": True},
    "test-options-api.py": {"group": "api", "needs_build": True},
    "test-orders-api.py": {"group": "api", "needs_build": True},
    "test-cash-api.py": {"group": "api", "needs_build": True},
    "test-customers-api.py": {"group": "api", "needs_build": True},
    "test-delivery-api.py": {"group": "api", "needs_build": True},
    "test-split-api.py": {"group": "api", "needs_build": True},
    "test-printing-api.py": {"group": "api", "needs_build": True},
    "test-fiscal-api.py": {"group": "api", "needs_build": True},
    "test-nfce-api.py": {"group": "api", "needs_build": True},
    "test-terminals-api.py": {"group": "api", "needs_build": True},
    "test-tablet-orders-api.py": {"group": "api", "needs_build": True},
    "test-tablet-attendance-api.py": {"group": "api", "needs_build": True},
    "test-tablet-session-api.py": {"group": "api", "needs_build": True},
    "test-tablet-tabs-api.py": {"group": "api", "needs_build": True},
    "test-product-sizes-api.py": {"group": "api", "needs_build": True},
    "test-server-infra.py": {"group": "infra", "needs_build": True, "timeout": 1200},
    "test-https.py": {"group": "infra", "needs_build": True},
    "test-options-desktop.py": {"group": "visual-evidence", "needs_build": True, "timeout": 300},
    "test-printing-desktop.py": {"group": "visual-evidence", "needs_build": True, "timeout": 300},
    "test-split-desktop.py": {"group": "visual-evidence", "needs_build": True, "timeout": 300},
    "test-nfce-desktop.py": {"group": "visual-evidence", "needs_build": True, "timeout": 300},
    "test-terminals-desktop.py": {"group": "visual-evidence", "needs_build": True, "timeout": 300},
    "test-tablet-orders-desktop.py": {"group": "visual-evidence", "needs_build": True, "timeout": 300},
    "test-network-desktop.py": {"group": "visual-evidence", "needs_build": True, "timeout": 300, "elevated": True},
    "test-web-e2e.py": {"group": "web", "needs_build": True, "timeout": 1200},
}

API_SUITES = sorted(name for name, meta in SUITES.items() if meta["group"] == "api")
ALL_PYTHON = sorted(SUITES)

# Dependências entre suítes de API (para o perfil Regression).
DEPS: dict[str, set[str]] = {
    "test-security-api.py": set(),
    "test-organization-api.py": {"test-security-api.py"},
    "test-catalog-api.py": {"test-security-api.py", "test-organization-api.py"},
    "test-options-api.py": {"test-catalog-api.py"},
    "test-orders-api.py": {"test-security-api.py", "test-organization-api.py", "test-catalog-api.py",
                            "test-options-api.py"},
    "test-cash-api.py": {"test-orders-api.py"},
    "test-customers-api.py": {"test-security-api.py", "test-organization-api.py"},
    "test-delivery-api.py": {"test-orders-api.py", "test-catalog-api.py", "test-customers-api.py"},
    "test-split-api.py": {"test-orders-api.py", "test-cash-api.py"},
    "test-printing-api.py": {"test-orders-api.py", "test-catalog-api.py"},
    "test-fiscal-api.py": {"test-orders-api.py"},
    "test-nfce-api.py": {"test-fiscal-api.py", "test-orders-api.py"},
    "test-sample-data.py": {"test-security-api.py", "test-organization-api.py", "test-catalog-api.py"},
    "test-terminals-api.py": {"test-security-api.py", "test-organization-api.py", "test-catalog-api.py"},
    "test-tablet-orders-api.py": {"test-terminals-api.py", "test-orders-api.py", "test-options-api.py",
                                  "test-printing-api.py"},
    "test-tablet-attendance-api.py": {"test-tablet-orders-api.py", "test-cash-api.py"},
    "test-tablet-session-api.py": {"test-terminals-api.py", "test-tablet-attendance-api.py",
                                   "test-orders-api.py", "test-cash-api.py"},
    "test-tablet-tabs-api.py": {"test-tablet-session-api.py", "test-orders-api.py"},
    "test-product-sizes-api.py": {"test-tablet-orders-api.py", "test-catalog-api.py"},
    "test-contracts.py": set(),
}

# Marcas de alteração -> suítes semente.
FAST_TAGS: dict[str, set[str]] = {
    "identity": {"test-security-api.py"},
    "organization": {"test-security-api.py", "test-organization-api.py"},
    "catalog": {"test-catalog-api.py"},
    "options": {"test-options-api.py"},
    "orders": {"test-orders-api.py"},
    "cash": {"test-cash-api.py"},
    "customers": {"test-customers-api.py"},
    "delivery": {"test-delivery-api.py"},
    "split": {"test-split-api.py"},
    "printing": {"test-printing-api.py"},
    "fiscal": {"test-fiscal-api.py"},
    "terminals": {"test-terminals-api.py"},
    "migrations": {"test-sample-data.py", "test-contracts.py"},
    "web-tablet": set(),
    "web-admin": set(),
    "infra": set(),
    "setup": {"test-installer.py", "test-release.py"},
    "tooling": {"test-contracts.py"},
}

REGRESSION_TAGS: dict[str, set[str]] = {
    **FAST_TAGS,
    "orders": {"test-orders-api.py", "test-cash-api.py", "test-split-api.py", "test-delivery-api.py",
               "test-printing-api.py", "test-tablet-orders-api.py"},
    "terminals": {"test-terminals-api.py", "test-tablet-orders-api.py", "test-tablet-attendance-api.py",
                  "test-tablet-session-api.py", "test-tablet-tabs-api.py"},
    "identity": {"test-security-api.py", "test-terminals-api.py", "test-tablet-session-api.py"},
    "migrations": {"test-sample-data.py", "test-contracts.py", "test-security-api.py",
                   "test-organization-api.py", "test-catalog-api.py", "test-terminals-api.py",
                   "test-tablet-session-api.py"},
    "infra": {"test-server-infra.py", "test-https.py", "test-contracts.py"},
    "setup": {"test-installer.py", "test-release.py"},
    "tooling": {"test-contracts.py"},
}

# Alteração -> marcas. A ordem importa (regras mais específicas primeiro).
PATH_RULES: list[tuple[re.Pattern, set[str]]] = [
    (re.compile(r"src/delphi/Infrastructure/Migrations/"), {"migrations"}),
    (re.compile(r"TableTerminals|TerminalRules|table_terminals|tablet_|Tablet"), {"terminals"}),
    (re.compile(r"(Rules|Services|Repositories|Controllers|Desktop)\.Orders|OrdersController|Order\.pas"), {"orders"}),
    (re.compile(r"Cash"), {"cash"}),
    (re.compile(r"Customers|Customer"), {"customers"}),
    (re.compile(r"Delivery"), {"delivery"}),
    (re.compile(r"Split"), {"split"}),
    (re.compile(r"Printing"), {"printing"}),
    (re.compile(r"Fiscal|Nfce|NFCe"), {"fiscal"}),
    (re.compile(r"Options"), {"options"}),
    (re.compile(r"Catalog|Products?|Menus?|Prices?|Records?"), {"catalog"}),
    (re.compile(r"Access|Identity|Sessions?|Roles?|Users?|Security|Login"), {"identity"}),
    (re.compile(r"Organization|Compan(y|ies)|Establishment"), {"organization"}),
    (re.compile(r"src/delphi/(Api|Bootstrap)|Middleware|HttpSys|Settings|Deployment"), {"infra"}),
    (re.compile(r"^src/web/.*apps/tablet|^src/web/.*features/(cart|menu|terminals|pwa)"), {"web-tablet"}),
    (re.compile(r"^src/web/"), {"web-admin"}),
    (re.compile(r"tests/delphi/"), {"tooling"}),
    (re.compile(r"scripts/|build-delphi|test-delphi"), {"tooling"}),
    (re.compile(r"src/delphi/setup/|install-server|install-service|publish-"), {"setup"}),
]

DUNIT_FIXTURES: dict[str, set[str]] = {
    "cash": {"RhemAliceFood.Cash.Tests"},
    "customers": {"RhemAliceFood.Customers.Tests"},
    "delivery": {"RhemAliceFood.Delivery.Tests"},
    "fiscal": {"RhemAliceFood.FiscalRules.Tests"},
    "identity": {"RhemAliceFood.Identity.Tests", "RhemAliceFood.Crypto.Tests"},
    "options": {"RhemAliceFood.Options.Tests"},
    "organization": {"RhemAliceFood.Organization.Tests", "RhemAliceFood.OrganizationRepository.Tests"},
    "printing": {"RhemAliceFood.Printing.Tests"},
    "split": {"RhemAliceFood.Split.Tests"},
    "tabs": {"RhemAliceFood.OrderTabs.Tests", "RhemAliceFood.TableTabs.Tests"},
    "sizes": {"RhemAliceFood.ProductSizes.Tests"},
    "terminals": {"RhemAliceFood.Terminals.Tests"},
    "catalog": {"RhemAliceFood.Resources.Tests"},
    "migrations": {"RhemAliceFood.ProductSizes.Tests", "RhemAliceFood.TableTabs.Tests", "RhemAliceFood.Persistence.Tests", "RhemAliceFood.Organization.Tests",
                    "RhemAliceFood.OrganizationRepository.Tests", "RhemAliceFood.Resources.Tests"},
    "orders": {"RhemAliceFood.Cash.Tests", "RhemAliceFood.Split.Tests", "RhemAliceFood.OrderTabs.Tests", "RhemAliceFood.Printing.Tests",
                "RhemAliceFood.Delivery.Tests", "RhemAliceFood.Options.Tests", "RhemAliceFood.Customers.Tests"},
    "infra": {"RhemAliceFood.Terminals.Tests", "RhemAliceFood.Setup.Tests"},
    "setup": {"RhemAliceFood.Setup.Tests"},
}

# As suítes de captura (grupo visual-evidence) não entram por marca de alteração: geram PNGs e
# afirmam apenas que a captura ocorreu, sem comparar pixels. Rodam sob demanda no fechamento de
# fase via --suite (mesma política do test-web-e2e.py).


def tags_for_path(path: str) -> set[str]:
    m = re.match(r"scripts/test-([a-z0-9-]+)\.py$", path)
    if m:
        script = m.group(1) + ".py"
        return {script}
    tags: set[str] = set()
    for pattern, labels in PATH_RULES:
        if pattern.search(path):
            tags |= labels
    if not tags and path.startswith("src/delphi/") and path.endswith(".pas"):
        tags.add("tooling")
    return tags


def changed_files() -> list[str]:
    out = subprocess.run(["git", "status", "--porcelain"], cwd=ROOT, capture_output=True,
                         text=True, encoding="utf-8", errors="replace", check=True).stdout
    files: list[str] = []
    for line in out.splitlines():
        entry = line[3:].strip()
        if " -> " in entry:
            entry = entry.split(" -> ", 1)[1]
        if entry:
            files.append(entry.replace("\\", "/"))
    return files


def expand(suites: set[str]) -> set[str]:
    result = set(suites)
    pending = list(suites)
    while pending:
        for dep in DEPS.get(pending.pop(), set()):
            if dep not in result:
                result.add(dep)
                pending.append(dep)
    return result


# --------------------------------------------------------------------------------------------
# Planejamento
# --------------------------------------------------------------------------------------------
def plan(profile: str, files: list[str], forced_modules: set[str], forced_suites: set[str]) -> dict:
    tags: set[str] = set(forced_modules)
    script_suites: set[str] = set()
    web = False
    delphi = False
    for path in files:
        if path.startswith("src/web/"):
            web = True
        if path.startswith(("src/delphi/", "tests/delphi/")):
            delphi = True
        for tag in tags_for_path(path):
            if tag.endswith(".py") and tag in SUITES:
                script_suites.add(tag)
            elif tag:
                tags.add(tag)
    tags -= {""}
    if forced_modules & {"identity", "organization", "catalog", "options", "orders", "cash", "customers",
                         "delivery", "split", "printing", "fiscal", "terminals", "migrations", "infra", "setup"}:
        # Módulos informados manualmente: garante que os binários reflitam o código atual.
        delphi = True
    if forced_modules & {"web-tablet", "web-admin"}:
        web = True

    if profile == "full":
        suites = set(ALL_PYTHON) | forced_suites
        web = delphi = True
        desktop = {n for n, m in SUITES.items() if m["group"] == "visual-evidence"}
        infra = {n for n, m in SUITES.items() if m["group"] == "infra"}
        return {"suites": suites, "web": True, "delphi": True, "full": True,
                "desktop": desktop, "infra": infra, "e2e": "test-web-e2e.py" in suites}
    if profile == "web-visual":
        # Nada de banco, Delphi, DUnitX, Pywinauto ou roteiro operacional: só o front.
        return {"suites": set(), "web": True, "web_build": False, "delphi": False, "full": False,
                "desktop": set(), "infra": set(), "e2e": False, "tags": sorted(tags)}
    if profile == "fast":
        suites = set(script_suites) | forced_suites | {"test-contracts.py"}
        for tag in tags:
            suites |= FAST_TAGS.get(tag, set())
        e2e = False
        desktop = set()
        infra = set()
        # Build de produção só quando o Delphi for compilado (ele copia src/web/dist). Front puro
        # passa por checagem de tipos + Vitest; o build completo fica para Regression/Full.
        return {"suites": suites, "web": web or bool(tags & {"web-tablet", "web-admin"}),
                "web_build": delphi, "delphi": delphi, "full": False, "desktop": desktop,
                "infra": infra, "e2e": e2e, "tags": sorted(tags)}
    # regression
    suites = set(script_suites) | forced_suites | {"test-contracts.py"}
    for tag in tags:
        suites |= REGRESSION_TAGS.get(tag, FAST_TAGS.get(tag, set()))
    suites = expand(suites)
    # Roteiro operacional completo: só quando o contrato/fluxo pode ter mudado. Alteração de
    # interface administrativa usa o perfil web-visual e o Vitest; o E2E não é a rede de proteção
    # de um ajuste de cor, espaçamento ou componente.
    e2e = delphi or bool(tags & {"web-tablet", "terminals", "orders", "migrations"})
    infra = {n for n, m in SUITES.items() if m["group"] == "infra"} if "infra" in tags else set()
    suites -= infra
    if e2e:
        suites.add("test-web-e2e.py")
    # Capturas de Desktop (visual-evidence) só por --suite explícito: são evidência, não gate.
    return {"suites": suites, "web": web or delphi or e2e, "delphi": delphi,
            "full": False, "desktop": set(), "infra": infra, "e2e": e2e, "tags": sorted(tags)}


# --------------------------------------------------------------------------------------------
# Execução
# --------------------------------------------------------------------------------------------
def run_command(label: str, command: list[str], cwd: Path, env: dict, log_path: Path,
                timeout: int | None = None) -> dict:
    started = time.perf_counter()
    # Grupo/árvore própria: no timeout o runner encerra também servidores e previews filhos.
    flags = subprocess.CREATE_NEW_PROCESS_GROUP if os.name == "nt" else 0
    process = subprocess.Popen(command, cwd=cwd, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                               text=True, encoding="utf-8", errors="replace", creationflags=flags)
    try:
        output, error = process.communicate(timeout=timeout)
        code, timed_out = process.returncode, False
    except subprocess.TimeoutExpired:
        if os.name == "nt":
            subprocess.run(["taskkill", "/F", "/T", "/PID", str(process.pid)],
                           capture_output=True, timeout=30)
        else:
            process.kill()
        output, error = process.communicate()
        code, timed_out = 124, True
        error = (error or "") + f"\nvalidation_timeout: {timeout}s (process tree terminated)"
    seconds = round(time.perf_counter() - started, 3)
    log_path.parent.mkdir(parents=True, exist_ok=True)
    log_path.write_text(f"$ {' '.join(command)}\n--- stdout ---\n{output}\n--- stderr ---\n{error}\n",
                        encoding="utf-8", errors="replace")
    timings = []
    for line in output.splitlines():
        if line.startswith(TIMING_TAG):
            try:
                timings.append(json.loads(line[len(TIMING_TAG):]))
            except json.JSONDecodeError:
                pass
    return {"label": label, "status": "ok" if code == 0 else ("timeout" if timed_out else "failed"),
            "seconds": seconds, "exit": code, "log": rel_log(log_path), "timings": timings}


def rel_log(path: Path) -> str:
    try:
        return str(path.relative_to(ROOT)).replace("\\", "/")
    except ValueError:
        return str(path)


def suite_env(suite: str, build_dir: Path, report: Path) -> dict:
    env = {k: v for k, v in os.environ.items() if not k.startswith("RHEMALICE_FOOD_")}
    env["RHEMALICE_FOOD_BUILD_DIR"] = str(build_dir)
    # Ignora a configuração do servidor instalado (ProgramData) e a porta HTTPS dele.
    env["RHEMALICE_FOOD_CONFIG"] = str(report / "absent.ini")
    env["RHEMALICE_FOOD_HTTPS_PORT"] = "0"
    env["RHEMALICE_FOOD_LOG_DIR"] = str(report / "logs" / suite / "server")
    env["RHEMALICE_FOOD_VALIDATION_SUITE"] = suite
    env["PYTHONIOENCODING"] = "utf-8"
    return env


def npm_command() -> list[str]:
    return ["npm.cmd"] if os.name == "nt" else ["npm"]


def main() -> int:
    parser = argparse.ArgumentParser(description="Validação por perfis (Fast/Regression/Full).")
    parser.add_argument("--profile", choices=["web-visual", "fast", "regression", "full"],
                        required=True)
    parser.add_argument("--changed", action="store_true",
                        help="seleciona módulos pelo git status (padrão em fast/regression)")
    parser.add_argument("--modules", action="append", default=[],
                        help="marcas de alteração (orders, terminals, web-tablet, migrations, ...)")
    parser.add_argument("--suite", action="append", default=[],
                        help="suítes exatas a executar (nome do arquivo em scripts/)")
    parser.add_argument("--jobs", type=int, default=min(4, os.cpu_count() or 2))
    parser.add_argument("--build-dir", type=Path, default=DEFAULT_BUILD)
    parser.add_argument("--report-dir", type=Path)
    parser.add_argument("--no-build", action="store_true", help="usa os binários já existentes")
    parser.add_argument("--no-web-build", action="store_true")
    parser.add_argument("--visual-route", action="append", default=[],
                        help="rota do console a inspecionar no perfil web-visual (repetível)")
    parser.add_argument("--visual-url", default="http://127.0.0.1:5173",
                        help="Vite dev já em execução (o perfil não sobe servidor)")
    parser.add_argument("--visual-component", help="seletor CSS do componente a medir/recortar")
    parser.add_argument("--visual-theme", choices=["light", "dark", "both"], default="light")
    parser.add_argument("--visual-viewport", action="append", default=[],
                        help="LARGURAxALTURA (repetível); padrão 1366x768")
    parser.add_argument("--visual-hover", help="seletor cujo estado de hover será comparado")
    parser.add_argument("--visual-focus", help="seletor cujo estado de foco será comparado")
    parser.add_argument("--visual-screenshot", action="store_true",
                        help="captura recortada do componente/rota (somente quando pedida)")
    parser.add_argument("--list", action="store_true", help="apenas mostra o plano")
    args = parser.parse_args()

    build_dir = args.build_dir.resolve()
    stamp = dt.datetime.now().strftime("%Y%m%d-%H%M%S")
    report = (args.report_dir or ROOT / "build" / "validation" / f"{args.profile}-{stamp}").resolve()
    report.mkdir(parents=True, exist_ok=True)
    files = changed_files() if (args.changed or args.profile != "full") else []
    forced_modules = {m for item in args.modules for m in item.split(",") if m}
    forced_suites = {s for item in args.suite for s in item.split(",") if s}
    selection = plan(args.profile, files, forced_modules, forced_suites)
    selection["suites"] = {s for s in selection["suites"] if s in SUITES} | forced_suites
    selection["desktop"] = {s for s in selection["desktop"] if s in SUITES}
    selection["infra"] = {s for s in selection["infra"] if s in SUITES}
    if args.profile == "full":
        selection["desktop"] = {n for n, m in SUITES.items() if m["group"] == "visual-evidence"}
        selection["infra"] = {n for n, m in SUITES.items() if m["group"] == "infra"}
        selection["suites"] = (set(ALL_PYTHON) - selection["desktop"] - selection["infra"]) | forced_suites
    # Infraestrutura (netsh/serviço) e capturas de Desktop (GUI) sempre em série.
    serial_extra = {s for s in selection["suites"] if SUITES[s]["group"] in ("infra", "visual-evidence")}
    selection["infra"] |= {s for s in serial_extra if SUITES[s]["group"] == "infra"}
    selection["desktop"] |= {s for s in serial_extra if SUITES[s]["group"] == "visual-evidence"}
    selection["suites"] -= serial_extra
    # O Playwright tem execução própria (porta fixa do preview).
    selection["e2e"] = selection["e2e"] or "test-web-e2e.py" in selection["suites"] or \
        "test-web-e2e.py" in forced_suites
    # DFM alterado no Desktop: o lint estrutural roda antes da compilação (texto puro, < 1 s).
    selection["dfm"] = sorted(p for p in files
                              if p.startswith("src/delphi/desktop/") and p.endswith(".dfm"))
    selection["suites"].discard("test-web-e2e.py")
    if "test-web-e2e.py" in forced_suites:
        selection["e2e"] = True
    order = [s for s in ALL_PYTHON if s in selection["suites"]]
    print(f"Perfil {args.profile}: {len(order)} suíte(s) Python, "
          f"{len(selection['desktop'])} evidência visual, "
          f"{len(selection['infra'])} infraestrutura, E2E={selection['e2e']}, web={selection['web']}, "
          f"delphi={selection['delphi']}, DFM={len(selection.get('dfm') or [])}")
    for name in order + sorted(selection["desktop"]) + sorted(selection["infra"]):
        print(f"  - {name}")
    for name in selection.get("dfm") or []:
        print(f"  - lint: {name}")
    if args.list:
        return 0

    run = {"profile": args.profile, "started_at": dt.datetime.now().isoformat(timespec="seconds"),
           "changed": files, "selection": {k: sorted(v) if isinstance(v, set) else v
                                           for k, v in selection.items()},
           "build_dir": str(build_dir), "builds": [], "suites": []}
    failures: list[str] = []
    started_all = time.perf_counter()
    try:
        # Lint estrutural dos DFM: feedback em segundos, antes de qualquer compilação ou captura.
        # Só falha por violação NOVA (o legado está congelado em scripts\dfm-baseline.json).
        dfm_changed = selection.get("dfm") or []
        if dfm_changed or args.profile == "full":
            lint = SCRIPTS / "check-dfm.ps1"
            if not lint.exists():
                print("  [lint  ] scripts\\check-dfm.ps1 ausente; lint ignorado.", flush=True)
            else:
                print(f"[lint] DFM do Desktop ({len(dfm_changed) or 'todos'})...", flush=True)
                command = ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(lint)]
                result = run_command("dfm-lint", command, ROOT, os.environ.copy(),
                                     report / "logs" / "dfm-lint.log", 120)
                run["builds"].append(result)
                print(f"  DFM: {'ok' if result['status'] == 'ok' else 'FALHOU'} em "
                      f"{result['seconds']}s", flush=True)
                if result["status"] != "ok":
                    failures.append("dfm-lint")
                    print(f"Estrutura de DFM fora do padrão (ver {report / 'logs' / 'dfm-lint.log'}). "
                          "Compilação não executada.", flush=True)
                    return 1
        # Web antes do Delphi: o build Delphi copia src/web/dist para <build>/web.
        if selection["web"] and not args.no_web_build:
            # Front puro no Fast não precisa empacotar: `tsc -b` já pega erro de tipo em segundos.
            web_build = selection.get("web_build", selection["web"])
            label = "web-build" if web_build else "web-typecheck"
            command = npm_command() + ["run", "build" if web_build else "typecheck"]
            print(f"[build] web ({'npm run build' if web_build else 'npm run typecheck'})...",
                  flush=True)
            result = run_command(label, command, ROOT / "src" / "web",
                                 os.environ.copy(), report / "logs" / f"{label}.log",
                                 600 if web_build else 180)
            run["builds"].append(result)
            print(f"  {label}: {result['status']} em {result['seconds']}s", flush=True)
            if result["status"] != "ok":
                failures.append(label)
            if not web_build:
                selection["web-build-skipped"] = True
        if selection["delphi"] and not args.no_build:
            print(f"[build] Delphi ({'incremental -M' if args.profile != 'full' else 'completo'})...", flush=True)
            env = os.environ.copy()
            env["RHEMALICE_FOOD_BUILD_DIR"] = str(build_dir)
            if args.profile != "full":
                env["RHEMALICE_FOOD_INCREMENTAL"] = "1"
            else:
                env.pop("RHEMALICE_FOOD_INCREMENTAL", None)
            result = run_command("delphi-build", ["cmd.exe", "/c", str(SCRIPTS / "build-delphi.cmd")], ROOT,
                                 env, report / "logs" / "delphi-build.log", 1200)
            run["builds"].append(result)
            print(f"  Delphi: {result['status']} em {result['seconds']}s", flush=True)
            if result["status"] != "ok":
                failures.append("delphi-build")
        if "delphi-build" in failures:
            print("Compilação Delphi falhou: suítes não executadas.", flush=True)
            return 1

        def add_suite(result: dict, script: str):
            result["script"] = script
            result["group"] = SUITES[script]["group"]
            run["suites"].append(result)
            mark = "ok" if result["status"] == "ok" else result["status"].upper()
            print(f"  [{result['group']:15}] {script:38} {mark:6} {result['seconds']:7.2f}s", flush=True)
            if result["status"] != "ok":
                failures.append(script)

        # DUnitX (depende apenas do build Delphi). No Fast/Regression roda só os fixtures dos
        # módulos afetados; sem mapeamento (ou Full) roda a suíte completa.
        if selection["delphi"] or args.profile == "full":
            fixtures: set[str] = set()
            if args.profile != "full":
                for tag in selection.get("tags", []):
                    fixtures |= DUNIT_FIXTURES.get(tag, set())
            run_args = ["--run:" + ",".join(sorted(fixtures))] if fixtures else []
            for exe in ("RhemAliceFood.Tests.exe", "RhemAliceFood.Desktop.TestRunner.exe"):
                path = build_dir / exe
                if not path.exists():
                    print(f"  [delphi ] {exe}: ausente em {build_dir}", flush=True)
                    failures.append(exe)
                    continue
                command = [str(path)] + (run_args if exe == "RhemAliceFood.Tests.exe" else [])
                result = run_command(exe, command, build_dir, suite_env(exe, build_dir, report),
                                     report / "logs" / exe / "stdout.log", 600)
                result["script"] = exe
                result["group"] = "delphi"
                result["filter"] = run_args[0] if run_args else "all"
                run["suites"].append(result)
                mark = "ok" if result["status"] == "ok" else result["status"].upper()
                print(f"  [delphi ] {exe:38} {mark:6} {result['seconds']:7.2f}s", flush=True)
                if result["status"] != "ok":
                    failures.append(exe)

        # Paralelo: suítes Python de API, estáticas, Vitest e Playwright.
        parallel: list[tuple[str, list[str], Path, int | None]] = []
        for script in order:
            parallel.append((script, [sys.executable, str(SCRIPTS / script)], ROOT,
                             SUITES[script].get("timeout", 900)))
        if selection["web"]:
            parallel.append(("vitest", npm_command() + ["test"], ROOT / "src" / "web", 900))
        if args.visual_route:
            # Inspeção contra o Vite dev já no ar. O próprio runner impõe o teto de 60 s.
            for route in args.visual_route:
                command = npm_command() + ["run", "visual", "--", "--route", route,
                                           "--url", args.visual_url, "--theme", args.visual_theme]
                if args.visual_component:
                    command += ["--component", args.visual_component]
                for viewport in args.visual_viewport:
                    command += ["--viewport", viewport]
                if args.visual_hover:
                    command += ["--hover", args.visual_hover]
                if args.visual_focus:
                    command += ["--focus", args.visual_focus]
                if args.visual_screenshot:
                    command += ["--screenshot", str(report / "visual")]
                label = "visual" + re.sub(r"[^a-z0-9]+", "-", route.lower()).strip("-")
                parallel.append((label or "visual", command, ROOT / "src" / "web", 75))
        elif args.profile == "web-visual":
            print("  web-visual sem --visual-route: só Vitest. Informe a rota para inspecionar "
                  "DOM/estilo (ex.: --visual-route /admin).", flush=True)
        if selection["e2e"]:
            parallel.append(("test-web-e2e.py", [sys.executable, str(SCRIPTS / "test-web-e2e.py")], ROOT, 1200))

        def worker(item):
            label, command, cwd, timeout = item
            script = label if label in SUITES else label
            result = run_command(label, command, cwd, suite_env(script, build_dir, report),
                                 report / "logs" / f"{script}.log", timeout)
            return script, result

        with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, args.jobs)) as pool:
            futures = [pool.submit(worker, item) for item in parallel]
            for future in concurrent.futures.as_completed(futures):
                script, result = future.result()
                if script not in SUITES:
                    result["script"] = script
                    result["group"] = "web"
                    run["suites"].append(result)
                    mark = "ok" if result["status"] == "ok" else result["status"].upper()
                    print(f"  [web    ] {script:38} {mark:6} {result['seconds']:7.2f}s", flush=True)
                    if result["status"] != "ok":
                        failures.append(script)
                else:
                    add_suite(result, script)

        # Serial: infraestrutura (netsh/serviço/firewall) e capturas de Desktop (GUI).
        for script in sorted(selection["infra"]) + sorted(selection["desktop"]):
            result = run_command(script, [sys.executable, str(SCRIPTS / script)], ROOT,
                                 suite_env(script, build_dir, report), report / "logs" / f"{script}.log",
                                 SUITES[script].get("timeout", 900))
            add_suite(result, script)
    finally:
        run["seconds"] = round(time.perf_counter() - started_all, 3)
        run["finished_at"] = dt.datetime.now().isoformat(timespec="seconds")
        run["failures"] = failures
        write_report(run, report, selected=order + sorted(selection["infra"]) + sorted(selection["desktop"]))
        print(f"\nRelatório: {report}")
        print(f"Total: {run['seconds']}s — {'FALHOU' if failures else 'OK'}")
        if failures:
            for name in failures:
                print(f"  falha: {name} (log em {report / 'logs'})")
    return 1 if failures else 0


def write_report(run: dict, report: Path, selected: list[str]) -> None:
    (report / "report.json").write_text(json.dumps(run, ensure_ascii=False, indent=2), encoding="utf-8")
    builds = {b["label"]: b["seconds"] for b in run["builds"]}
    phases: dict[str, float] = {}
    for suite in run["suites"]:
        for timing in suite.get("timings", []):
            key = timing.get("phase", "?")
            phases[key] = round(phases.get(key, 0.0) + float(timing.get("seconds", 0)), 3)
    lines = [f"# Validação — {run['profile']}", "",
             f"- Início: {run['started_at']}", f"- Fim: {run['finished_at']}",
             f"- Duração total: **{run['seconds']}s**",
             f"- Build Delphi: {builds.get('delphi-build', 0)}s",
             f"- Build web: {builds.get('web-build', 0)}s",
             f"- Lint DFM: {builds.get('dfm-lint', 0)}s",
             f"- Alterações consideradas: {len(run['changed'])} arquivo(s)",
             f"- Resultado: **{'FALHOU' if run['failures'] else 'OK'}**", "",
             "## Suítes", "", "| Grupo | Suíte | Status | Segundos |", "|---|---|---|---|"]
    for suite in run["suites"]:
        lines.append(f"| {suite.get('group','')} | {suite.get('script', suite['label'])} | "
                     f"{suite['status']} | {suite['seconds']} |")
    lines += ["", "## Fases medidas no servidor", "", "| Fase | Segundos |", "|---|---|"]
    for key, value in sorted(phases.items()):
        lines.append(f"| {key} | {value} |")
    if run["failures"]:
        lines += ["", "## Falhas", ""] + [f"- {name}" for name in run["failures"]]
    (report / "report.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    benchmark = ROOT / "build" / "validation" / "benchmark.json"
    entries = []
    if benchmark.exists():
        try:
            entries = json.loads(benchmark.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            entries = []
    entries.append({"profile": run["profile"], "seconds": run["seconds"], "builds": builds,
                    "suites": len(run["suites"]), "status": "failed" if run["failures"] else "ok",
                    "report": rel_log(report), "when": run["finished_at"]})
    benchmark.write_text(json.dumps(entries, ensure_ascii=False, indent=2), encoding="utf-8")


if __name__ == "__main__":
    raise SystemExit(main())
