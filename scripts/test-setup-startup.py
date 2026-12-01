"""Open the real Setup GUI without installing; reject startup dialogs and capture the window.

Run elevated with: python scripts/test-setup-startup.py <exe> <local-release-folder> <screenshot.png>
Used against builds with embedded Glow and without optional styles.
"""
import ctypes
from ctypes import wintypes as W
from pathlib import Path
import subprocess
import sys
import time

ui = ctypes.WinDLL('user32', use_last_error=True)
ui.SetProcessDPIAware()
callback = ctypes.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)
ui.GetWindowThreadProcessId.argtypes = [W.HWND, ctypes.POINTER(W.DWORD)]
ui.GetClassNameW.argtypes = [W.HWND, W.LPWSTR, ctypes.c_int]
ui.GetWindowTextW.argtypes = [W.HWND, W.LPWSTR, ctypes.c_int]
ui.IsWindowVisible.argtypes = [W.HWND]
ui.EnumWindows.argtypes = [callback, W.LPARAM]
ui.EnumChildWindows.argtypes = [W.HWND, callback, W.LPARAM]
ui.PostMessageW.argtypes = [W.HWND, W.UINT, W.WPARAM, W.LPARAM]
ui.GetWindowRect.argtypes = [W.HWND, ctypes.POINTER(W.RECT)]
ui.SetWindowPos.argtypes = [W.HWND, W.HWND, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int, W.UINT]


def windows(pid):
    found = []
    @callback
    def visit(hwnd, _):
        owner = W.DWORD()
        ui.GetWindowThreadProcessId(hwnd, ctypes.byref(owner))
        if owner.value == pid and ui.IsWindowVisible(hwnd):
            title, name = ctypes.create_unicode_buffer(1024), ctypes.create_unicode_buffer(256)
            ui.GetWindowTextW(hwnd, title, len(title))
            ui.GetClassNameW(hwnd, name, len(name))
            found.append((hwnd, name.value, title.value))
        return True
    ui.EnumWindows(visit, 0)
    return found


def main(exe, source, screenshot):
    process = subprocess.Popen([str(Path(exe).resolve()), '--source', str(Path(source).resolve())])
    seen = []
    try:
        for _ in range(100):
            assert process.poll() is None, 'Setup exited before showing its main form'
            seen = windows(process.pid)
            dialogs = [entry for entry in seen if entry[1] != 'TSetupForm' and entry[2].lower() in ('error', 'erro')]
            assert not dialogs, f'Unexpected startup dialog: {dialogs}'
            main_form = next((entry for entry in seen if entry[1] == 'TSetupForm'), None)
            if main_form:
                time.sleep(3)
                assert not any(entry[2].lower() in ('error', 'erro') for entry in windows(process.pid))
                main_form = next(entry for entry in windows(process.pid) if entry[1] == 'TSetupForm')
                ui.SetWindowPos(main_form[0], W.HWND(-1), 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0040)
                rect = W.RECT()
                assert ui.GetWindowRect(main_form[0], ctypes.byref(rect))
                target = str(Path(screenshot).resolve()).replace("'", "''")
                capture = ("$ErrorActionPreference='Stop'; "
                    "Add-Type -TypeDefinition 'using System.Runtime.InteropServices; public class CaptureDpi { [DllImport(\"user32.dll\")] public static extern bool SetProcessDPIAware(); }'; "
                    "[CaptureDpi]::SetProcessDPIAware() | Out-Null; Add-Type -AssemblyName System.Drawing; "
                    f"$b=New-Object Drawing.Bitmap({rect.right-rect.left},{rect.bottom-rect.top}); "
                    "$g=[Drawing.Graphics]::FromImage($b); "
                    f"$g.CopyFromScreen({rect.left},{rect.top},0,0,$b.Size); "
                    f"$b.Save('{target}',[Drawing.Imaging.ImageFormat]::Png); $g.Dispose(); $b.Dispose()")
                subprocess.run(['powershell.exe', '-NoProfile', '-Command', capture], check=True, timeout=20)
                print(f'{exe}: main form visible, no startup error; screenshot {screenshot}', flush=True)
                return
            time.sleep(0.1)
        raise RuntimeError(f'Setup main form did not appear: {seen}')
    finally:
        for hwnd, _, _ in windows(process.pid):
            ui.PostMessageW(hwnd, 0x0010, 0, 0)  # WM_CLOSE
        try:
            process.wait(timeout=15)
        except subprocess.TimeoutExpired:
            process.terminate()
            process.wait(timeout=10)


if __name__ == '__main__':
    main(*sys.argv[1:])
