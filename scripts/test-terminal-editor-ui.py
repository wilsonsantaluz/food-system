"""Real terminal modal/context-menu regression in an isolated database and Desktop profile.

Does not kill other Desktop instances or touch the installed database. Requires an interactive
Windows desktop, Pillow and pywinauto. Captures both installed light/dark VCL styles.
"""
import ctypes
from ctypes import wintypes as W
import json
import os
from pathlib import Path
import socket
import subprocess
import tempfile
import time
import urllib.error
import urllib.request

from PIL import ImageGrab
from pywinauto import Application, Desktop, mouse
from pywinauto.keyboard import send_keys

ROOT = Path(__file__).resolve().parent.parent
BIN = Path(os.environ.get('RHEMALICE_FOOD_BUILD_DIR') or ROOT / 'build/delphi')
OUT = ROOT / 'build/evidence/terminal-editor'
ui = ctypes.WinDLL('user32')
ui.SendMessageW.argtypes = [W.HWND, W.UINT, W.WPARAM, W.LPARAM]
ui.SendMessageW.restype = W.LPARAM
ui.GetMenuItemCount.argtypes = [W.HMENU]
ui.GetMenuStringW.argtypes = [W.HMENU, W.UINT, W.LPWSTR, ctypes.c_int, W.UINT]
ui.GetMenuItemRect.argtypes = [W.HWND, W.HMENU, W.UINT, ctypes.POINTER(W.RECT)]
ui.GetMenuState.argtypes = [W.HMENU, W.UINT, W.UINT]
ui.SetWindowPos.argtypes = [W.HWND, W.HWND, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int, W.UINT]
ui.GetParent.argtypes = [W.HWND]
ui.GetParent.restype = W.HWND
ui.GetDlgCtrlID.argtypes = [W.HWND]


def wait_for(check, message, timeout=15):
    limit = time.monotonic() + timeout
    while time.monotonic() < limit:
        try:
            result = check()
            if result:
                return result
        except (OSError, RuntimeError):
            pass
        time.sleep(.2)
    raise AssertionError(message)


