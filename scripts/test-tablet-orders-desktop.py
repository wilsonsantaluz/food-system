"""Captura a tela Pedidos do Desktop com uma comanda que recebeu itens do tablet (Fase 9.4).

API real descartável: comanda aberta pelo funcionário, um item lançado no Desktop (pendente) e um
envio do tablet (enviado, coluna Origem = Tablet). Exige a área de trabalho interativa do Windows e o
build Delphi. Grava as capturas em build/evidence/tablet-orders; nunca usa o banco da aplicação.
"""
import importlib.util
from pathlib import Path
import subprocess
import unittest

_spec = importlib.util.spec_from_file_location("tablet_orders_api", Path(__file__).with_name("test-tablet-orders-api.py"))
tablet_orders = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(tablet_orders)
ROOT = Path(__file__).resolve().parent.parent


class TabletOrdersDesktopTests(unittest.TestCase):
    def test_capture_orders_with_tablet_items_in_both_themes(self):
        fixture = tablet_orders.TabletOrdersApiTests
        fixture.setUpClass()
        try:
            case = fixture("test_submit_batch_idempotent_and_visible_on_desktop")
            case.setUp()
            _, unit, case.products, options, _, secret = case.setup_table()
            order = case.open_order(unit)
            case.ok("POST", f"{unit['base']}/orders/{order['id']}/items", {"product_id": case.products["SUCO"]},
                    status=201)
            code, _, body = case.submit(secret, order["id"], [case.burger(options, ["Bacon"], note="sem cebola"),
                                                              case.juice(2)])
            self.assertEqual(201, code, body)
            directory = Path(fixture.directory.name)
            security = tablet_orders.terminals.security
            (directory / "demo-credentials.txt").write_text(
                "login=" + security.LOGIN + "\npassword=" + security.PUBLIC_PASSWORD + "\n", encoding="utf-8")
            fixture.stop_server()
            command = ("& { param($script, $data, $port, $output) & $script -DataDir $data -Port $port "
                       "-Output $output -Pages @('orders') }")
            output = ROOT / "build/evidence/tablet-orders"
            output.mkdir(parents=True, exist_ok=True)
            capture = subprocess.run([
                "powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", command,
                str(ROOT / "scripts/capture-ui.ps1"), str(directory), str(fixture.port), str(output)],
                capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=180)
            (ROOT / "build/phase-tablet-orders-capture.log").write_text(capture.stdout + capture.stderr,
                                                                       encoding="utf-8")
            self.assertEqual(0, capture.returncode, capture.stdout + capture.stderr)
            for theme in ("light", "dark"):
                self.assertIn(f"captura: orders-options-{theme}.png", capture.stdout)
        finally:
            fixture.tearDownClass()


if __name__ == "__main__":
    unittest.main(verbosity=2)
