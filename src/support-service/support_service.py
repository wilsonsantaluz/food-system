"""Canal de suporte do RhemAlice-Food: recebe chamados com anexos e mostra a tratativa.

Somente biblioteca padrão. A instalação do cliente se identifica pelo cabeçalho
X-Install-Key (segredo aleatório gerado nela) e só enxerga os próprios chamados.
A página /admin usa Basic Auth e é a única que lê tudo.
"""

import base64
import binascii
import hashlib
import hmac
import html
import json
import os
import re
import sqlite3
import threading
import time
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

MAX_BODY = 20 * 1024 * 1024
MAX_FILES = 8
MAX_TEXT = 8000
POSTS_PER_HOUR = 30
STATUSES = {"open": "Aberto", "in_progress": "Em análise", "resolved": "Resolvido"}

SCHEMA = """
CREATE TABLE IF NOT EXISTS ticket(
  id INTEGER PRIMARY KEY AUTOINCREMENT, install TEXT NOT NULL, created TEXT NOT NULL,
  updated TEXT NOT NULL, status TEXT NOT NULL, establishment TEXT, version TEXT,
  author TEXT, contact TEXT, title TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS message(
  id INTEGER PRIMARY KEY AUTOINCREMENT, ticket INTEGER NOT NULL, created TEXT NOT NULL,
  from_support INTEGER NOT NULL, author TEXT, body TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS attachment(
  id INTEGER PRIMARY KEY AUTOINCREMENT, ticket INTEGER NOT NULL, name TEXT NOT NULL,
  size INTEGER NOT NULL);
"""


class Fail(Exception):
    def __init__(self, status, message):
        super().__init__(message)
        self.status = status


def now():
    return time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())


def text(data, key, limit=200, required=False):
    value = data.get(key) or ""
    if not isinstance(value, str):
        raise Fail(400, f"Campo inválido: {key}")
    value = value.strip()
    if required and not value:
        raise Fail(400, f"Campo obrigatório: {key}")
    return value[:limit]


def safe_name(name):
    name = re.sub(r"[^\w.\- ]", "_", Path(str(name).replace("\\", "/")).name).strip(". ")
    return name[-100:] or "anexo"


