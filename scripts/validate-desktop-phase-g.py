"""Validação visual do Desktop na Fase G: painel público, setores e produto com preparo.

Sobe servidor isolado e Desktop reais (pywinauto/PIL), cria uma TV de exibição e captura em
build/evidence/operational-web/phase-g. Não usa o banco de demonstração.
"""
import json
import os
import subprocess
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path

from PIL import ImageGrab
from pywinauto import Application, Desktop
from pywinauto.keyboard import send_keys

ROOT = Path(__file__).resolve().parent.parent
BUILD = Path(os.environ.get("RHEMALICE_FOOD_BUILD_DIR") or ROOT / "build" / "delphi")
EVIDENCE = ROOT / "build" / "evidence" / "operational-web" / "phase-g"
EVIDENCE.mkdir(parents=True, exist_ok=True)
DATA = tempfile.mkdtemp(prefix="rhem-ui-phase-g.")
PORT = "18571"
ADMIN = ("admin.phaseg", "QaAdminPhaseG2026!")
REPORT = {"screenshots": [], "checks": [], "errors": []}
COMPANY_ID = UNIT_ID = None


def log(item):
    print(json.dumps(item, ensure_ascii=True), flush=True)


def check(name, ok, detail=""):
    REPORT["checks"].append({"name": name, "ok": bool(ok), "detail": detail})
    log(REPORT["checks"][-1])


def shot(window, name):
    try:
        window.set_focus()
        time.sleep(0.4)
        r = window.rectangle()
        path = EVIDENCE / f"{name}.png"
        ImageGrab.grab(bbox=(r.left, r.top, r.right, r.bottom)).save(path)
        REPORT["screenshots"].append(str(path))
        log({"screenshot": str(path)})
    except Exception as exc:  # pragma: no cover
        REPORT["errors"].append(f"screenshot {name}: {exc}")
        log(REPORT["errors"][-1])


