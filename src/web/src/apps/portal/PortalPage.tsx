import { useState } from "react";
import { Navigate, useLocation } from "react-router-dom";
import { apiBaseUrl } from "../../shared/api/client";
import { palettes, radius, spacing, typography } from "../../shared/theme/tokens";
import { useThemePreference } from "../../shared/theme/useThemePreference";

type PortalModule = {
  path: string;
  title: string;
  description: string;
  badge: string;
  note?: string;
};

// Portal da raiz: não autentica nem guarda dados. Cada módulo mantém a própria sessão,
// permissões e pareamento; links relativos usam o mesmo servidor que entregou esta página.
const modules: readonly PortalModule[] = [
  { path: "/admin", badge: "RT", title: "Retaguarda",
    description: "Empresa, usuários e perfis, catálogo, cardápios, mesas, caixa e relatórios." },
  { path: "/implantacao", badge: "IM", title: "Implantação",
    description: "Assistente para configurar a empresa, o salão, os cartões e os tablets; pode ser revisitado.",
    note: "Exige o administrador da instalação." },
  { path: "/pdv", badge: "PDV", title: "PDV e caixa",
    description: "Venda de balcão, comandas, recebimento e fechamento de caixa." },
  { path: "/pedidos", badge: "SL", title: "Pedidos e salão",
    description: "Mesas abertas, chamados e acompanhamento do atendimento." },
  { path: "/cozinha", badge: "KDS", title: "Cozinha digital",
    description: "Produção por estação, sem valores financeiros." },
  { path: "/tablet", badge: "TB", title: "Atendimento dos garçons",
    description: "Início de atendimento, cardápio e comandas pelo celular ou tablet.",
    note: "O aparelho precisa estar pareado com o servidor." },
  { path: "/tablet/pair", badge: "CF", title: "Parear tablet",
    description: "Configuração e pareamento de celulares e tablets do atendimento." },
  { path: "/painel", badge: "TV", title: "Painel público",
    description: "Acompanhamento dos pedidos em TV ou monitor, sem dados administrativos." },
  { path: "/rastreio", badge: "RS", title: "Rastreamento",
    description: "Acompanhamento do pedido pelo cliente.",
    note: "O link é individual e gerado em cada pedido; o QR vai no comprovante." },
] as const;

type Palette = (typeof palettes)[keyof typeof palettes];
const frost = (palette: Palette) => `color-mix(in srgb, ${palette.surface} 82%, transparent)`;
const cardShadow = "0 1px 2px rgba(16,38,29,.05), 0 16px 38px -26px rgba(16,38,29,.55)";

/** Raiz do servidor: portal de módulos. O antigo atalho "/#laboratorio" continua indo ao admin. */
export function PortalPage() {
  const { hash } = useLocation();
  if (hash === "#laboratorio") {
    return <Navigate to={{ pathname: "/admin", hash }} replace />;
  }
  return <PortalContent />;
}

