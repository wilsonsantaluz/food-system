"""Canal de suporte do RhemAlice-Food: recebe chamados com anexos e mostra a tratativa.

Somente biblioteca padrão. A instalação do cliente se identifica pelo cabeçalho
X-Install-Key (segredo aleatório gerado nela) e só enxerga os próprios chamados.
A área /admin (login e cookie de sessão) é a única que lê tudo.
"""

import base64
import binascii
import hashlib
import hmac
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

import pages
from pages import STATUSES

MAX_BODY = 20 * 1024 * 1024
MAX_FILES = 8
MAX_TEXT = 8000
POSTS_PER_HOUR = 30
COOKIE = "support_session"
SESSION_SECONDS = 12 * 3600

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
    def __init__(self, limit=POSTS_PER_HOUR):
        self.hits, self.lock, self.limit = {}, threading.Lock(), limit

    def check(self, key):
        with self.lock:
            limit = time.time() - 3600
            recent = [t for t in self.hits.get(key, []) if t > limit]
            if len(recent) >= self.limit:
                raise Fail(429, "Muitos envios. Tente novamente mais tarde.")
            self.hits[key] = recent + [time.time()]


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

    def page(self, content, status=200):
        self.send(status, content.encode(), "text/html; charset=utf-8",
                  [("Content-Security-Policy", "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; "
                    "frame-ancestors 'none'; base-uri 'none'")])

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

    def sign(self, value):
        return hmac.new(self.server.password.encode(), value.encode(), "sha256").hexdigest()

    def session(self):
        """Cookie "<validade>.<assinatura>"; trocar a senha encerra todas as sessões."""
        for part in self.headers.get("Cookie", "").split(";"):
            name, _, value = part.strip().partition("=")
            expires, _, signature = value.partition(".")
            if (name == COOKIE and re.fullmatch(r"\d{1,12}", expires) and int(expires) > time.time()
                    and hmac.compare_digest(signature.encode(), self.sign("session" + expires).encode())):
                return value
        return None

    def csrf(self):
        return self.sign("csrf" + (self.session() or ""))

    def cookie(self, value, age):
        secure = "; Secure" if self.server.public_url.startswith("https:") else ""
        # Lax: o link do aviso no Telegram precisa chegar já autenticado.
        return ("Set-Cookie", f"{COOKIE}={value}; Path={self.server.base_path}/admin; Max-Age={age}; "
                f"HttpOnly; SameSite=Lax{secure}")

    def redirect(self, path, headers=()):
        self.send(303, b"", "text/plain", [("Location", self.server.base_path + path), *headers])

    def form(self):
        return dict(urllib.parse.parse_qsl(self.body().decode("utf-8", "replace")))

    def check_csrf(self, form):
        if not hmac.compare_digest(form.get("csrf", "").encode(), self.csrf().encode()):
            raise Fail(403, "Formulário expirado.")

    def login(self):
        form = self.form()
        target = form.get("next", "")
        if not re.fullmatch(r"/admin(/t/\d{1,12})?", target):
            target = "/admin"
        user_ok = hmac.compare_digest(form.get("user", "").strip().lower().encode(), b"admin")
        password_ok = hmac.compare_digest(form.get("password", "").encode(), self.server.password.encode())
        if not (user_ok and password_ok):
            self.server.failures.check(self.client_key())
            # Atraso contra tentativa em série de senha.
            time.sleep(1)
            self.page(pages.login(self.server.base_path, target, "Usuário ou senha incorretos."), 401)
            return
        expires = str(int(time.time()) + SESSION_SECONDS)
        self.redirect(target, [self.cookie(f"{expires}.{self.sign('session' + expires)}", SESSION_SECONDS)])

    def do_GET(self):
        self.route("GET")

    def do_POST(self):
        self.route("POST")

    def route(self, method):
        try:
            path = urllib.parse.urlsplit(self.path).path
            if path.startswith("/admin"):
                self.admin_route(method, path)
            elif path.startswith("/agent/"):
                self.agent_route(method, path)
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

    def agent_route(self, method, path):
        """Canal do agente de suporte: token próprio (SUPPORT_AGENT_TOKEN), sem a senha do admin."""
        expected = self.server.agent_token
        given = self.headers.get("Authorization", "").removeprefix("Bearer ").strip()
        if not expected or not hmac.compare_digest(given.encode(), expected.encode()):
            self.server.failures.check(self.client_key())
            raise Fail(401, "Não autorizado.")
        store = self.server.store
        if method == "GET" and path == "/agent/tickets":
            self.json(200, {"tickets": store.tickets()})
        elif method == "GET" and (match := re.fullmatch(r"/agent/f/(\d{1,12})", path)):
            row = store.attachment(int(match[1]))
            if row is None:
                raise Fail(404, "Anexo não encontrado.")
            self.send(200, (store.files / match[1]).read_bytes(), "application/octet-stream",
                      [("X-File-Name", urllib.parse.quote(row["name"]))])
        elif method == "POST" and (match := re.fullmatch(r"/agent/tickets/(\d{1,12})", path)):
            data = self.json_body()
            status = data.get("status")
            if status is not None and status not in STATUSES:
                raise Fail(400, "Status inválido.")
            store.reply(int(match[1]), text(data, "body", MAX_TEXT), "Suporte", True, status=status)
            self.json(200, {"id": int(match[1])})
        else:
            raise Fail(404, "Não encontrado.")

    def admin_route(self, method, path):
        store, base = self.server.store, self.server.base_path
        if path == "/admin/login" and method == "POST":
            self.login()
        elif not self.session():
            if method != "GET":
                raise Fail(401, "Sessão expirada. Entre novamente.")
            self.page(pages.login(base, path), 401)
        elif path == "/admin/logout" and method == "POST":
            self.check_csrf(self.form())
            self.redirect("/admin", [self.cookie("", 0)])
        elif method == "GET" and path.rstrip("/") == "/admin":
            self.page(pages.ticket_list(base, self.csrf(), store.tickets()))
        elif match := re.fullmatch(r"/admin/t/(\d{1,12})", path):
            ticket = int(match[1])
            if method == "POST":
                form = self.form()
                self.check_csrf(form)
                status = form.get("status") if form.get("status") in STATUSES else None
                store.reply(ticket, form.get("body", "").strip()[:MAX_TEXT], "Suporte", True, status=status)
                self.redirect(f"/admin/t/{ticket}")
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
        found = [t for t in self.server.store.tickets() if t["id"] == ticket]
        if not found:
            raise Fail(404, "Chamado não encontrado.")
        self.page(pages.ticket(self.server.base_path, self.csrf(), found[0]))


def make_server(address, data_dir, password, public_url="", agent_token=""):
    if len(password) < 12:
        raise SystemExit("SUPPORT_ADMIN_PASSWORD precisa de pelo menos 12 caracteres.")
    server = ThreadingHTTPServer(address, Handler)
    server.store = Store(data_dir)
    server.limiter = Limiter()
    server.failures = Limiter(20)
    server.password = password
    server.agent_token = agent_token if len(agent_token) >= 32 else ""
    server.public_url = public_url.rstrip("/")
    server.base_path = urllib.parse.urlsplit(server.public_url).path
    return server


if __name__ == "__main__":
    make_server((os.environ.get("SUPPORT_BIND", "0.0.0.0"), int(os.environ.get("PORT", "9096"))),
                os.environ.get("SUPPORT_DATA", "/data"),
                os.environ.get("SUPPORT_ADMIN_PASSWORD", ""),
                os.environ.get("SUPPORT_PUBLIC_URL", ""),
                os.environ.get("SUPPORT_AGENT_TOKEN", "")).serve_forever()
