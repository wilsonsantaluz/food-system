import { useCallback, useEffect, useId, useState } from "react";
import type { FormEvent, ReactNode } from "react";
import { ApiError, formatCents, groupByCategory, groupTablesByRoom } from "../../shared/api/client";
import type { Api, Channel, Contexts, DiningTable, MenuItem, Room } from "../../shared/api/client";
import { nextTheme, readTheme, saveTheme } from "../../shared/theme/preference";
import type { Theme } from "../../shared/theme/preference";

// Telas operacionais (tablet/celular): consulta do cardápio vigente e do mapa físico
// de mesas. Somente leitura; cadastros e gestão continuam no administrativo VCL.

type View = "menu" | "tables";
type Load<T> = { state: "idle" | "loading" } | { state: "error"; message: string } | { state: "ready"; data: T };

export function LoginForm({ busy, error, onSubmit }: {
  busy: boolean; error: string; onSubmit: (login: string, password: string) => void;
}) {
  const loginId = useId(); const passwordId = useId(); const errorId = useId();
  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const data = new FormData(event.currentTarget);
    const password = String(data.get("password") ?? "");
    event.currentTarget.reset(); // a senha não permanece no formulário
    onSubmit(String(data.get("login") ?? ""), password);
  }
  return <form className="card login" onSubmit={submit} aria-describedby={error ? errorId : undefined}>
    <h2>Entrar</h2>
    <p className="muted">Use o usuário criado no administrativo. A sessão fica somente nesta aba.</p>
    <label htmlFor={loginId}>Usuário</label>
    <input id={loginId} name="login" autoComplete="username" required minLength={3} maxLength={80} />
    <label htmlFor={passwordId}>Senha</label>
    <input id={passwordId} name="password" type="password" autoComplete="current-password" required maxLength={1024} />
    {error && <p id={errorId} role="alert" className="error">{error}</p>}
    <button type="submit" className="primary" disabled={busy}>{busy ? "Entrando..." : "Entrar"}</button>
  </form>;
}

export function MenuList({ items, imageFor }: { items: MenuItem[]; imageFor?: (item: MenuItem) => ReactNode }) {
  if (items.length === 0)
    return <div className="empty-state"><strong>Cardápio vazio</strong><p>Nenhum item disponível neste canal agora.</p></div>;
  return <div>{groupByCategory(items).map(group => <section key={group.category} aria-label={group.category}>
    <h3>{group.category}</h3>
    <ul className="menu-grid">{group.items.map(item => <li key={item.menu_id + item.product_id} className="tile menu-item">
      {imageFor?.(item)}
      <span className="menu-text"><strong>{item.description}</strong>
        <small>{item.code} · {item.unit}</small></span>
      <span className={item.amount_cents === null ? "price muted" : "price"}>{formatCents(item.amount_cents)}</span>
    </li>)}</ul></section>)}</div>;
}

export function FloorGrid({ rooms, tables }: { rooms: Room[]; tables: DiningTable[] }) {
  const groups = groupTablesByRoom(rooms, tables);
  if (groups.length === 0)
    return <div className="empty-state"><strong>Nenhum ambiente</strong><p>Cadastre ambientes e mesas no administrativo.</p></div>;
  return <div>{groups.map(group => <section key={group.room.id} aria-label={group.room.name}>
    <h3>{group.room.name}</h3>
    {group.tables.length === 0 ? <p className="muted">Nenhuma mesa ativa neste ambiente.</p> :
      <ul className="table-grid">{group.tables.map(table => <li key={table.id} className="tile table-tile">
        <strong>{table.identification}</strong>
        <small>{table.capacity === null ? "Lugares não informados" : `${table.capacity} lugares`}</small>
      </li>)}</ul>}
  </section>)}
  <p className="muted">Organização física cadastrada. A ocupação será exibida quando o atendimento existir.</p></div>;
}

function ProductImage({ api, token, companyId, imageId, label }: {
  api: Api; token: string; companyId: string; imageId: string; label: string;
}) {
  const [url, setUrl] = useState("");
  useEffect(() => {
    let created = ""; let alive = true;
    api.imageUrl(token, companyId, imageId)
      .then(value => { created = value; if (alive) setUrl(value); else URL.revokeObjectURL(value); })
      .catch(() => { /* sem imagem: o item continua visível */ });
    return () => { alive = false; if (created) URL.revokeObjectURL(created); };
  }, [api, token, companyId, imageId]);
  return url ? <img className="thumb" src={url} alt={label} /> : <span className="thumb" aria-hidden="true" />;
}

