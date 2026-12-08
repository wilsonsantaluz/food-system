"""HTML da central de suporte, na identidade Sage Hospitality (docs/standards/sage-hospitality.md).

Sem JavaScript, CDN ou imagem externa; o tema escuro segue o do aparelho.
"""

import html
import time

STATUSES = {"open": "Aberto", "in_progress": "Em análise", "resolved": "Resolvido"}

CSS = """
:root{--bg:#F6F2E9;--surface:#FFFDF7;--primary:#1E4A3B;--on-primary:#FFFDF7;--sage:#8FA68C;--champagne:#BFA26A;
--text:#20302A;--muted:#5A6A60;--border:#DED6C5;--danger:#B3413A;color-scheme:light dark}
@media(prefers-color-scheme:dark){:root{--bg:#101915;--surface:#17231D;--primary:#9DBFA6;--on-primary:#101915;
--sage:#7E9479;--champagne:#D6BC86;--text:#F2EFE7;--muted:#B9C4B8;--border:#2E4038;--danger:#F08A82}}
*{box-sizing:border-box}
body{margin:0;min-height:100vh;font:16px/1.5 system-ui,sans-serif;color:var(--text);
background:radial-gradient(60% 50% at 100% 0,#8FA68C2e,transparent),radial-gradient(50% 45% at 0 100%,#BFA26A26,transparent),var(--bg)}
h1,h2,.brand{font-family:Georgia,serif;font-weight:400;line-height:1.15}
a{color:var(--primary)}small,.muted{color:var(--muted)}
:focus-visible{outline:3px solid var(--champagne);outline-offset:2px}
.card{background:var(--surface);border:1px solid var(--border);border-radius:20px;padding:20px;box-shadow:0 10px 30px #1e4a3b14}
label{display:block;font-size:14px;font-weight:600;margin:16px 0 6px}
input,select,textarea{width:100%;font:inherit;color:var(--text);background:var(--surface);border:1px solid var(--border);
border-radius:12px;padding:12px 14px;min-height:48px}
button{font:inherit;font-weight:600;min-height:48px;padding:0 24px;border:0;border-radius:12px;cursor:pointer;
background:var(--primary);color:var(--on-primary)}
button:hover{filter:brightness(1.1)}
button.ghost{background:transparent;color:inherit;border:1px solid currentColor}

.login{display:grid;grid-template-columns:minmax(0,1.1fr) minmax(0,1fr);min-height:100vh}
.art{background:linear-gradient(155deg,#24493a,#0f251c);color:#F2EFE7;padding:40px 48px;display:flex;
flex-direction:column;justify-content:space-between;gap:24px}
.art svg{width:min(100%,440px);height:auto;max-height:46vh;margin:0 auto}
.art h2{font-size:clamp(28px,3.4vw,46px);margin:0 0 12px}.art p{margin:0;color:#cbd6c9;max-width:44ch}
.brand{font-size:28px}.brand b{color:#D6BC86;font-weight:400}
.kicker{display:block;font:600 12px system-ui;letter-spacing:.18em;text-transform:uppercase;color:#D6BC86}
.form{display:grid;place-items:center;padding:32px 20px}
.form .card{width:min(100%,440px);padding:36px;border-top:3px solid var(--primary)}
.form h1{font-size:34px;margin:8px 0}.form .kicker{color:var(--muted)}.form button{width:100%;margin-top:24px}
.error{color:var(--danger);font-weight:600;margin:16px 0 0}
@media(max-width:800px){.login{grid-template-columns:1fr;grid-template-rows:auto 1fr}.art{padding:20px}
.art svg,.art .pitch{display:none}.form .card{padding:24px}}

.top{background:linear-gradient(100deg,#1E4A3B,#16352a);color:#F2EFE7;padding:14px 20px}
.top div{max-width:960px;margin:0 auto;display:flex;align-items:center;justify-content:space-between;gap:12px}
.top a{color:inherit;text-decoration:none}.top .kicker{font-size:11px}
main{max-width:960px;margin:0 auto;padding:24px 20px 48px}
main h1{font-size:32px;margin:8px 0 4px}
.stats{display:grid;grid-template-columns:repeat(3,1fr);gap:12px;margin:20px 0}
.stats .card{padding:14px 18px}.stats strong{display:block;font:32px Georgia,serif}
.ticket{display:flex;justify-content:space-between;align-items:center;gap:16px;margin:12px 0;color:inherit;
text-decoration:none;transition:transform .15s,border-color .15s}
.ticket:hover{transform:translateY(-2px);border-color:var(--primary)}
.ticket strong{display:block;overflow-wrap:anywhere}
.chip{flex:none;font-size:13px;font-weight:700;padding:4px 12px;border-radius:99px;border:1px solid currentColor}
.chip.open{color:var(--danger)}.chip.in_progress{color:var(--text)}.chip.resolved{color:var(--primary)}
.files{display:flex;flex-wrap:wrap;gap:10px;margin:16px 0}
.files a{padding:10px 16px;border:1px solid var(--border);border-radius:12px;background:var(--surface);
text-decoration:none;overflow-wrap:anywhere}
.message{margin:12px 0;margin-right:12%}.message.support{margin:12px 0 12px 12%;border-left:4px solid var(--primary)}
pre{white-space:pre-wrap;overflow-wrap:anywhere;font:inherit;margin:8px 0 0}
.actions{display:flex;flex-wrap:wrap;gap:12px;margin-top:12px}.actions select{width:auto;min-width:200px}
"""