class Store:
    def __init__(self, directory):
        self.files = Path(directory) / "files"
        self.files.mkdir(parents=True, exist_ok=True)
        self.path = Path(directory) / "support.db"
        self.lock = threading.Lock()
        with self.lock:
            db = self.connect()
            db.executescript(SCHEMA)
            db.close()

    def connect(self):
        db = sqlite3.connect(self.path)
        db.row_factory = sqlite3.Row
        return db

    def run(self, work):
        with self.lock:
            db = self.connect()
            try:
                with db:
                    return work(db)
            finally:
                db.close()

    def create(self, install, data):
        title = text(data, "title", 120, required=True)
        description = text(data, "description", MAX_TEXT, required=True)
        files = data.get("attachments") or []
        if not isinstance(files, list) or len(files) > MAX_FILES:
            raise Fail(400, f"Envie no máximo {MAX_FILES} anexos.")
        decoded = []
        for item in files:
            try:
                content = base64.b64decode(item["content"], validate=True)
                decoded.append((safe_name(item["name"]), content))
            except (KeyError, TypeError, binascii.Error):
                raise Fail(400, "Anexo inválido.")
        author = text(data, "author")

        def work(db):
            stamp = now()
            ticket = db.execute(
                "INSERT INTO ticket(install,created,updated,status,establishment,version,author,contact,title)"
                " VALUES(?,?,?,'open',?,?,?,?,?)",
                (install, stamp, stamp, text(data, "establishment"), text(data, "version", 40),
                 author, text(data, "contact"), title)).lastrowid
            db.execute("INSERT INTO message(ticket,created,from_support,author,body) VALUES(?,?,0,?,?)",
                       (ticket, stamp, author, description))
            for name, content in decoded:
                key = db.execute("INSERT INTO attachment(ticket,name,size) VALUES(?,?,?)",
                                 (ticket, name, len(content))).lastrowid
                (self.files / str(key)).write_bytes(content)
            return ticket

        return self.run(work)

    def tickets(self, install=None):
        """install=None é a visão do suporte (todos os chamados)."""

        def work(db):
            where, args = ("WHERE install=?", (install,)) if install else ("", ())
            result = []
            for row in db.execute(f"SELECT * FROM ticket {where} ORDER BY updated DESC, id DESC LIMIT 200", args):
                item = dict(row)
                del item["install"]
                item["messages"] = [dict(m) for m in db.execute(
                    "SELECT created,from_support,author,body FROM message WHERE ticket=? ORDER BY id", (row["id"],))]
                item["attachments"] = [dict(a) for a in db.execute(
                    "SELECT id,name,size FROM attachment WHERE ticket=? ORDER BY id", (row["id"],))]
                result.append(item)
            return result

        return self.run(work)

    def reply(self, ticket, body, author, from_support, install=None, status=None):
        def work(db):
            row = db.execute("SELECT install,status,title FROM ticket WHERE id=?", (ticket,)).fetchone()
            if row is None or (install and row["install"] != install):
                raise Fail(404, "Chamado não encontrado.")
            stamp = now()
            if body:
                db.execute("INSERT INTO message(ticket,created,from_support,author,body) VALUES(?,?,?,?,?)",
                           (ticket, stamp, int(from_support), author, body))
            # Resposta do cliente reabre um chamado resolvido.
            new_status = status or ("open" if not from_support and row["status"] == "resolved" else row["status"])
            db.execute("UPDATE ticket SET status=?, updated=? WHERE id=?", (new_status, stamp, ticket))
            return row["title"]

        return self.run(work)

    def attachment(self, key):
        return self.run(lambda db: db.execute("SELECT name FROM attachment WHERE id=?", (key,)).fetchone())


def telegram(message):
    token, chat = os.environ.get("TELEGRAM_TOKEN"), os.environ.get("TELEGRAM_CHAT_ID")
    if not token or not chat:
        return

    def send():
        try:
            data = urllib.parse.urlencode({"chat_id": chat, "text": message}).encode()
            urllib.request.urlopen(f"https://api.telegram.org/bot{token}/sendMessage", data, timeout=10).close()
        except Exception as error:  # o chamado já está gravado; o aviso é acessório
            # A mensagem do erro pode conter a URL com o token: registra só o tipo.
            print("telegram falhou:", type(error).__name__, flush=True)

    threading.Thread(target=send, daemon=True).start()


class Limiter:
    def __init__(self):
        self.hits, self.lock = {}, threading.Lock()

    def check(self, key):
        with self.lock:
            limit = time.time() - 3600
            recent = [t for t in self.hits.get(key, []) if t > limit]
            if len(recent) >= POSTS_PER_HOUR:
                raise Fail(429, "Muitos envios. Tente novamente mais tarde.")
            self.hits[key] = recent + [time.time()]


PAGE = """<!doctype html><html lang="pt-br"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>Suporte</title><style>
body{{font:15px system-ui;max-width:860px;margin:24px auto;padding:0 16px;background:#f5f6f3;color:#222}}
.card{{background:#fff;border:1px solid #ddd;border-radius:10px;padding:14px;margin:10px 0}}
.support{{border-left:4px solid #5d7f64}}pre{{white-space:pre-wrap;font:inherit;margin:6px 0}}
small{{color:#666}}textarea{{width:100%;box-sizing:border-box}}</style>{body}</html>"""


def esc(value):
    return html.escape(str(value or ""))


