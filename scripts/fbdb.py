"""Acesso de TESTE ao banco Firebird Embedded, com a interface mínima usada do sqlite3.

O Python dos testes é x64 e o Firebird Embedded do produto é Win32; cada instrução roda no
utilitário RhemAliceFood.DbProbe.exe (mesmo build), em autocommit. Marcadores: "?".
"""
import json
import os
from pathlib import Path
import subprocess
import time

ROOT = Path(__file__).resolve().parent.parent
BIN = Path(os.environ.get("RHEMALICE_FOOD_BUILD_DIR") or ROOT / "build/delphi")
DATABASE_FILE = "rhemalice-food.fdb"


class Cursor:
    def __init__(self, rows):
        self._rows = [tuple(row) for row in rows]

    def fetchone(self):
        return self._rows[0] if self._rows else None

    def fetchall(self):
        return list(self._rows)

    def __iter__(self):
        return iter(self._rows)


class Connection:
    def __init__(self, path):
        path = Path(path)
        self.path = path / DATABASE_FILE if path.is_dir() else path

    def execute(self, sql, params=()):
        # Sob carga (suítes em paralelo), o DbProbe ocasionalmente não lê o JSON de entrada
        # ("Value 'sql' not found") antes do processo encerrar; nada foi executado nesse caso,
        # então repetir o pedido é seguro. Erros de SQL não são repetidos.
        result = None
        for attempt in range(3):
            result = subprocess.run([str(BIN / "RhemAliceFood.DbProbe.exe"), str(self.path)],
                                    input=json.dumps({"sql": sql, "params": list(params)}),
                                    capture_output=True, text=True, encoding="utf-8", timeout=60)
            if not result.returncode:
                break
            transient = ("Value 'sql' not found" in result.stderr or
                         "EJSONException" in result.stderr)
            if not transient or attempt == 2:
                break
            time.sleep(0.2 * (attempt + 1))
        if result.returncode:
            raise RuntimeError("DbProbe: " + result.stderr.strip())
        return Cursor(json.loads(result.stdout)["rows"])

    def commit(self):
        pass

    def close(self):
        pass

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False


def connect(path):
    return Connection(path)