function PortalContent() {
  const [theme, toggleTheme] = useThemePreference();
  const palette = palettes[theme];
  const origin = typeof window === "undefined" ? "" : window.location.origin;

  return <div style={{
    minHeight: "100vh", margin: 0, background: palette.background, color: palette.text,
    fontFamily: typography.fontFamily, fontSize: typography.sizes.body,
    backgroundImage: `radial-gradient(circle at 8% 0%, ${palette.sage}26, transparent 40%),` +
      ` radial-gradient(circle at 94% 6%, ${palette.champagne}21, transparent 36%)`,
    backgroundAttachment: "fixed",
  }}>
    <style>{`
      .portal-card { transition: transform .16s ease, box-shadow .16s ease, border-color .16s ease; }
      .portal-card:hover { transform: translateY(-3px); box-shadow: 0 22px 44px -28px #10261d99; }
      .portal-card:focus-visible { outline: 3px solid ${palette.primary}; outline-offset: 3px; }
    `}</style>
    <header style={{
      borderBottom: `1px solid ${palette.border}`,
      background: frost(palette), backdropFilter: "blur(16px)",
      position: "relative",
    }}>
      <div aria-hidden="true" style={{
        height: 3, background: `linear-gradient(90deg, ${palette.primary}, ${palette.sage} 58%, ${palette.champagne})`,
      }} />
      <div style={{
        maxWidth: 1180, margin: "0 auto", padding: `${spacing.section - 4}px ${spacing.gutter}px`,
        display: "flex", alignItems: "center", justifyContent: "space-between", gap: spacing.gutter,
        flexWrap: "wrap",
      }}>
        <div style={{ display: "flex", alignItems: "center", gap: spacing.gutter - 4 }}>
          <span aria-hidden="true" style={{
            width: 46, height: 46, borderRadius: "50%", display: "inline-grid", placeItems: "center",
            border: `1px solid ${palette.champagne}`, color: palette.champagne,
            fontFamily: typography.headingFamily, fontSize: 23, flex: "none",
            background: `${palette.champagne}14`,
          }}>R</span>
          <div>
            <div style={{ color: palette.text, fontFamily: typography.headingFamily,
              fontSize: typography.sizes.headline, lineHeight: 1.1, letterSpacing: "-0.01em" }}>
              RhemAlice<span style={{ color: palette.champagne }}>·</span>Food
            </div>
            <div style={{ color: palette.textSecondary, marginTop: 4,
              fontSize: 11, letterSpacing: typography.tracking.brand, textTransform: "uppercase" }}>
              Central de acesso do servidor
            </div>
          </div>
        </div>
        <button type="button" onClick={toggleTheme} aria-label="Alternar tema" style={{
          border: `1px solid ${palette.border}`, background: palette.surface,
          color: palette.text, borderRadius: radius.pill, padding: "10px 18px",
          font: "inherit", fontSize: 14, fontWeight: typography.weights.medium, cursor: "pointer",
          minHeight: 44,
        }}>{theme === "dark" ? "Tema claro" : "Tema escuro"}</button>
      </div>
    </header>

    <main style={{ maxWidth: 1180, margin: "0 auto",
      padding: `${spacing.section + 8}px ${spacing.gutter}px 48px` }}>
      <p style={{ margin: 0, color: palette.champagne, fontSize: 11, fontWeight: 700,
        letterSpacing: typography.tracking.brand, textTransform: "uppercase" }}>
        Hospitalidade, organizada
      </p>
      <h1 style={{ margin: "10px 0 12px", fontFamily: typography.headingFamily, fontWeight: 400,
        fontSize: "clamp(30px, 4vw, 44px)", lineHeight: 1.12, letterSpacing: "-0.015em",
        color: palette.text }}>
        Escolha por onde começar.
      </h1>
      <p style={{ margin: `0 0 ${spacing.section}px`, color: palette.textSecondary,
        fontSize: typography.sizes.bodyLarge, maxWidth: 760, lineHeight: 1.6 }}>
        Cada área mantém a própria autenticação e permissões; o pareamento do tablet continua
        sendo feito no próprio aparelho.
      </p>

      <div style={{
        display: "grid", gap: spacing.gutter,
        gridTemplateColumns: "repeat(auto-fit, minmax(min(100%, 260px), 1fr))",
      }}>
        {modules.map(module => <ModuleCard key={module.path} module={module}
          palette={palette} origin={origin} />)}
      </div>

      <RecoveryPanel palette={palette} />

      <p style={{ margin: `${spacing.section}px 0 0`, color: palette.textSecondary,
        fontSize: typography.sizes.caption, lineHeight: 1.5 }}>
        Endereços completos: use os links acima em outro dispositivo conectado à mesma rede do
        servidor. No Desktop, a <strong style={{ color: palette.text }}>Central de acesso</strong>
        {" "}mostra os mesmos endereços com QR Code e teste de conexão.
      </p>
    </main>
  </div>;
}

