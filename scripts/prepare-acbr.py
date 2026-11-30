"""Obtém o ACBr na revisão SVN fixada em dependencies/acbr.lock.json (ADR-0017).

O repositório oficial do ACBr é SVN (SourceForge). O SVN publica cada arquivo por HTTP GET e o
caminho especial `!svn/bc/<revisão>/` devolve exatamente o conteúdo daquela revisão, então não é
preciso instalar um cliente SVN. Só as pastas listadas no lock são baixadas para build/deps/acbr
(não versionado). O hash da árvore baixada é conferido com `tree_sha256` do lock; com
`--update-lock` o hash é gravado (somente ao mudar a revisão de propósito).
Idempotente: com a árvore já completa e conferida, não acessa a rede.
"""
import concurrent.futures
import hashlib
import json
import os
import re
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LOCK_PATH = ROOT / "dependencies" / "acbr.lock.json"
TARGET = ROOT / "build" / "deps" / "acbr"
STAMP = TARGET / ".acbr-revision"


def fetch(url, attempts=4):
    for attempt in range(attempts):
        try:
            with urllib.request.urlopen(url, timeout=60) as response:
                return response.read()
        except Exception:
            if attempt == attempts - 1:
                raise
            time.sleep(2 * (attempt + 1))


def listing(base, path):
    html = fetch(base + urllib.parse.quote(path)).decode("utf-8", "replace")
    names = re.findall(r'<li><a href="([^"]+)">', html)
    return [urllib.parse.unquote(n) for n in names if n != "../"]


def collect(base, spec, excluded):
    # "dir/" = recursivo; "dir/*" = só os arquivos do nível.
    recursive = not spec.endswith("*")
    start = spec.rstrip("*")
    files, pending = [], [start]
    while pending:
        folder = pending.pop()
        for name in listing(base, folder):
            if name.endswith("/"):
                if recursive:
                    pending.append(folder + name)
            elif os.path.splitext(name)[1].lower() not in excluded:
                files.append(folder + name)
    return files


def tree_hash(paths):
    digest = hashlib.sha256()
    for rel in sorted(paths):
        digest.update(rel.encode("utf-8") + b"\0")
        digest.update(hashlib.sha256((TARGET / rel).read_bytes()).digest())
    return digest.hexdigest()


def write_paths():
    # Caminhos de unit/include/recursos para o dcc32 (lidos por build-delphi.cmd), relativos a
    # src/delphi, onde o compilador é executado (linha de comando mais curta).
    base = ROOT / "src" / "delphi"
    folders = sorted({os.path.relpath(p.parent, base) for p in TARGET.rglob("*")
                      if p.suffix.lower() in (".pas", ".inc", ".res")})
    (TARGET / "paths.txt").write_text(";".join(folders), encoding="ascii")


def main():
    lock = json.loads(LOCK_PATH.read_text(encoding="utf-8"))
    update = "--update-lock" in sys.argv
    base = lock["source"].replace("/trunk2", "/!svn/bc/%d/trunk2/" % lock["revision"])
    stamp = "%d %s" % (lock["revision"], lock["tree_sha256"])
    if not update and STAMP.exists() and STAMP.read_text(encoding="utf-8") == stamp and lock["tree_sha256"]:
        write_paths()
        print("ACBr r%d já preparado em %s." % (lock["revision"], TARGET))
        return
    excluded = set(lock["exclude_extensions"])
    files = []
    for spec in lock["paths"]:
        files += collect(base, spec, excluded)
    files = sorted(set(files))

    def download(rel):
        target = TARGET / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(fetch(base + urllib.parse.quote(rel)))

    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
        list(pool.map(download, files))
    actual = tree_hash(files)
    if update:
        lock["tree_sha256"] = actual
        LOCK_PATH.write_text(json.dumps(lock, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    elif actual != lock["tree_sha256"]:
        raise SystemExit("ACBr baixado difere do lock (hash %s). Apague build/deps/acbr e tente de novo." % actual)
    STAMP.write_text("%d %s" % (lock["revision"], actual), encoding="utf-8")
    write_paths()
    print("ACBr r%d: %d arquivos em %s." % (lock["revision"], len(files), TARGET))


if __name__ == "__main__":
    main()