class Handler(BaseHTTPRequestHandler):
    timeout = 60

    def send(self, status, content, kind="application/json; charset=utf-8", headers=()):
        self.send_response(status)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(content)))
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Cache-Control", "no-store")
        for name, value in headers:
            self.send_header(name, value)
        self.end_headers()
        self.wfile.write(content)

    def json(self, status, value):
        self.send(status, json.dumps(value, ensure_ascii=False).encode())

    def page(self, body):
        self.send(200, PAGE.format(body=body).encode(), "text/html; charset=utf-8")

    def body(self):
        try:
            length = int(self.headers.get("Content-Length", ""))
        except ValueError:
            raise Fail(411, "Content-Length obrigatório.")
        if not 0 <= length <= MAX_BODY:
            raise Fail(413, "Anexos grandes demais (máximo de 14 MB somados).")
        return self.rfile.read(length)

    def json_body(self):
        try:
            value = json.loads(self.body())
        except ValueError:
            raise Fail(400, "JSON inválido.")
        if not isinstance(value, dict):
            raise Fail(400, "JSON inválido.")
        return value

    def install(self):
        key = self.headers.get("X-Install-Key", "")
        if not re.fullmatch(r"[A-Za-z0-9\-]{32,80}", key):
            raise Fail(401, "Instalação não identificada.")
        return hashlib.sha256(key.encode()).hexdigest()

    def admin(self):
        password = self.server.password
        expected = "Basic " + base64.b64encode(f"admin:{password}".encode()).decode()
        if not hmac.compare_digest(self.headers.get("Authorization", "").encode(), expected.encode()):
            # Atraso contra tentativa em série de senha.
            time.sleep(1)
            self.send(401, b"", "text/plain", [("WWW-Authenticate", 'Basic realm="Suporte"')])
            return False
        return True

    def csrf(self):
        return hmac.new(self.server.password.encode(), b"csrf", "sha256").hexdigest()

    def do_GET(self):
        self.route("GET")

    def do_POST(self):
        self.route("POST")

    def route(self, method):
        try:
            path = urllib.parse.urlsplit(self.path).path
            if path.startswith("/admin"):
                if self.admin():
                    self.admin_route(method, path)
            elif path == "/health" and method == "GET":
                self.json(200, {"status": "ok"})
            elif path == "/tickets" and method == "GET":
                self.json(200, {"tickets": self.server.store.tickets(self.install())})
            elif path == "/tickets" and method == "POST":
                self.create_ticket()
            elif method == "POST" and (match := re.fullmatch(r"/tickets/(\d{1,12})/messages", path)):
                self.client_reply(int(match[1]))
            else:
                raise Fail(404, "Não encontrado.")
        except Fail as error:
            self.close_connection = True
            self.json(error.status, {"error": str(error)})

    def client_key(self):
        # Atrás do Caddy o último valor é o endereço visto por ele.
        return self.headers.get("X-Forwarded-For", self.client_address[0]).split(",")[-1].strip()

    def create_ticket(self):
        install = self.install()
        self.server.limiter.check(self.client_key())
        data = self.json_body()
        ticket = self.server.store.create(install, data)
        telegram(f"Chamado #{ticket} - {text(data, 'establishment')}\n{text(data, 'title', 120)}\n"
                 f"Por: {text(data, 'author')} {text(data, 'contact')}\n{self.server.public_url}/admin/t/{ticket}")
        self.json(201, {"id": ticket})

    def client_reply(self, ticket):
        install = self.install()
        self.server.limiter.check(self.client_key())
        data = self.json_body()
        body = text(data, "body", MAX_TEXT, required=True)
        title = self.server.store.reply(ticket, body, text(data, "author"), False, install=install)
        telegram(f"Resposta no chamado #{ticket}: {title}\n{self.server.public_url}/admin/t/{ticket}")
        self.json(201, {"id": ticket})

    def admin_route(self, method, path):
        store, base = self.server.store, self.server.base_path
        if method == "GET" and path.rstrip("/") == "/admin":
            rows = "".join(
                f'<div class="card"><a href="{base}/admin/t/{t["id"]}">#{t["id"]} {esc(t["title"])}</a><br>'
                f'<small>{STATUSES[t["status"]]} · {esc(t["establishment"])} · {esc(t["version"])} · '
                f'{esc(t["updated"])}</small></div>' for t in store.tickets())
            self.page("<h1>Chamados</h1>" + (rows or "<p>Nenhum chamado.</p>"))
        elif match := re.fullmatch(r"/admin/t/(\d{1,12})", path):
            ticket = int(match[1])
            if method == "POST":
                form = dict(urllib.parse.parse_qsl(self.body().decode("utf-8", "replace")))
                if not hmac.compare_digest(form.get("csrf", "").encode(), self.csrf().encode()):
                    raise Fail(403, "Formulário expirado.")
                status = form.get("status") if form.get("status") in STATUSES else None
                store.reply(ticket, form.get("body", "").strip()[:MAX_TEXT], "Suporte", True, status=status)
                self.send(303, b"", "text/plain", [("Location", f"{base}/admin/t/{ticket}")])
            else:
                self.ticket_page(ticket)
        elif method == "GET" and (match := re.fullmatch(r"/admin/f/(\d{1,12})", path)):
            row = store.attachment(int(match[1]))
            if row is None:
                raise Fail(404, "Anexo não encontrado.")
            # Sempre download: anexo de cliente nunca é interpretado pelo navegador.
            self.send(200, (store.files / match[1]).read_bytes(), "application/octet-stream",
                      [("Content-Disposition", f"attachment; filename*=UTF-8''{urllib.parse.quote(row['name'])}")])
        else:
            raise Fail(404, "Não encontrado.")

    def ticket_page(self, ticket):
        base = self.server.base_path
        found = [t for t in self.server.store.tickets() if t["id"] == ticket]
        if not found:
            raise Fail(404, "Chamado não encontrado.")
        item = found[0]
        messages = "".join(
            f'<div class="card{" support" if m["from_support"] else ""}"><small>{esc(m["author"])} · '
            f'{esc(m["created"])}</small><pre>{esc(m["body"])}</pre></div>' for m in item["messages"])
        files = "".join(f'<li><a href="{base}/admin/f/{a["id"]}">{esc(a["name"])}</a> '
                        f'<small>{a["size"] // 1024} KB</small></li>' for a in item["attachments"])
        options = "".join(f'<option value="{key}"{" selected" if key == item["status"] else ""}>{label}</option>'
                          for key, label in STATUSES.items())
        self.page(
            f'<p><a href="{base}/admin">&larr; Chamados</a></p><h1>#{ticket} {esc(item["title"])}</h1>'
            f'<p><small>{esc(item["establishment"])} · versão {esc(item["version"])} · {esc(item["author"])} · '
            f'{esc(item["contact"])}</small></p><ul>{files}</ul>{messages}'
            f'<form method="post" class="card"><input type="hidden" name="csrf" value="{self.csrf()}">'
            f'<textarea name="body" rows="5" placeholder="Resposta que o cliente verá no sistema"></textarea>'
            f'<p><select name="status">{options}</select> <button>Salvar</button></p></form>')


def make_server(address, data_dir, password, public_url=""):
    if len(password) < 12:
        raise SystemExit("SUPPORT_ADMIN_PASSWORD precisa de pelo menos 12 caracteres.")
    server = ThreadingHTTPServer(address, Handler)
    server.store = Store(data_dir)
    server.limiter = Limiter()
    server.password = password
    server.public_url = public_url.rstrip("/")
    server.base_path = urllib.parse.urlsplit(server.public_url).path
    return server


if __name__ == "__main__":
    make_server((os.environ.get("SUPPORT_BIND", "0.0.0.0"), int(os.environ.get("PORT", "9096"))),
                os.environ.get("SUPPORT_DATA", "/data"),
                os.environ.get("SUPPORT_ADMIN_PASSWORD", ""),
                os.environ.get("SUPPORT_PUBLIC_URL", "")).serve_forever()
