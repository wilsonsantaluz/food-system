"""Validação funcional/visual dos modais da fase 9.9 no Desktop real (pywinauto, Win32).

Sobe servidor isolado, abre o Desktop com tema real, executa as operações administrativas de
terminais/clientes por meio da interface e captura PNGs + relatório JSON em build/evidence/9.9.
Não usa Session 0 nem desktop virtual; ShowModal é aguardado por um processo externo.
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
EVIDENCE = ROOT / "build" / "evidence" / "9.9"
EVIDENCE.mkdir(parents=True, exist_ok=True)
DATA = tempfile.mkdtemp(prefix="rhem-ui-9.9.")
PORT = "18559"
ADMIN = ("admin.qa", "QaAdmin2026!")
COMPANY_ID = None
UNIT_ID = None
REPORT = {"screenshots": [], "checks": [], "operations": [], "errors": []}


def log(item):
    print(json.dumps(item, ensure_ascii=False))


def check(name, ok, detail=""):
    REPORT["checks"].append({"name": name, "ok": bool(ok), "detail": detail})
    log(REPORT["checks"][-1])


def shot(window, name):
    try:
        window.set_focus()
        time.sleep(0.25)
        r = window.rectangle()
        path = EVIDENCE / f"{name}.png"
        ImageGrab.grab(bbox=(r.left, r.top, r.right, r.bottom)).save(path)
        REPORT["screenshots"].append(str(path))
        log({"screenshot": str(path), "rect": (r.left, r.top, r.right, r.bottom)})
    except Exception as exc:  # pragma: no cover - diagnóstico
        REPORT["errors"].append(f"screenshot {name}: {exc}")


def http(method, path, body=None, token=None, status=200):
    headers = {"Accept": "application/json"}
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
            if resp.status != status:
                raise AssertionError(f"{method} {path}: {resp.status} {payload[:200]}")
            return json.loads(payload) if payload else None
    except urllib.error.HTTPError as exc:
        payload = exc.read()
        if exc.code != status:
            raise AssertionError(f"{method} {path}: {exc.code} {payload[:200]}")
        return json.loads(payload) if payload else None


def buttons(window):
    return window.descendants(class_name="TRhemButton")


def click_button(window, caption):
    item = next(b for b in buttons(window) if b.window_text() == caption)
    item.set_focus()
    send_keys(" ")


def wait_window(app, title, class_name=None, timeout=10):
    end = time.time() + timeout
    while time.time() < end:
        wins = app.windows(title=title, visible_only=False)
        for w in wins:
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
    bootstrap = "\n".join(["CRIAR ADMINISTRADOR", ADMIN[0], "QA Admin", ADMIN[1], ADMIN[1], ""])
    subprocess.run([str(BUILD / "RhemAliceFood.AdminTool.exe"), "bootstrap"], input=bootstrap,
                   capture_output=True, text=True, env=env, timeout=30)
    server = subprocess.Popen([str(BUILD / "RhemAliceFood.Server.exe")], env=env, stdin=subprocess.PIPE,
                              stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(2)
    token = http("POST", "/v1/sessions", {"login": ADMIN[0], "password": ADMIN[1]}, status=201)["token"]
    group = http("POST", "/v1/economic-groups", {"name": "Grupo QA 9.9"}, token, 201)
    company = http("POST", "/v1/companies", {"name": "Empresa QA 9.9", "economic_group_id": group["id"]}, token, 201)
    unit = http("POST", "/v1/establishments", {"name": "Unidade QA", "company_id": company["id"]}, token, 201)
    COMPANY_ID, UNIT_ID = company["id"], unit["id"]
    room = http("POST", f"/v1/establishments/{UNIT_ID}/rooms", {"name": "Salão"}, token, 201)
    http("POST", f"/v1/establishments/{UNIT_ID}/tables", {"room_id": room["id"], "identification": "1"}, token, 201)

    denv = env.copy(); denv["RHEMALICE_FOOD_API_URL"] = f"http://127.0.0.1:{PORT}"
    desktop = subprocess.Popen([str(BUILD / "RhemAliceFood.Desktop.exe")], env=denv)
    app = Application(backend="win32").connect(title_re="RhemAlice-Food - Acesso", timeout=15)
    login = app.window(title="RhemAlice-Food - Acesso")
    login.set_focus()
    edits = sorted(login.descendants(class_name="TEdit"), key=lambda e: e.rectangle().top)
    edits[0].set_edit_text(ADMIN[0]); edits[1].set_edit_text(ADMIN[1])
    login.child_window(class_name="TButton").click_input()
    main_w = wait_window(app, "RhemAlice-Food - Administrativo")
    main_w.set_focus()
    check("login", main_w.is_visible())
    nav = next(p for p in main_w.descendants(class_name="TPanel") if p.window_text() == "Salão e mesas")
    nav.click_input()
    time.sleep(1.5)
    mr = main_w.rectangle()
    main_w.click_input(coords=(950 - mr.left, 371 - mr.top))  # aba Terminais
    time.sleep(1.5)

    # --- criar terminal -------------------------------------------------
    header = sorted([b for b in buttons(main_w)
                     if b.rectangle().top < mr.top + 180 and b.rectangle().width() > 120],
                    key=lambda b: b.rectangle().left)[-1]
    header.click_input()
    modal = wait_window(app, "Terminal", "TTerminalEditForm")
    shot(modal, "01-modal-terminal")
    edit = sorted(modal.descendants(class_name="TEdit"), key=lambda e: e.rectangle().top)[0]
    edit.set_edit_text("Tablet QA UI")
    log({"edit": edit.window_text(), "save_enabled": next(
        b.is_enabled() for b in buttons(modal) if b.window_text() == "Salvar")})
    click_button(modal, "Salvar")
    time.sleep(2)
    try:
        still = modal.is_visible()
    except Exception:
        still = False
    log({"modal_after_save": still})
    if still:
        try:
            next(b for b in buttons(modal) if b.window_text() == "Salvar").click()
        except Exception as exc:
            REPORT["errors"].append(f"salvar_click: {exc}")
        time.sleep(2)
        shot(modal, "01b-erro-salvar")
    rows = http("GET", f"/v1/establishments/{UNIT_ID}/table-terminals", None, token)["data"]
    terminal = next((r for r in rows if r["name"] == "Tablet QA UI"), None)
    check("criar_terminal", terminal is not None, str(rows))

    # --- editar por duplo clique ---------------------------------------
    grid = main_w.descendants(class_name="TRhemDataGrid")[0]
    grid.double_click_input(coords=(100, 60))
    edit_modal = wait_window(app, "Terminal", "TTerminalEditForm")
    shot(edit_modal, "02-modal-editar-terminal")
    edit = sorted(edit_modal.descendants(class_name="TEdit"), key=lambda e: e.rectangle().top)[0]
    edit.set_edit_text("Tablet QA UI Editado")
    click_button(edit_modal, "Salvar")
    time.sleep(2)
    rows = http("GET", f"/v1/establishments/{UNIT_ID}/table-terminals", None, token)["data"]
    terminal = next((r for r in rows if r["name"] == "Tablet QA UI Editado"), None)
    check("editar_terminal", terminal is not None)

    # --- menu de contexto + pareamento ---------------------------------
    grid.click_input(button="right", coords=(100, 60))
    time.sleep(0.5)
    popup = Desktop(backend="win32").window(class_name="#32768")
    shot(popup, "03-menu-contexto")
    send_keys("{DOWN}{DOWN}{ENTER}")  # Editar, Parear
    pair_modal = wait_window(app, "Parear terminal", "TPairingForm")
    shot(pair_modal, "04-modal-pareamento")
    click_button(pair_modal, "Fechar")
    time.sleep(1)

    # --- inativar / ativar (uma linha) ----------------------------------
    client = app.window(title="RhemAlice-Food - Administrativo")
    grid = client.descendants(class_name="TRhemDataGrid")[0]
    grid.click_input(button="right", coords=(100, 60)); time.sleep(0.4)
    send_keys("{DOWN}{DOWN}{DOWN}{DOWN}{ENTER}")  # editar, parear, revogar, inativar
    time.sleep(1.5)
    rows = http("GET", f"/v1/establishments/{UNIT_ID}/table-terminals", None, token)["data"]
    terminal = next((r for r in rows if r["name"] == "Tablet QA UI Editado"), None)
    check("inativar_terminal", terminal is not None and terminal["active"] is False, str(terminal))
    grid.click_input(button="right", coords=(100, 60)); time.sleep(0.4)
    send_keys("{DOWN}{DOWN}{DOWN}{DOWN}{DOWN}{ENTER}")  # ... ativar
    time.sleep(1.5)
    rows = http("GET", f"/v1/establishments/{UNIT_ID}/table-terminals", None, token)["data"]
    terminal = next((r for r in rows if r["name"] == "Tablet QA UI Editado"), None)
    check("ativar_terminal", terminal is not None and terminal["active"] is True)

    # --- excluir (sem histórico) ---------------------------------------
    extra = http("POST", f"/v1/establishments/{UNIT_ID}/table-terminals", {"name": "Descartável"}, token, 201)
    client = app.window(title="RhemAlice-Food - Administrativo")
    grid = client.descendants(class_name="TRhemDataGrid")[0]
    grid.click_input(button="right", coords=(100, 120)); time.sleep(0.4)
    send_keys("{DOWN}{DOWN}{DOWN}{DOWN}{DOWN}{DOWN}{ENTER}")  # ... excluir
    time.sleep(0.8)
    try:
        dlg = app.window(class_name="#32770")
        shot(dlg, "05-confirmacao-exclusao")
        dlg.child_window(title_re="Sim|Yes").click_input()
    except Exception as exc:
        REPORT["errors"].append(f"confirmacao_exclusao: {exc}")
    time.sleep(2)
    http("GET", f"/v1/establishments/{UNIT_ID}/table-terminals/{extra['id']}", None, token, 404)
    check("excluir_terminal", True)

    # --- configuração de dispositivos ----------------------------------
    net_btn = sorted([b for b in buttons(client)
                      if 330 < b.rectangle().top < 400 and b.rectangle().width() > 150],
                     key=lambda b: b.rectangle().left)
    if net_btn:
        net_btn[-1].click_input()
        netw = wait_window(app, "Configurar celulares e tablets", "TNetworkForm")
        shot(netw, "06-configurar-dispositivos")
        click_button(netw, "Fechar")
        check("configurar_dispositivos", True)
    else:
        check("configurar_dispositivos", False, "botão não localizado")

    # --- clientes -------------------------------------------------------
    main_w.set_focus()
    cat = next(p for p in main_w.descendants(class_name="TPanel") if p.window_text() == "Catálogo")
    cat.click_input()
    time.sleep(1.5)
    clientes = [b for b in buttons(main_w) if b.rectangle().width() > 120 and
                b.rectangle().top < main_w.rectangle().top + 180]
    # botão Clientes fica à esquerda de "Novo produto"
    clientes = sorted(clientes, key=lambda b: b.rectangle().left)
    if len(clientes) >= 2:
        clientes[0].click_input()
        cust = wait_window(app, "Clientes", "TCustomersForm")
        shot(cust, "07-cadastro-clientes")
        cust.close()
        check("cadastro_clientes", True)
    else:
        check("cadastro_clientes", False, "botão Clientes não localizado")

    # --- caracteres corrompidos e limites -------------------------------
    bad = []
    for w in app.windows(visible_only=True):
        title = w.window_text()
        if "Ã" in title or "Â" in title:
            bad.append(title)
    check("textos_sem_corrupcao", not bad, str(bad))

    (EVIDENCE / "report.json").write_text(json.dumps(REPORT, ensure_ascii=False, indent=2), encoding="utf-8")
    log({"report": str(EVIDENCE / "report.json")})
    desktop.terminate(); server.terminate()


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        import traceback; traceback.print_exc()
        REPORT["errors"].append(repr(exc))
        (EVIDENCE / "report.json").write_text(json.dumps(REPORT, ensure_ascii=False, indent=2), encoding="utf-8")
        raise