# Arte própria do suporte: sineta de balcão, balões de conversa e ramos.
ART = """<svg viewBox="0 0 440 360" fill="none" stroke="#D6BC86" stroke-width="2.5" stroke-linecap="round"
stroke-linejoin="round" aria-hidden="true">
<ellipse cx="220" cy="318" rx="170" ry="16" fill="#00000030" stroke="none"/>
<path d="M92 270c0-72 57-128 128-128s128 56 128 128z" fill="#8FA68C40"/>
<path d="M126 244c8-38 36-66 74-74" stroke="#F2EFE7" stroke-opacity=".55"/>
<rect x="68" y="270" width="304" height="24" rx="12" fill="#BFA26A55"/>
<path d="M92 294l-8 20h272l-8-20"/>
<path d="M220 142v-18"/><circle cx="220" cy="112" r="13" fill="#BFA26A"/>
<path d="M178 96c-8-12-10-26-6-40M262 96c8-12 10-26 6-40M220 82V52" stroke-opacity=".7"/>
<g fill="#FFFDF7" stroke="none"><path d="M30 60h98a18 18 0 0118 18v40a18 18 0 01-18 18H78l-26 24v-24H30a18 18 0 01-18-18V78a18 18 0 0118-18z"/></g>
<g fill="#1E4A3B" stroke="none"><circle cx="52" cy="98" r="7"/><circle cx="79" cy="98" r="7"/><circle cx="106" cy="98" r="7"/></g>
<path d="M312 38h96a18 18 0 0118 18v40a18 18 0 01-18 18h-18v24l-28-24h-50a18 18 0 01-18-18V56a18 18 0 0118-18z" fill="#8FA68C" stroke="none"/>
<path d="M336 76l17 17 34-34" stroke="#10241b" stroke-width="7"/>
<g stroke="#8FA68C"><path d="M40 314c-4-44 8-80 34-104"/><path d="M45 268c-18-4-28-16-30-32 18 0 30 12 30 32zM53 240c2-20 14-32 32-34-2 20-14 32-32 34zM400 314c4-36-4-66-24-88"/><path d="M396 272c18-4 28-16 28-30-18 2-28 12-28 30z"/></g>
</svg>"""


def esc(value):
    return html.escape(str(value or ""))


def when(stamp):
    """Datas gravadas em UTC; exibidas no horário de Brasília."""
    import calendar
    try:
        seconds = calendar.timegm(time.strptime(stamp, "%Y-%m-%dT%H:%M:%SZ"))
    except ValueError:
        return esc(stamp)
    return time.strftime("%d/%m/%Y %H:%M", time.gmtime(seconds - 3 * 3600))