def click(window, caption):
    button = next(c for c in window.descendants() if c.class_name() in ('TRhemButton', 'TButton')
                  and c.window_text().replace('&', '') == caption and c.is_visible())
    wait_for(button.is_enabled, caption+' is disabled')
    if button.class_name() == 'TButton':
        # BN_CLICKED, without relying on which other application currently owns keyboard focus.
        ui.SendMessageW(ui.GetParent(button.handle), 0x111, ui.GetDlgCtrlID(button.handle) & 0xFFFF, button.handle)
    else:
        button.click()


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    results = []
    with tempfile.TemporaryDirectory(prefix='RhemTerminalEditor.') as directory:
        data = Path(directory)
        with socket.socket() as listener:
            listener.bind(('127.0.0.1', 0))
            port = listener.getsockname()[1]
        url = f'http://127.0.0.1:{port}'
        env = os.environ.copy()
        env.update(RHEMALICE_FOOD_DATA_DIR=str(data), RHEMALICE_FOOD_API_PORT=str(port),
                   RHEMALICE_FOOD_HTTPS_PORT='0', RHEMALICE_FOOD_CONFIG=str(data/'absent.ini'),
                   RHEMALICE_FOOD_API_URL=url, RHEMALICE_FOOD_DESKTOP_DATA_DIR=str(data/'desktop'))
        profile = data/'desktop'
        profile.mkdir()
        (profile/'theme.txt').write_text('Glow', encoding='utf-8')
        login, password = 'terminal.ui.qa', 'Public terminal UI fixture 2026!'
        bootstrap = '\n'.join(['CRIAR ADMINISTRADOR', login, 'Terminal UI QA', password, password, ''])
        prepared = subprocess.run([str(BIN/'RhemAliceFood.AdminTool.exe'), 'bootstrap'], input=bootstrap,
                                  capture_output=True, text=True, env=env, timeout=60)
        assert prepared.returncode == 0, prepared.stdout + prepared.stderr
        server = subprocess.Popen([str(BIN/'RhemAliceFood.Server.exe')], env=env,
                                  stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        desktop = None
        token = ''

        def request(method, path, body=None, expected=200):
            headers = {'Content-Type': 'application/json'}
            if token:
                headers['Authorization'] = 'Bearer ' + token
            req = urllib.request.Request(url+path, data=json.dumps(body).encode() if body is not None else None,
                                         headers=headers, method=method)
            try:
                response = urllib.request.urlopen(req, timeout=10)
            except urllib.error.HTTPError as error:
                response = error
            with response:
                payload = response.read()
                assert response.status == expected, (method, path, response.status, payload)
                return json.loads(payload) if payload else None

        def shot(window, name):
            ui.SetWindowPos(window.handle, W.HWND(-1), 0, 0, 0, 0, 0x43)
            time.sleep(.25)
            r = window.rectangle()
            ImageGrab.grab(bbox=(r.left, r.top, r.right, r.bottom)).save(OUT/(name+'.png'))
            ui.SetWindowPos(window.handle, W.HWND(-2), 0, 0, 0, 0, 0x03)

        try:
            wait_for(lambda: request('GET', '/health'), 'Server did not start', 30)
            token = request('POST', '/v1/sessions', {'login': login, 'password': password}, 201)['token']
            group = request('POST', '/v1/economic-groups', {'name': 'Terminal UI'}, 201)
            company = request('POST', '/v1/companies', {'name': 'Terminal UI', 'economic_group_id': group['id']}, 201)
            unit = request('POST', '/v1/establishments', {'name': 'Unidade UI', 'company_id': company['id']}, 201)
            path = '/v1/establishments/'+unit['id']+'/table-terminals'
            terminal = request('POST', path, {'name': 'Terminal salvo QA'}, 201)
            desktop = subprocess.Popen([str(BIN/'RhemAliceFood.Desktop.exe')], env=env)
            app = Application(backend='win32').connect(process=desktop.pid, timeout=20)
            access = app.window(title='RhemAlice-Food - Acesso')
            access.wait('visible', timeout=20)
            edits = sorted(access.descendants(class_name='TEdit'), key=lambda c: c.rectangle().top)
            edits[0].set_edit_text(login)
            edits[1].set_edit_text(password)
            time.sleep(1)
            click(access, 'Entrar no sistema')
            main_window = app.window(title='RhemAlice-Food - Administrativo')
            try:
                main_window.wait('visible', timeout=20)
            except Exception:
                visible = [w for w in app.windows() if w.is_visible()]
                print('Visible windows: '+repr([(w.class_name(), w.window_text()) for w in visible]), flush=True)
                if visible:
                    shot(visible[0], 'login-failure')
                raise
            print('Login completed', flush=True)
            time.sleep(2)  # Context/permissions load asynchronously after the main form is shown.
            next(c for c in main_window.descendants(class_name='TPanel')
                 if c.window_text() == 'Salão e mesas').click()
            frame = wait_for(lambda: next((c for c in main_window.descendants(class_name='TFloorFrame')
                                          if c.is_visible()), None), 'Floor frame did not open')
            tabs = max(frame.descendants(class_name='TRhemTabBar'), key=lambda c: c.rectangle().width())
            ui.SendMessageW(tabs.handle, 0x9A2, 3, 0)
            time.sleep(1.5)

            def grid():
                return next(c for c in app.window(title='RhemAlice-Food - Administrativo').descendants(
                    class_name='TRhemDataGrid') if c.is_visible())

            def edit_modal():
                grid().double_click_input(coords=(100, 75))
                modal = app.window(title='Terminal', class_name='TTerminalEditForm')
                modal.wait('visible', timeout=8)
                return modal

            def menu(capture=None):
                grid().click_input(button='right', coords=(100, 75))
                popup = Desktop(backend='win32').window(class_name='#32768', process=desktop.pid)
                popup.wait('visible', timeout=5)
                handle = ui.SendMessageW(popup.handle, 0x1E1, 0, 0)
                entries = []
                for index in range(ui.GetMenuItemCount(handle)):
                    text = ctypes.create_unicode_buffer(256)
                    ui.GetMenuStringW(handle, index, text, 256, 0x400)
                    entries.append((index, text.value.replace('&', ''), not (ui.GetMenuState(handle, index, 0x400) & 3)))
                if capture:
                    r = popup.rectangle()
                    image = ImageGrab.grab(bbox=(r.left, r.top, r.right, r.bottom))
                    image.save(OUT/(capture+'.png'))
                    assert sum(1 for red, green, blue in image.convert('RGB').getdata()
                               if red > 240 and green < 30 and blue > 240) == 0, 'Pink bitmap background'
                return handle, entries

            def action(caption, capture=None):
                handle, entries = menu(capture)
                index, _, enabled = next(entry for entry in entries if entry[1] == caption)
                assert enabled, caption+' is disabled'
                r = W.RECT()
                assert ui.GetMenuItemRect(0, handle, index, ctypes.byref(r))
                mouse.click(coords=((r.left+r.right)//2, (r.top+r.bottom)//2))

            def confirm():
                def accept():
                    for window in app.windows():
                        for button in window.descendants(class_name='TButton'):
                            if button.is_visible() and button.window_text().replace('&', '').lower() in ('sim', 'yes'):
                                button.click_input()
                                return True
                wait_for(accept, 'Confirmation did not appear')

            modal = edit_modal()
            field = modal.descendants(class_name='TEdit')[0]
            assert field.window_text() == terminal['name'], 'Saved name was not loaded'
            shot(modal, 'edit-dark')
            field.set_edit_text('')
            click(modal, 'Salvar')
            time.sleep(.5)
            assert modal.is_visible()
            assert request('GET', path+'/'+terminal['id'])['name'] == terminal['name']
            shot(modal, 'required-name-dark')
            field.set_edit_text('Terminal editado QA')
            click(modal, 'Salvar')
            wait_for(lambda: request('GET', path+'/'+terminal['id'])['name'] == 'Terminal editado QA', 'Rename was not saved')
            time.sleep(.7)
            results.append('existing name loaded; blank rejected; named edit saved')

            for theme in ('light', 'dark'):
                main_window = app.window(title='RhemAlice-Food - Administrativo')
                next(c for c in main_window.descendants(class_name='TPanel')
                     if c.window_text() == 'Alternar tema claro/escuro').click()
                time.sleep(1)
                modal = edit_modal()
                assert modal.descendants(class_name='TEdit')[0].window_text() == 'Terminal editado QA'
                shot(modal, 'edit-'+theme)
                click(modal, 'Cancelar')
                menu('menu-'+theme)
                send_keys('{ESC}')
            action('Inativar selecionados')
            confirm()
            wait_for(lambda: request('GET', path+'/'+terminal['id'])['active'] is False, 'Deactivation failed')
            time.sleep(1)
            action('Ativar selecionados', 'menu-inactive-dark')
            wait_for(lambda: request('GET', path+'/'+terminal['id'])['active'] is True, 'Activation failed')
            assert request('GET', path+'/'+terminal['id'])['name'] == 'Terminal editado QA'
            time.sleep(1)
            action('Excluir definitivamente...')
            confirm()
            wait_for(lambda: request('GET', path)['data'] == [], 'Permanent delete failed')
            results.append('context menu: deactivate, activate preserving name, permanent delete passed')
            print(json.dumps(results, ensure_ascii=True), flush=True)
        finally:
            if desktop and desktop.poll() is None:
                desktop.terminate()
                desktop.wait(timeout=15)
            if server.poll() is None:
                try:
                    server.communicate(input=b'\n', timeout=20)
                except subprocess.TimeoutExpired:
                    server.kill()
                    server.wait()
            (OUT/'results.json').write_text(json.dumps(results, indent=2), encoding='utf-8')


if __name__ == '__main__':
    main()