def http(method, path, body=None, token=None, status=200, extra=None):
    headers = {"Accept": "application/json"}
    if extra:
        headers.update(extra)
    data = None
    if body is not None:
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    if token:
        headers["Authorization"] = "Bearer " + token
    req = urllib.request.Request(f"http://127.0.0.1:{PORT}{path}", data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            payload = resp.read()
            assert resp.status == status, (method, path, resp.status, payload[:300])
            return json.loads(payload) if payload else None
    except urllib.error.HTTPError as exc:
        payload = exc.read()
        assert exc.code == status, (method, path, exc.code, payload[:300])
        return json.loads(payload) if payload else None


def buttons(window):
    return window.descendants(class_name="TRhemButton")


def click_button(window, caption):
    item = next(b for b in buttons(window) if b.window_text() == caption)
    item.click_input()


def wait_window(app, title, class_name=None, timeout=15):
    end = time.time() + timeout
    while time.time() < end:
        for w in app.windows(title=title, visible_only=False):
            if class_name is None or w.class_name() == class_name:
                if w.is_visible():
                    return w
        time.sleep(0.2)
    raise TimeoutError(title)


def main():
    global COMPANY_ID, UNIT_ID
    subprocess.run(["taskkill", "/F", "/IM", "RhemAliceFood.Desktop.exe"], capture_output=True)
    env = os.environ.copy()
    env.update({"RHEMALICE_FOOD_DATA_DIR": DATA, "RHEMALICE_FOOD_API_PORT": PORT,
                "RHEMALICE_FOOD_HTTPS_PORT": "0", "RHEMALICE_FOOD_TABLET_ALLOW_HTTP": "false"})
    bootstrap = "\n".join(["CRIAR ADMINISTRADOR", ADMIN[0], "QA Phase G", ADMIN[1], ADMIN[1], ""])
    subprocess.run([str(BUILD / "RhemAliceFood.AdminTool.exe"), "bootstrap"], input=bootstrap,
                   capture_output=True, text=True, env=env, timeout=30)
    server = subprocess.Popen([str(BUILD / "RhemAliceFood.Server.exe")], env=env, stdin=subprocess.PIPE,
                              stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        time.sleep(2)
        token = http("POST", "/v1/sessions", {"login": ADMIN[0], "password": ADMIN[1]}, status=201)["token"]
        group = http("POST", "/v1/economic-groups", {"name": "Grupo Fase G"}, token, 201)
        company = http("POST", "/v1/companies", {"name": "Empresa Fase G", "economic_group_id": group["id"]},
                       token, 201)
        unit = http("POST", "/v1/establishments", {"name": "Unidade Fase G", "company_id": company["id"]},
                    token, 201)
        COMPANY_ID, UNIT_ID = company["id"], unit["id"]
        cbase, ebase = f"/v1/companies/{COMPANY_ID}", f"/v1/establishments/{UNIT_ID}"
        room = http("POST", ebase + "/rooms", {"name": "Salão"}, token, 201)
        http("POST", ebase + "/tables", {"room_id": room["id"], "identification": "M01"}, token, 201)
        measure = http("POST", cbase + "/units", {"code": "UN", "description": "Unidade"}, token, 201)
        category = http("POST", cbase + "/categories", {"name": "Cozinha"}, token, 201)
        product = http("POST", cbase + "/products", {"code": "PF", "description": "Prato feito",
                                                     "category_id": category["id"], "unit_id": measure["id"],
                                                     "requires_preparation": True}, token, 201)
        sector = http("POST", ebase + "/production-sectors", {"name": "Cozinha", "attention_minutes": 5,
                                                             "critical_minutes": 10}, token, 201)
        http("POST", ebase + "/sector-categories", {"category_id": category["id"],
                                                    "production_sector_id": sector["id"]}, token, 201)
        settings = {"display_name": "Painel da Casa", "mode": "pickup", "theme": "dark",
                    "show_counter": True, "show_pickup": True, "show_delivery": True,
                    "refresh_seconds": 4, "highlight_seconds": 15, "remain_seconds": 30,
                    "credential_days": 90, "tracking_after_hours": 24, "tracking_absolute_hours": 168,
                    "audio_enabled": False, "institutional_message": "Bem-vindo!"}
        http("PUT", ebase + "/public-panel/settings", settings, token, 200, {"If-Match": '"0"'})
        http("POST", ebase + "/table-terminals", {"name": "TV do Salão", "kind": "display"}, token, 201)

        denv = env.copy()
        denv["RHEMALICE_FOOD_API_URL"] = f"http://127.0.0.1:{PORT}"
        desktop = subprocess.Popen([str(BUILD / "RhemAliceFood.Desktop.exe")], env=denv)
        app = Application(backend="win32").connect(title_re="RhemAlice-Food - Acesso", timeout=20)
        login = app.window(title="RhemAlice-Food - Acesso")
        login.wait("visible", timeout=20)
        login.set_focus()
        edits = sorted(login.descendants(class_name="TEdit"), key=lambda e: e.rectangle().top)
        edits[0].set_edit_text(ADMIN[0])
        edits[1].set_edit_text(ADMIN[1])
        login.child_window(class_name="TButton").click_input()
        main_w = wait_window(app, "RhemAlice-Food - Administrativo", timeout=20)
        main_w.set_focus()
        check("login", main_w.is_visible())

        nav = next(p for p in main_w.descendants(class_name="TPanel") if p.window_text() == "Salão e mesas")
        nav.click_input()
        time.sleep(1.5)
        mr = main_w.rectangle()
        tabs = sorted(main_w.descendants(class_name="TRhemTabBar"),
                      key=lambda t: t.rectangle().width(), reverse=True)
        if tabs:
            tr = tabs[0].rectangle()
            tabs[0].click_input(coords=(510, tr.height() // 2))
        else:
            main_w.click_input(coords=(950 - mr.left, 371 - mr.top))
        time.sleep(1.5)
        shot(main_w, "desktop-terminals-tab")
        grid = main_w.descendants(class_name="TRhemDataGrid")[0]
        grid.set_focus()
        click_button(main_w, "Painel público")
        form = wait_window(app, "Painel público", "TPublicPanelForm", timeout=20)
        shot(form, "desktop-public-panel-light")
        edit = next(e for e in form.descendants(class_name="TEdit") if e.window_text() == "Painel da Casa")
        check("painel_carregado", edit.window_text() == "Painel da Casa")
        check("acoes_painel", any(b.window_text() == "Parear / renovar" for b in buttons(form)))
        scrolls = form.descendants(class_name="TScrollBox")
        if scrolls:
            for _ in range(6):
                scrolls[0].send_message(0x0115, 3, 0)  # WM_VSCROLL / SB_PAGEDOWN
            time.sleep(0.8)
        shot(form, "desktop-public-panel-display")
        edit.set_edit_text("Painel da Casa G")
        click_button(form, "Salvar")
        time.sleep(2)
        saved = http("GET", ebase + "/public-panel/settings", None, token)
        check("painel_salvo", saved["display_name"] == "Painel da Casa G", str(saved.get("display_name")))
        shot(form, "desktop-public-panel-saved")
        click_button(form, "Inativar")
        time.sleep(2)
        rows = http("GET", ebase + "/table-terminals?page_size=100", None, token)["data"]
        tv = next(row for row in rows if row["name"] == "TV do Salão")
        check("painel_inativado", tv["active"] is False)
        click_button(form, "Ativar")
        time.sleep(2)
        rows = http("GET", ebase + "/table-terminals?page_size=100", None, token)["data"]
        tv = next(row for row in rows if row["name"] == "TV do Salão")
        check("painel_ativado", tv["active"] is True)
        send_keys("{ESC}")

        # Catálogo: produto com "Exige preparo".
        nav = next(p for p in main_w.descendants(class_name="TPanel") if p.window_text() == "Catálogo")
        nav.click_input()
        time.sleep(1.5)
        grid = main_w.descendants(class_name="TRhemDataGrid")[0]
        grid.double_click_input(coords=(100, 60))
        shot(main_w, "desktop-product-preparation")
        texts = " ".join(w.window_text() for w in main_w.descendants())
        check("produto_preparo", "Exige preparo" in texts)

        # Impressão: aba Setores com atenção/crítico.
        nav = next(p for p in main_w.descendants(class_name="TPanel") if p.window_text() == "Impressão")
        nav.click_input()
        time.sleep(1.5)
        tabs = sorted(main_w.descendants(class_name="TRhemTabBar"),
                      key=lambda t: t.rectangle().width(), reverse=True)
        if tabs:
            tr = tabs[0].rectangle()
            tabs[0].click_input(coords=(120, tr.height() // 2))
            time.sleep(1.2)
            shot(main_w, "desktop-production-sectors-tab")
            grids = main_w.descendants(class_name="TRhemDataGrid")
            if grids:
                grids[0].double_click_input(coords=(300, 70))
                time.sleep(1)
                shot(main_w, "desktop-production-sectors")
                texts = " ".join(w.window_text() for w in main_w.descendants())
                check("setores_limites", ("Atenção (min)" in texts) and ("Crítico (min)" in texts))
    finally:
        subprocess.run(["taskkill", "/F", "/IM", "RhemAliceFood.Desktop.exe"], capture_output=True)
        server.terminate()
        try:
            server.communicate(input="\n", timeout=5)
        except Exception:
            server.kill()
    (EVIDENCE / "desktop-report.json").write_text(json.dumps(REPORT, ensure_ascii=False, indent=2), encoding="utf-8")
    log({"ok": all(item["ok"] for item in REPORT["checks"]), "errors": REPORT["errors"]})


if __name__ == "__main__":
    main()
