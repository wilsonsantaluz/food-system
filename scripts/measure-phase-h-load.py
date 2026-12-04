"""Medição de carga local da Fase H: 10/25/50 pollers concorrentes em cardápio e painel.

Não simula 50 aparelhos físicos: mede o servidor real (Horse/Firebird) com credenciais de um
tablet e de um display, no mesmo processo e banco descartável. Registra latências, CPU, memória,
handles/threads e tamanho do cardápio em build/evidence/operational-web/phase-h/performance.json.
"""
import importlib.util
import json
import os
from pathlib import Path
import socket
import statistics
import subprocess
import tempfile
import threading
import time
import urllib.error
import urllib.request
import uuid

_spec = importlib.util.spec_from_file_location("test_security_api", Path(__file__).with_name("test-security-api.py"))
security = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(security)
ROOT = Path(__file__).resolve().parent.parent
EVIDENCE = ROOT / "build" / "evidence" / "operational-web" / "phase-h"
EVIDENCE.mkdir(parents=True, exist_ok=True)
LEVELS = (10, 25, 50)
ROUNDS = 3


class Http:
    def __init__(self, url):
        self.url = url
        self.opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))

    def call(self, method, path, body=None, headers=None):
        data = None
        head = {"Accept": "application/json"}
        if body is not None:
            data = json.dumps(body).encode()
            head["Content-Type"] = "application/json"
        head.update(headers or {})
        request = urllib.request.Request(self.url + path, data=data, headers=head, method=method)
        try:
            with self.opener.open(request, timeout=15) as response:
                payload = response.read()
                return response.status, dict(response.headers), payload
        except urllib.error.HTTPError as error:
            return error.code, dict(error.headers), error.read()


def cookie(headers, name):
    value = headers.get("Set-Cookie", "")
    for part in value.split(";"):
        if part.strip().startswith(name + "="):
            return part.strip().split("=", 1)[1]
    return ""


def process_metrics(pid):
    script = ("$p=Get-Process -Id %d; [ordered]@{cpu=$p.CPU; working_set=$p.WorkingSet64; "
              "handles=$p.HandleCount; threads=$p.Threads.Count} | ConvertTo-Json -Compress" % pid)
    result = subprocess.run(["powershell.exe", "-NoProfile", "-NonInteractive", "-Command", script],
                            capture_output=True, text=True, timeout=30)
    if result.returncode:
        return {}
    return json.loads(result.stdout)


def hardware():
    script = ("[ordered]@{cpu=(Get-CimInstance Win32_Processor | Select-Object -First 1 -ExpandProperty Name); "
              "cores=(Get-CimInstance Win32_ComputerSystem).NumberOfLogicalProcessors; "
              "memory=(Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory; "
              "os=(Get-CimInstance Win32_OperatingSystem).Caption} | ConvertTo-Json -Compress")
    result = subprocess.run(["powershell.exe", "-NoProfile", "-NonInteractive", "-Command", script],
                            capture_output=True, text=True, timeout=30)
    return json.loads(result.stdout) if not result.returncode else {}