function RecoveryPanel({ palette }: { palette: Palette }) {
  const base = apiBaseUrl(import.meta.env.VITE_API_BASE_URL);
  const [login, setLogin] = useState("");
  const [token, setToken] = useState("");
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [message, setMessage] = useState("");
  const [busy, setBusy] = useState(false);

  async function post(path: string, body: unknown): Promise<Response> {
    return fetch(`${base}${path}`, { method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify(body) });
  }

  async function requestCode() {
    if (!login.trim()) { setMessage("Informe seu login."); return; }
    setBusy(true); setMessage("Solicitando o código...");
    try {
      const response = await post("/v1/password/forgot", { login: login.trim() });
      if (!response.ok) throw new Error(`Falha (${response.status})`);
      setMessage("Se o usuário existir e tiver e-mail cadastrado, o código será enviado. " +
        "Sem e-mail, peça ao administrador a redefinição assistida.");
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Não foi possível solicitar o código.");
    } finally { setBusy(false); }
  }

  async function resetPassword() {
    if (!token.trim()) { setMessage("Informe o código recebido por e-mail."); return; }
    if (password !== confirm) { setMessage("As senhas não coincidem."); return; }
    setBusy(true); setMessage("Alterando a senha...");
    try {
      const response = await post("/v1/password/reset", { token: token.trim(), new_password: password });
      if (!response.ok) throw new Error(response.status === 422
        ? "Código inválido ou expirado." : `Falha (${response.status})`);
      setMessage("Senha alterada. Entre novamente com a nova senha.");
      setToken(""); setPassword(""); setConfirm("");
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Não foi possível alterar a senha.");
    } finally { setBusy(false); }
  }

  const field = {
    width: "100%", boxSizing: "border-box" as const, padding: "11px 13px", font: "inherit",
    color: palette.text, background: palette.surface, border: `1px solid ${palette.border}`,
    borderRadius: radius.small,
  };
  const action = {
    border: 0, borderRadius: radius.small, padding: "10px 18px", font: "inherit", cursor: "pointer",
    background: palette.primary, color: palette.onPrimary, fontWeight: typography.weights.bold,
    minHeight: 44,
  };
  return <section style={{
    marginTop: spacing.section, background: frost(palette),
    backdropFilter: "blur(14px)", border: `1px solid ${palette.border}`,
    borderTop: `3px solid ${palette.sage}`,
    borderRadius: radius.large, padding: spacing.section - 8, boxShadow: cardShadow,
  }}>
    <strong style={{ fontFamily: typography.headingFamily, fontWeight: 400,
      fontSize: typography.sizes.title }}>Recuperar senha</strong>
    <p style={{ color: palette.textSecondary, lineHeight: 1.55 }}>
      Receba um código por e-mail e defina uma nova senha. O código vale 30 minutos e só pode
      ser usado uma vez. Sem e-mail cadastrado, use a redefinição assistida no Desktop.
    </p>
    <div style={{ display: "grid", gap: 10, maxWidth: 720 }}>
      <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
        <input aria-label="Login para recuperação" placeholder="Seu login" value={login}
          onChange={event => setLogin(event.target.value)} style={{ ...field, flex: "1 1 240px" }} />
        <button type="button" disabled={busy} onClick={() => void requestCode()} style={action}>
          Enviar código</button>
      </div>
      <input aria-label="Código de recuperação" placeholder="Código recebido por e-mail" value={token}
        onChange={event => setToken(event.target.value)} style={field} />
      <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
        <input aria-label="Nova senha" type="password" placeholder="Nova senha" value={password}
          onChange={event => setPassword(event.target.value)} style={{ ...field, flex: "1 1 200px" }} />
        <input aria-label="Confirmar nova senha" type="password" placeholder="Confirmar nova senha" value={confirm}
          onChange={event => setConfirm(event.target.value)} style={{ ...field, flex: "1 1 200px" }} />
        <button type="button" disabled={busy} onClick={() => void resetPassword()} style={action}>
          Alterar senha</button>
      </div>
      {message && <div role="status" style={{ color: palette.textSecondary, lineHeight: 1.5 }}>{message}</div>}
    </div>
  </section>;
}

function ModuleCard({ module, palette, origin }: {
  module: PortalModule;
  palette: Palette;
  origin: string;
}) {
  return <a href={module.path} className="portal-card" style={{
    display: "flex", flexDirection: "column", gap: spacing.unit + 4,
    background: frost(palette), backdropFilter: "blur(12px)",
    border: `1px solid ${palette.border}`,
    borderRadius: radius.large, padding: spacing.gutter + 8,
    color: palette.text, textDecoration: "none", boxShadow: cardShadow,
  }}>
    <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
      <span aria-hidden="true" style={{
        display: "inline-grid", placeItems: "center", minWidth: 42, height: 42,
        borderRadius: "50%", background: `${palette.champagne}1f`, color: palette.primary,
        border: `1px solid ${palette.champagne}66`,
        fontWeight: typography.weights.bold, fontSize: 12, letterSpacing: 0.5,
      }}>{module.badge}</span>
      <strong style={{ fontFamily: typography.headingFamily, fontWeight: 400,
        fontSize: typography.sizes.title }}>{module.title}</strong>
    </div>
    <span style={{ color: palette.textSecondary, lineHeight: 1.55 }}>{module.description}</span>
    <code style={{
      color: palette.textSecondary, fontSize: 13, overflowWrap: "anywhere",
      background: palette.surfaceSecondary, borderRadius: radius.small, padding: "6px 8px",
      border: `1px solid ${palette.border}`,
    }}>{origin}{module.path}</code>
    {module.note && <span style={{ color: palette.warning, fontSize: typography.sizes.caption }}>
      {module.note}
    </span>}
  </a>;
}
