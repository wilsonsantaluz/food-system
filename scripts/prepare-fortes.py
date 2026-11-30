"""Obtém o Fortes Report CE no commit fixado em dependencies/fortesreport.lock.json (Fase 8).

Baixa o zip do commit pelo codeload do GitHub, confere o SHA-256 e extrai só a pasta Source em
build/deps/fortesreport-ce (não versionado). O Desktop compila as units diretamente (sem pacote
instalado na IDE); o DANFE NFC-e padrão do ACBr (Fortes) usa o RLReport. Idempotente.
"""
import hashlib
import io
import json
import os
import pathlib
import shutil
import urllib.request
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
LOCK = json.loads((ROOT / "dependencies" / "fortesreport.lock.json").read_text(encoding="utf-8"))
TARGET = ROOT / "build" / "deps" / "fortesreport-ce"
STAMP = TARGET / ".commit"


def main():
    if STAMP.exists() and STAMP.read_text(encoding="ascii").strip() == LOCK["commit"]:
        print("Fortes Report CE %s já preparado em %s." % (LOCK["commit"][:7], TARGET))
        return
    url = "https://codeload.github.com/fortesinformatica/fortesreport-ce/zip/" + LOCK["commit"]
    data = urllib.request.urlopen(url, timeout=120).read()
    digest = hashlib.sha256(data).hexdigest()
    if digest != LOCK["archive_sha256"]:
        raise SystemExit("Fortes Report CE baixado difere do lock (%s)." % digest)
    if TARGET.exists():
        shutil.rmtree(TARGET)
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        for name in archive.namelist():
            parts = name.split("/", 1)
            if len(parts) < 2 or not (parts[1].startswith("Source/") or parts[1] == "LICENSE"):
                continue
            target = TARGET / parts[1]
            if name.endswith("/"):
                target.mkdir(parents=True, exist_ok=True)
                continue
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(archive.read(name))
    output = pathlib.Path(os.environ.get("RHEMALICE_FOOD_BUILD_DIR") or ROOT / "build" / "delphi")
    output.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(TARGET / "LICENSE", output / "FortesReport-LICENSE.txt")
    STAMP.write_text(LOCK["commit"], encoding="ascii")
    print("Fortes Report CE %s pronto em %s." % (LOCK["commit"][:7], TARGET))


if __name__ == "__main__":
    main()