function useLoad<T>(loader: () => Promise<T>, key: string, onUnauthorized: () => void): [Load<T>, () => void] {
  const [result, setResult] = useState<Load<T>>({ state: "idle" });
  const [attempt, setAttempt] = useState(0);
  useEffect(() => {
    let alive = true;
    setResult({ state: "loading" });
    loader().then(data => { if (alive) setResult({ state: "ready", data }); })
      .catch((error: unknown) => {
        if (!alive) return;
        if (error instanceof ApiError && error.status === 401) onUnauthorized();
        setResult({ state: "error", message: error instanceof Error ? error.message : "Falha inesperada." });
      });
    return () => { alive = false; };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [key, attempt]);
  return [result, () => setAttempt(value => value + 1)];
}

function Status<T>({ load, children }: { load: Load<T>; children: (data: T) => ReactNode }) {
  if (load.state === "error") return <p role="alert" className="error">{load.message}</p>;
  if (load.state !== "ready") return <p aria-live="polite" className="muted">Carregando...</p>;
  return <>{children(load.data)}</>;
}

function MenuPanel({ api, token, companyId, establishmentId, onUnauthorized }: {
  api: Api; token: string; companyId: string; establishmentId: string; onUnauthorized: () => void;
}) {
  const [channel, setChannel] = useState<Channel>("salon");
  const [load, retry] = useLoad(() => api.menuView(token, establishmentId, channel),
    `${establishmentId}:${channel}`, onUnauthorized);
  return <section aria-labelledby="menu-title">
    <div className="toolbar"><h2 id="menu-title">Cardápio</h2>
      <div role="group" aria-label="Canal" className="segmented">
        {(["salon", "delivery"] as const).map(value => <button key={value} type="button"
          aria-pressed={channel === value} onClick={() => setChannel(value)}>
          {value === "salon" ? "Salão" : "Delivery"}</button>)}
      </div>
      <button type="button" onClick={retry}>Atualizar</button></div>
    <Status load={load}>{view => <MenuList items={view.items} imageFor={item => item.image_id
      ? <ProductImage api={api} token={token} companyId={companyId} imageId={item.image_id} label={item.description} />
      : <span className="thumb" aria-hidden="true" />} />}</Status>
  </section>;
}

function FloorPanel({ api, token, establishmentId, onUnauthorized }: {
  api: Api; token: string; establishmentId: string; onUnauthorized: () => void;
}) {
  const [load, retry] = useLoad(async () => {
    const [rooms, tables] = await Promise.all([api.rooms(token, establishmentId), api.tables(token, establishmentId)]);
    return { rooms: rooms.data, tables: tables.data };
  }, establishmentId, onUnauthorized);
  return <section aria-labelledby="floor-title">
    <div className="toolbar"><h2 id="floor-title">Mesas</h2><button type="button" onClick={retry}>Atualizar</button></div>
    <Status load={load}>{data => <FloorGrid rooms={data.rooms} tables={data.tables} />}</Status>
  </section>;
}

export function OperationalApp({ api }: { api: Api }) {
  const [theme, setTheme] = useState<Theme>("light");
  const [token, setToken] = useState<string | null>(null);
  const [contexts, setContexts] = useState<Contexts | null>(null);
  const [establishmentId, setEstablishmentId] = useState("");
  const [view, setView] = useState<View>("menu");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  useEffect(() => {
    try { setTheme(readTheme(window.localStorage)); } catch { /* preferência opcional */ }
  }, []);
  useEffect(() => {
    document.documentElement.dataset.theme = theme;
    try { saveTheme(window.localStorage, theme); } catch { /* preferência opcional */ }
  }, [theme]);

  const expire = useCallback(() => {
    setToken(null); setContexts(null); setEstablishmentId("");
    setError("Sessão expirada ou revogada. Entre novamente.");
  }, []);

  async function signIn(login: string, password: string) {
    setBusy(true); setError("");
    try {
      const session = await api.signIn(login, password);
      const loaded = await api.contexts(session.token);
      const first = loaded.companies.flatMap(company => company.establishments)[0];
      setToken(session.token); setContexts(loaded); setEstablishmentId(first?.id ?? "");
      if (!first) setError("Seu usuário não tem estabelecimento acessível.");
    } catch (failure) {
      setError(failure instanceof Error ? failure.message : "Falha inesperada.");
    } finally { setBusy(false); }
  }

  async function signOut() {
    if (token) { try { await api.signOut(token); } catch { /* o token local é descartado de qualquer forma */ } }
    setToken(null); setContexts(null); setEstablishmentId("");
  }

  const options = contexts?.companies.flatMap(company =>
    company.establishments.map(unit => ({ company, unit }))) ?? [];
  const selected = options.find(option => option.unit.id === establishmentId);

  return <div className="ops">
    <a className="skip-link" href="#ops-content">Ir ao conteúdo</a>
    <header className="topbar ops-top">
      <strong className="brand">RhemAlice-Food</strong>
      {contexts && <label className="inline">Estabelecimento
        <select value={establishmentId} onChange={event => setEstablishmentId(event.target.value)}>
          {options.map(option => <option key={option.unit.id} value={option.unit.id}>
            {option.company.name} · {option.unit.name}</option>)}
        </select></label>}
      <span className="spacer" />
      <button type="button" aria-pressed={theme === "dark"} onClick={() => setTheme(nextTheme(theme))}>
        Tema {theme === "light" ? "claro" : "escuro"}</button>
      {token && <button type="button" onClick={signOut}>Sair</button>}
    </header>
    <main id="ops-content">
      {!token || !contexts ? <LoginForm busy={busy} error={error} onSubmit={signIn} /> : <>
        <p className="muted">Olá, {contexts.display_name}. Consultas da API local em tempo real.</p>
        <nav className="tabs" aria-label="Telas operacionais">
          <button type="button" aria-pressed={view === "menu"} onClick={() => setView("menu")}>Cardápio</button>
          <button type="button" aria-pressed={view === "tables"} onClick={() => setView("tables")}>Mesas</button>
        </nav>
        {error && <p role="alert" className="error">{error}</p>}
        {!selected ? <p className="muted">Nenhum estabelecimento disponível.</p> : view === "menu"
          ? <MenuPanel api={api} token={token} companyId={selected.company.id} establishmentId={selected.unit.id} onUnauthorized={expire} />
          : <FloorPanel api={api} token={token} establishmentId={selected.unit.id} onUnauthorized={expire} />}
      </>}
    </main>
  </div>;
}
