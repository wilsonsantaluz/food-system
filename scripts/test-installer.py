"""Real elevated Windows installer tests; unique service/ports/data, no production resources.

Runs with Windows PowerShell 5.1 and PS7 (PWSH_EXE can point to a portable install).
Uses the real Delphi build, SCM, HTTP.sys, certificates, firewall and Firebird.
"""
import ctypes
import hashlib
import http.client
import json
import os
from pathlib import Path
import shutil
import socket
import ssl
import subprocess
import tempfile
import unittest
import uuid
import winreg

ROOT = Path(__file__).resolve().parent.parent
BIN = Path(os.environ.get('RHEMALICE_FOOD_BUILD_DIR') or ROOT / 'build/delphi')


def free_port():
    with socket.socket() as sock:
        sock.bind(('127.0.0.1', 0))
        return sock.getsockname()[1]


class InstallerTests(unittest.TestCase):
    def exercise(self, shell):
        self.assertTrue(ctypes.windll.shell32.IsUserAnAdmin(), 'Run elevated')
        self.assertTrue((BIN / 'RhemAliceFood.Server.exe').exists())
        with tempfile.TemporaryDirectory(prefix='RhemAlice Installer (test) ') as folder:
            base = Path(folder)
            install, data = base / 'Program Files (x86)' / 'RhemAliceFood', base / 'Data (preserved)'
            name = 'RhemInstallerTest' + uuid.uuid4().hex[:10]
            ini = data / 'RhemAliceFood.Server.ini'
            port, tls = free_port(), free_port()
            while tls == port:
                tls = free_port()
            common = ['-InstallDir', str(install), '-DataDir', str(data), '-Name', name,
                      '-Port', str(port), '-HttpsPort', str(tls)]

            def ps(*args):
                print(f'{shell}: {args[0]} {args[1][:110]}', flush=True)
                result = subprocess.run([shell, '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass',
                                         *args], capture_output=True, text=True, errors='replace', timeout=420)
                self.assertEqual(0, result.returncode, result.stdout + result.stderr)
                return result.stdout

            def run_install(keep_settings=False):
                options = common[:-4] if keep_settings else common
                output = ps('-File', str(ROOT / 'scripts/install-server.ps1'), '-PackageDir', str(BIN), *options)
                self.assertIn('Pronto.', output)

            def snapshot():
                command = f"$n='{name}'; [ordered]@{{rules=@(Get-NetFirewallRule -Group ('RhemAlice-Food ('+$n+')') | Select-Object -ExpandProperty Name | Sort-Object); certs=@(Get-ChildItem Cert:\\LocalMachine\\My | Where-Object FriendlyName -like ('*('+$n+')*') | Select-Object -ExpandProperty Thumbprint | Sort-Object)}} | ConvertTo-Json -Compress"
                state = json.loads(ps('-Command', command))
                for kind, selector in [('sslcert', f'ipport=0.0.0.0:{tls}'),
                                       ('urlacl', f'url=http://+:{port}/'),
                                       ('urlacl', f'url=https://+:{tls}/')]:
                    result = subprocess.run(['netsh.exe', 'http', 'show', kind, selector],
                                            capture_output=True, timeout=30)
                    self.assertEqual(0, result.returncode, result.stdout + result.stderr)
                    state[selector] = result.stdout.decode(errors='replace')
                return state

            def verify():
                with winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, 'SYSTEM\\CurrentControlSet\\Services\\' + name) as key:
                    self.assertEqual(f'"{install / "RhemAliceFood.Server.exe"}" --service {name}', winreg.QueryValueEx(key, 'ImagePath')[0])
                    self.assertEqual(2, winreg.QueryValueEx(key, 'Start')[0])
                    self.assertEqual(1, winreg.QueryValueEx(key, 'DelayedAutoStart')[0])
                    self.assertEqual('RhemAlice-Food Server', winreg.QueryValueEx(key, 'DisplayName')[0])
                # Windows trusts the installer CA; Python trusts its exported certificate explicitly.
                ca = (data / 'certificates/rhemalice-food-ca.crt').read_bytes()
                context = ssl.create_default_context(cadata=ssl.DER_cert_to_PEM_cert(ca))
                for conn in (http.client.HTTPConnection('127.0.0.1', port, timeout=10),
                             http.client.HTTPSConnection('localhost', tls, context=context, timeout=10)):
                    try:
                        conn.request('GET', '/health')
                        response = conn.getresponse()
                        self.assertEqual(200, response.status)
                        self.assertEqual('ok', json.loads(response.read())['status'])
                    finally:
                        conn.close()

            def sql(statement):
                result = subprocess.run([str(install / 'firebird/isql.exe'), '-bail', '-user', 'SYSDBA',
                                         str(data / 'rhemalice-food.fdb')], input=statement + '\nquit;\n',
                                        capture_output=True, text=True, timeout=30, cwd=install / 'firebird')
                self.assertEqual(0, result.returncode, result.stdout + result.stderr)
                return result.stdout

            try:
                run_install()  # clean installation, spaces and parentheses, service start, both health checks
                verify()
                # Administrador inicial: o instalador não cria credencial padrão; o AdminTool exige
                # confirmação e senha forte. O login é provado pela API do serviço instalado.
                ps('-Command', f"Stop-Service '{name}'; (Get-Service '{name}').WaitForStatus('Stopped','00:00:30')")
                admin_env = os.environ.copy()
                admin_env.update({"RHEMALICE_FOOD_CONFIG": str(ini), "RHEMALICE_FOOD_DATA_DIR": str(data),
                                  "RHEMALICE_FOOD_API_PORT": str(port), "RHEMALICE_FOOD_HTTPS_PORT": "0"})
                login, password = 'admin.phaseh', 'PhaseH-Installer-2026!'
                bootstrap = subprocess.run([str(install / 'RhemAliceFood.AdminTool.exe'), 'bootstrap'],
                                           input="\n".join(['CRIAR ADMINISTRADOR', login, 'Admin Fase H',
                                                             password, password, '']) + "\n",
                                           capture_output=True, text=True, env=admin_env, timeout=60)
                self.assertEqual(0, bootstrap.returncode, bootstrap.stdout + bootstrap.stderr)
                self.assertNotIn(password, bootstrap.stdout + bootstrap.stderr)
                ps('-Command', f"Start-Service '{name}'; (Get-Service '{name}').WaitForStatus('Running','00:00:30')")
                conn = http.client.HTTPConnection('127.0.0.1', port, timeout=10)
                conn.request('POST', '/v1/sessions', json.dumps({"login": login, "password": password}),
                             {"Content-Type": "application/json"})
                response = conn.getresponse()
                self.assertEqual(201, response.status, response.read())
                response.read()
                conn.request('POST', '/v1/sessions', json.dumps({"login": "admin", "password": "admin"}),
                             {"Content-Type": "application/json"})
                self.assertEqual(401, conn.getresponse().status)
                conn.close()
                first = snapshot()
                self.assertEqual(2, len(first['rules']))
                ps('-Command', f"Stop-Service '{name}'; (Get-Service '{name}').WaitForStatus('Stopped','00:00:30')")
                sql("create table INSTALLER_SENTINEL (ID integer); insert into INSTALLER_SENTINEL values (970097); commit;")
                ini = data / 'RhemAliceFood.Server.ini'
                with ini.open('a', encoding='utf-8') as stream:
                    stream.write('\n[CustomerPreserved]\nMarker=keep-097\n')
                marker = data / 'images/customer-sentinel.bin'
                marker.parent.mkdir(exist_ok=True)
                marker.write_bytes(b'customer-data-preserved-097')
                # Reproduce the state of 0.9.6 failure: binaries/config/TLS/firewall, no service.
                ps('-File', str(ROOT / 'scripts/install-service.ps1'), '-Name', name, '-Uninstall')
                run_install()
                verify()
                self.assertEqual(first, snapshot(), 'Partial repair must reuse certificates and firewall IDs')
                # A distinct older PE overlay forces replacement, even with identical server code.
                ps('-Command', f"$id_=(Get-CimInstance Win32_Service -Filter \"Name='{name}'\").ProcessId; Stop-Service '{name}'; (Get-Service '{name}').WaitForStatus('Stopped','00:00:30'); $p=Get-Process -Id $id_ -ErrorAction SilentlyContinue; if ($p) {{ $p | Wait-Process -Timeout 60 }}")
                server = install / 'RhemAliceFood.Server.exe'
                with server.open('ab') as stream:
                    stream.write(b'installer-previous-version-fixture')
                ps('-Command', f"Start-Service '{name}'; (Get-Service '{name}').WaitForStatus('Running','00:00:30')")
                run_install(keep_settings=True)  # running service; ports omitted, preserve INI settings
                verify()
                self.assertEqual(hashlib.sha256((BIN / 'RhemAliceFood.Server.exe').read_bytes()).digest(),
                                 hashlib.sha256(server.read_bytes()).digest())
                self.assertEqual(first, snapshot(), 'Update must reuse certificates and firewall IDs')
                self.assertIn('Marker=keep-097', ini.read_text(encoding='utf-8-sig'))
                self.assertEqual(b'customer-data-preserved-097', marker.read_bytes())
                ps('-Command', f"Stop-Service '{name}'; (Get-Service '{name}').WaitForStatus('Stopped','00:00:30')")
                self.assertIn('970097', sql('select ID from INSTALLER_SENTINEL;'))
                print(f'{shell}: clean + partial repair + running-service update; quoted ImagePath; delayed-auto; HTTP/HTTPS; DB/config/data preserved', flush=True)
            finally:
                had_database = (data / 'rhemalice-food.fdb').exists()
                ps('-File', str(ROOT / 'scripts/install-server.ps1'), *common, '-Uninstall', '-RemoveCertificates')
                if had_database:
                    self.assertTrue(ini.exists())
                    self.assertTrue((data / 'rhemalice-food.fdb').exists())
                # Wait for final process teardown, not only the SCM Stopped notification.
                escaped = str(install / 'RhemAliceFood.Server.exe').replace("'", "''")
                ps('-Command', f"$p=Get-Process RhemAliceFood.Server -ErrorAction SilentlyContinue | Where-Object Path -eq '{escaped}'; if ($p) {{ $p | Wait-Process -Timeout 60 }}")

    def test_windows_powershell_51(self):
        self.exercise('powershell.exe')

    def test_powershell_7(self):
        shell = os.environ.get('PWSH_EXE') or shutil.which('pwsh')
        self.assertTrue(shell, 'Set PWSH_EXE or install PowerShell 7; compatibility must be tested')
        self.exercise(shell)


if __name__ == '__main__':
    unittest.main(verbosity=2)
