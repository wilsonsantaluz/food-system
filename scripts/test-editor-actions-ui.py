"""Real Save/Cancel state regression in an isolated database and Desktop profile.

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
from pywinauto import Application, mouse

ROOT = Path(__file__).resolve().parent.parent
BIN = Path(os.environ.get('RHEMALICE_FOOD_BUILD_DIR') or ROOT / 'build/delphi')
OUT = ROOT / 'build/evidence/editor-actions'
ui = ctypes.WinDLL('user32')
ui.SendMessageW.argtypes = [W.HWND, W.UINT, W.WPARAM, W.LPARAM]
ui.SendMessageW.restype = W.LPARAM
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
            base = '/v1/establishments/'+unit['id']
            room = request('POST', base+'/rooms', {'name': 'Sala QA'}, 201)
            request('POST', base+'/rooms', {'name': 'Varanda QA'}, 201)
            table = request('POST', base+'/tables', {'room_id': room['id'], 'identification': 'M06', 'capacity': 4}, 201)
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
            ui.SendMessageW(tabs.handle, 0x9A2, 1, 0)
            time.sleep(1.5)

            def grid():
                return next(c for c in app.window(title='RhemAlice-Food - Administrativo').descendants(
                    class_name='TRhemDataGrid') if c.is_visible())

            def buttons():
                visible = [c for c in app.window(title='RhemAlice-Food - Administrativo').descendants(
                    class_name='TRhemButton') if c.is_visible()]
                return (next(c for c in visible if c.window_text() == 'Salvar'),
                        next(c for c in visible if c.window_text() == 'Cancelar'))

            grid().double_click_input(coords=(100, 75))
            time.sleep(.5)
            save, cancel = buttons()
            assert not save.is_enabled() and cancel.is_enabled(), 'Clean record must not enable Save'
            name = next(c for c in main_window.descendants(class_name='TEdit')
                        if c.is_visible() and c.window_text() == 'M06')
            name.set_edit_text('M07')
            assert save.is_enabled() and cancel.is_enabled()
            name.set_edit_text(' M06 ')
            assert not save.is_enabled(), 'Whitespace normalization must remain clean'
            name.set_edit_text('M06')
            active = next(c for c in main_window.descendants(class_name='TCheckBox') if c.is_visible())
            active.click()
            assert save.is_enabled(), 'Checkbox changes must enable Save'
            active.click()
            assert not save.is_enabled(), 'Restoring checkbox must disable Save'
            number = next(c for c in main_window.descendants(class_name='TEdit')
                          if c.is_visible() and c.window_text() == '4')
            number.set_edit_text('6'); assert save.is_enabled()
            number.set_edit_text('4'); assert not save.is_enabled()
            combo = next(c for c in main_window.descendants(class_name='TComboBox')
                         if c.is_visible() and c.window_text() == 'Sala QA')
            def select_room(text):
                # Native CBN_SELCHANGE; mask VCL control IDs to their low word.
                ui.SendMessageW(combo.handle, 0x14E, combo.item_texts().index(text), 0)
                ui.SendMessageW(ui.GetParent(combo.handle), 0x111,
                                (1 << 16) | (ui.GetDlgCtrlID(combo.handle) & 0xFFFF), combo.handle)
            select_room('Varanda QA'); assert save.is_enabled()
            select_room('Sala QA'); assert not save.is_enabled()
            results.append('clean, text, trim, checkbox, numeric and combo changes/reverts passed')

            for theme in ('dark', 'light'):
                main_window = app.window(title='RhemAlice-Food - Administrativo')
                save, cancel = buttons()
                sr, cr = save.rectangle(), cancel.rectangle()
                dpi = ui.GetDpiForWindow(save.handle)
                gap = sr.left-cr.right
                assert gap >= round(12*dpi/96), (gap, dpi)
                assert not save.is_enabled() and cancel.is_enabled()
                shot(main_window, 'table-clean-'+theme)
                name = next(c for c in main_window.descendants(class_name='TEdit')
                            if c.is_visible() and c.window_text() == 'M06')
                name.set_edit_text('M07')
                assert save.is_enabled()
                mouse.move(coords=(cr.left+cr.width()//2, cr.top+cr.height()//2))
                shot(main_window, 'table-dirty-hover-'+theme)
                name.set_edit_text('M06')
                results.append({'theme': theme, 'dpi': dpi, 'gap': gap, 'clean_and_dirty': True})
                next(c for c in main_window.descendants(class_name='TPanel')
                     if c.window_text() == 'Alternar tema claro/escuro').click()
                time.sleep(.7)
                assert not buttons()[0].is_enabled(), 'Theme switch must not dirty record'

            main_window = app.window(title='RhemAlice-Food - Administrativo')
            name = next(c for c in main_window.descendants(class_name='TEdit')
                        if c.is_visible() and c.window_text() == 'M06')
            name.set_edit_text('')
            click(main_window, 'Salvar')
            assert buttons()[0].is_enabled() and buttons()[1].is_enabled()
            assert request('GET', base+'/tables/'+table['id'])['identification'] == 'M06'
            name.set_edit_text('M07')
            click(main_window, 'Salvar')
            wait_for(lambda: request('GET', base+'/tables/'+table['id'])['identification'] == 'M07',
                     'Table change was not persisted')
            time.sleep(.7)
            assert not any(c.is_visible() and c.window_text() == 'Cancelar'
                           for c in main_window.descendants(class_name='TRhemButton'))
            grid().double_click_input(coords=(100, 75))
            time.sleep(.3)
            assert not buttons()[0].is_enabled() and buttons()[1].is_enabled()
            click(main_window, 'Cancelar')
            click(main_window, 'Nova mesa')
            assert not buttons()[0].is_enabled() and buttons()[1].is_enabled()
            name = max((c for c in main_window.descendants(class_name='TEdit')
                        if c.is_visible() and not c.window_text() and c.is_enabled()),
                       key=lambda c: c.rectangle().width())
            name.set_edit_text('M08'); assert buttons()[0].is_enabled()
            click(main_window, 'Cancelar')
            assert request('GET', base+'/tables')['meta']['total'] == 1
            results.append('validation failure retained edit; save persisted and closed; clean cancel and new cancel passed')

            tabs = max(main_window.descendants(class_name='TRhemTabBar'), key=lambda c: c.rectangle().width())
            ui.SendMessageW(tabs.handle, 0x9A2, 3, 0)
            time.sleep(.7)
            grid().double_click_input(coords=(100, 75))
            modal = app.window(title='Terminal', class_name='TTerminalEditForm')
            modal.wait('visible', timeout=8)
            save = next(c for c in modal.descendants(class_name='TRhemButton') if c.window_text() == 'Salvar')
            cancel = next(c for c in modal.descendants(class_name='TRhemButton') if c.window_text() == 'Cancelar')
            assert not save.is_enabled() and cancel.is_enabled()
            field = modal.descendants(class_name='TEdit')[0]
            field.set_edit_text('Changed terminal'); assert save.is_enabled()
            field.set_edit_text('Terminal salvo QA'); assert not save.is_enabled()
            shot(modal, 'terminal-clean-dark')
            click(modal, 'Cancelar')
            results.append('terminal modal detects changes and restores clean state; clean Cancel closes')
            print(json.dumps(results), flush=True)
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
