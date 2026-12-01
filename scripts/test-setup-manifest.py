"""Validate the manifest actually linked into the EXE, rather than the source XML."""
import ctypes
from pathlib import Path
import sys
import xml.etree.ElementTree as ET


def validate(path):
    kernel = ctypes.WinDLL('kernel32', use_last_error=True)
    kernel.LoadLibraryExW.argtypes = [ctypes.c_wchar_p, ctypes.c_void_p, ctypes.c_uint]
    kernel.LoadLibraryExW.restype = ctypes.c_void_p
    kernel.FindResourceW.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p]
    kernel.FindResourceW.restype = ctypes.c_void_p
    kernel.LoadResource.argtypes = [ctypes.c_void_p, ctypes.c_void_p]
    kernel.LoadResource.restype = ctypes.c_void_p
    kernel.LockResource.argtypes = [ctypes.c_void_p]
    kernel.LockResource.restype = ctypes.c_void_p
    kernel.SizeofResource.argtypes = [ctypes.c_void_p, ctypes.c_void_p]
    kernel.SizeofResource.restype = ctypes.c_uint
    kernel.FreeLibrary.argtypes = [ctypes.c_void_p]
    module = kernel.LoadLibraryExW(str(Path(path).resolve()), None, 2)
    if not module:
        raise ctypes.WinError(ctypes.get_last_error())
    try:
        resource = kernel.FindResourceW(module, 1, 24)
        if not resource:
            raise RuntimeError('EXE sem manifesto de processo')
        data = ctypes.string_at(kernel.LockResource(kernel.LoadResource(module, resource)),
                                kernel.SizeofResource(module, resource))
        root = ET.fromstring(data)
        level = root.find('.//{urn:schemas-microsoft-com:asm.v3}requestedExecutionLevel')
        if level is None or level.get('level') != 'requireAdministrator' or level.get('uiAccess') != 'false':
            raise RuntimeError('EXE deve conter requestedExecutionLevel=requireAdministrator, uiAccess=false')
    finally:
        kernel.FreeLibrary(module)
    print(f'{path}: embedded manifest requireAdministrator OK')


if __name__ == '__main__':
    try:
        validate(sys.argv[1])
    except Exception as error:
        print(str(error), file=sys.stderr)
        sys.exit(1)