def main():
    directory = tempfile.TemporaryDirectory(prefix="RhemAliceFood.Load.")
    env = os.environ.copy()
    env["RHEMALICE_FOOD_DATA_DIR"] = directory.name
    env["RHEMALICE_FOOD_HTTPS_PORT"] = "0"
    env["RHEMALICE_FOOD_API_BIND"] = "127.0.0.1"
    with socket.socket() as listener:
        listener.bind(("127.0.0.1", 0))
        port = listener.getsockname()[1]
    env["RHEMALICE_FOOD_API_PORT"] = str(port)
    url = f"http://127.0.0.1:{port}"
    initialized = security.tool(env)
    if initialized.returncode:
        raise RuntimeError(initialized.stderr)
    server = subprocess.Popen([str(security.BIN / "RhemAliceFood.Server.exe")], stdin=subprocess.PIPE,
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=env)
    http = Http(url)
    try:
        for _ in range(100):
            try:
                if http.call("GET", "/health")[0] == 200:
                    break
            except OSError:
                time.sleep(0.1)
        token = json.loads(http.call("POST", "/v1/sessions",
                                     {"login": security.LOGIN, "password": security.PUBLIC_PASSWORD})[2])["token"]
        auth = {"Authorization": "Bearer " + token}

        def post(path, body, status=201):
            code, _, payload = http.call("POST", path, body, auth)
            assert code == status, (path, code, payload[:300])
            return json.loads(payload)

        suffix = uuid.uuid4().hex[:6]
        group = post("/v1/economic-groups", {"name": "Carga " + suffix})
        company = post("/v1/companies", {"name": "Carga " + suffix, "economic_group_id": group["id"]})
        unit = post("/v1/establishments", {"name": "Carga", "company_id": company["id"]})
        cbase, ebase = f"/v1/companies/{company['id']}", f"/v1/establishments/{unit['id']}"
        measure = post(cbase + "/units", {"code": "UN", "description": "Unidade"})
        category = post(cbase + "/categories", {"name": "Pratos"})
        products = []
        for index in range(30):
            product = post(cbase + "/products", {"code": f"LOAD{index:02d}",
                                                 "description": f"Produto de carga {index:02d}",
                                                 "category_id": category["id"], "unit_id": measure["id"]})
            post(ebase + "/prices", {"product_id": product["id"], "channel": "salon",
                                     "valid_from": "2020-01-01T00:00:00Z", "amount_cents": 1000 + index})
            products.append(product)
        menu = post(ebase + "/menus", {"name": "Salão", "channel": "salon"})
        for index, product in enumerate(products):
            post(ebase + "/menu-items", {"menu_id": menu["id"], "product_id": product["id"], "position": index})
        sector = post(ebase + "/production-sectors", {"name": "Cozinha"})
        post(ebase + "/sector-categories", {"category_id": category["id"], "production_sector_id": sector["id"]})

        terminal = post(ebase + "/table-terminals", {"name": "Carga Tablet"})
        code = post(f"{ebase}/table-terminals/{terminal['id']}/pairing-code", {})
        status, headers, payload = http.call("POST", "/v1/tablet/pairing", {"code": code["code"]},
                                             {"X-RhemAlice-Terminal": "1"})
        assert status == 201, payload[:300]
        terminal_cookie = cookie(headers, "rf_terminal")

        display = post(ebase + "/table-terminals", {"name": "Carga TV", "kind": "display"})
        code = post(f"{ebase}/table-terminals/{display['id']}/pairing-code", {})
        status, headers, payload = http.call("POST", "/v1/public/panel/pairing",
                                             {"code": code["code"], "platform": "test", "model": "load"},
                                             {"X-RhemAlice-Panel": "1"})
        assert status == 201, payload[:300]
        panel_cookie = cookie(headers, "rf_panel")

        report = {"hardware": hardware(), "endpoint": url, "menu_items": len(products),
                  "levels": [], "note": "Pollers concorrentes com as credenciais de um tablet e de um display; "
                                        "não são 50 aparelhos físicos."}
        for level in LEVELS:
            barrier = threading.Barrier(level)
            latencies = {"menu": [], "panel": []}
            errors = []
            sizes = []
            lock = threading.Lock()

            def worker(kind):
                path = "/v1/tablet/menu" if kind == "menu" else "/v1/public/panel"
                cookie_value = terminal_cookie if kind == "menu" else panel_cookie
                cookie_name = "rf_terminal" if kind == "menu" else "rf_panel"
                barrier.wait()
                for _ in range(ROUNDS):
                    start = time.perf_counter()
                    try:
                        status, _, payload = http.call("GET", path, headers={"Cookie": f"{cookie_name}={cookie_value}"})
                        elapsed = (time.perf_counter() - start) * 1000
                        with lock:
                            if status == 200:
                                latencies[kind].append(elapsed)
                                if kind == "menu":
                                    sizes.append(len(payload))
                            else:
                                try:
                                    code = json.loads(payload).get("error", "")
                                except Exception:
                                    code = ""
                                errors.append((kind, status, code))
                    except Exception as error:  # rede/timeout contam como erro, sem inflar latência
                        with lock:
                            errors.append((kind, repr(error)))

            baseline = process_metrics(server.pid)
            started = time.time()
            threads = [threading.Thread(target=worker, args=("menu" if index % 2 == 0 else "panel",))
                       for index in range(level)]
            for thread in threads:
                thread.start()
            for thread in threads:
                thread.join()
            duration = time.time() - started
            final = process_metrics(server.pid)

            def summary(values):
                ordered = sorted(values)
                return {"count": len(ordered),
                        "p50_ms": round(statistics.median(ordered), 1) if ordered else None,
                        "p95_ms": round(ordered[min(len(ordered) - 1, int(len(ordered) * 0.95))], 1) if ordered else None,
                        "max_ms": round(max(ordered), 1) if ordered else None}

            report["levels"].append({
                "pollers": level, "requests": level * ROUNDS, "seconds": round(duration, 2),
                "errors": len(errors), "error_samples": errors[:5],
                "menu": summary(latencies["menu"]), "panel": summary(latencies["panel"]),
                "menu_bytes": max(sizes) if sizes else 0,
                "process": {"before": baseline, "after": final,
                            "cpu_seconds": round((final.get("cpu", 0) - baseline.get("cpu", 0)), 2),
                            "working_set_delta": final.get("working_set", 0) - baseline.get("working_set", 0)},
            })
            print(json.dumps(report["levels"][-1], ensure_ascii=False), flush=True)
        (EVIDENCE / "performance.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
        print(json.dumps({"ok": True, "evidence": str(EVIDENCE / "performance.json")}, ensure_ascii=False))
    finally:
        if server.poll() is None:
            server.communicate(input="\n", timeout=10)
        directory.cleanup()


if __name__ == "__main__":
    main()
