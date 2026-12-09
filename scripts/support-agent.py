"""Cliente do canal do agente de suporte (docs/support-desk.md). Só biblioteca padrão.

  python scripts/support-agent.py list [--all]          chamados (padrão: não resolvidos), JSON
  python scripts/support-agent.py get <id> <dir>        baixa os anexos do chamado para <dir> (nova e vazia)
  python scripts/support-agent.py reply <id> "<texto>" [--status open|in_progress|resolved]
  python scripts/support-agent.py status <id> <status>

Token: %APPDATA%\\RhemAliceFood\\support-agent.key ou SUPPORT_AGENT_TOKEN. Nunca imprimir o token.
"""

import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

BASE = os.environ.get("RHEMALICE_FOOD_SUPPORT_URL", "https://santaluz.ddns.net/rhemalice-food/suporte")


def token():
    value = os.environ.get("SUPPORT_AGENT_TOKEN", "")
    key = Path(os.environ.get("APPDATA", "")) / "RhemAliceFood" / "support-agent.key"
    if not value and key.is_file():
        value = key.read_text().strip()
    if not value:
        raise SystemExit("Token do agente ausente (support-agent.key).")
    return value


def call(path, data=None):
    request = urllib.request.Request(BASE + path, None if data is None else json.dumps(data).encode(),
                                     {"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            return response.read(), response.headers
    except urllib.error.HTTPError as error:
        raise SystemExit(f"HTTP {error.code}: {error.read().decode(errors='replace')[:200]}")


def main(argv):
    if not argv:
        raise SystemExit(__doc__)
    cmd, args = argv[0], argv[1:]
    if cmd == "list":
        tickets = json.loads(call("/agent/tickets")[0])["tickets"]
        if "--all" not in args:
            tickets = [t for t in tickets if t["status"] != "resolved"]
        print(json.dumps(tickets, ensure_ascii=False, indent=1))
    elif cmd == "get":
        folder = Path(args[1])
        if folder.exists() and any(folder.iterdir()):
            raise SystemExit("A pasta de destino precisa estar vazia.")
        folder.mkdir(parents=True, exist_ok=True)
        ticket = next((t for t in json.loads(call("/agent/tickets")[0])["tickets"] if t["id"] == int(args[0])), None)
        if ticket is None:
            raise SystemExit("Chamado não encontrado.")
        for item in ticket["attachments"]:
            name = Path(item["name"]).name or "anexo"
            (folder / f"{item['id']}-{name}").write_bytes(call(f"/agent/f/{item['id']}")[0])
            print(folder / f"{item['id']}-{name}")
    elif cmd in ("reply", "status"):
        body = args[1] if cmd == "reply" else ""
        status = args[args.index("--status") + 1] if "--status" in args else (args[1] if cmd == "status" else None)
        call(f"/agent/tickets/{int(args[0])}", {"body": body, **({"status": status} if status else {})})
        print("ok")
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