def document(title, body):
    return ('<!doctype html><html lang="pt-br"><meta charset="utf-8">'
            '<meta name="viewport" content="width=device-width,initial-scale=1">'
            f"<title>{esc(title)} - Suporte RhemAlice-Food</title><style>{CSS}</style><body>{body}</body></html>")


def login(base, target, error=""):
    alert = f'<p class="error" role="alert">{esc(error)}</p>' if error else ""
    return document("Entrar", f"""<div class="login">
<section class="art"><div class="brand">RhemAlice<b>·</b>Food<span class="kicker">Central de suporte</span></div>
{ART}
<div class="pitch"><h2>Cada chamado,<br>bem atendido.</h2>
<p>Chamados dos restaurantes, anexos, diagnóstico e respostas em um só lugar.</p></div></section>
<section class="form"><form class="card" method="post" action="{base}/admin/login">
<span class="kicker">Equipe de suporte</span><h1>Bem-vindo de volta</h1>
<span class="muted">Entre para atender os chamados.</span>
<input type="hidden" name="next" value="{esc(target)}">
<label for="user">Usuário</label><input id="user" name="user" autocomplete="username" required autofocus>
<label for="password">Senha</label>
<input id="password" name="password" type="password" autocomplete="current-password" required>
{alert}<button>Entrar &rarr;</button></form></section></div>""")


def layout(base, csrf, title, body):
    return document(title, f"""<header class="top"><div>
<a href="{base}/admin" class="brand">RhemAlice<b>·</b>Food<span class="kicker">Central de suporte</span></a>
<form method="post" action="{base}/admin/logout"><input type="hidden" name="csrf" value="{csrf}">
<button class="ghost">Sair</button></form></div></header><main>{body}</main>""")


def chip(status):
    return f'<span class="chip {esc(status)}">{STATUSES.get(status, esc(status))}</span>'


def ticket_list(base, csrf, tickets):
    counts = "".join(f'<div class="card"><strong>{sum(t["status"] == key for t in tickets)}</strong>'
                     f'<small>{label}</small></div>' for key, label in STATUSES.items())
    # Resolvidos vão para o fim; dentro de cada grupo, o mais recente primeiro.
    ordered = sorted(tickets, key=lambda t: t["status"] == "resolved")
    rows = "".join(
        f'<a class="card ticket" href="{base}/admin/t/{t["id"]}"><span><strong>#{t["id"]} {esc(t["title"])}</strong>'
        f'<small>{esc(t["establishment"])} · {esc(t["author"])} · {when(t["updated"])}</small></span>'
        f'{chip(t["status"])}</a>' for t in ordered)
    empty = '<div class="card muted">Nenhum chamado por enquanto.</div>'
    return layout(base, csrf, "Chamados", f'<h1>Chamados</h1><div class="stats">{counts}</div>{rows or empty}')


def ticket(base, csrf, item):
    messages = "".join(
        f'<article class="card message{" support" if m["from_support"] else ""}">'
        f'<small>{esc(m["author"])} · {when(m["created"])}</small><pre>{esc(m["body"])}</pre></article>'
        for m in item["messages"])
    files = "".join(f'<a href="{base}/admin/f/{a["id"]}">&#8595; {esc(a["name"])} '
                    f'<small>{max(1, a["size"] // 1024)} KB</small></a>' for a in item["attachments"])
    options = "".join(f'<option value="{key}"{" selected" if key == item["status"] else ""}>{label}</option>'
                      for key, label in STATUSES.items())
    details = " · ".join(esc(part) for part in (
        item["establishment"], item["author"], item["contact"],
        item["version"] and f'versão {item["version"]}') if part)
    return layout(base, csrf, f'Chamado #{item["id"]}', f"""<a href="{base}/admin">&larr; Todos os chamados</a>
<h1>#{item["id"]} {esc(item["title"])}</h1>{chip(item["status"])} <small>{details}</small>
<div class="files">{files}</div>{messages}
<form method="post" class="card"><input type="hidden" name="csrf" value="{csrf}">
<label for="body">Resposta que o cliente verá no sistema</label><textarea id="body" name="body" rows="5"></textarea>
<div class="actions"><select name="status" aria-label="Situação">{options}</select><button>Salvar</button></div></form>""")
