import { useEffect, useState } from "react";
import type { FormEvent } from "react";
import {
  Alert, Box, Button, CircularProgress, Dialog, DialogActions, DialogContent, DialogTitle,
  Divider, IconButton, InputAdornment, Link, Stack, TextField, Tooltip, Typography,
} from "@mui/material";
import { alpha } from "@mui/material/styles";
import ArrowForwardRounded from "@mui/icons-material/ArrowForwardRounded";
import DarkModeRounded from "@mui/icons-material/DarkModeRounded";
import LightModeRounded from "@mui/icons-material/LightModeRounded";
import LockRounded from "@mui/icons-material/LockRounded";
import PersonOutlineRounded from "@mui/icons-material/PersonOutlineRounded";
import VisibilityOffOutlined from "@mui/icons-material/VisibilityOffOutlined";
import VisibilityOutlined from "@mui/icons-material/VisibilityOutlined";
import { useLocation } from "react-router-dom";
import { apiBaseUrl } from "../../shared/api/client";
import { palettes, radius, typography } from "../../shared/theme/tokens";
import type { Theme } from "../../shared/theme/preference";
import { moduleForPath } from "./moduleAccess";
import { useOperationsAuth } from "./AuthContext";
import { SageArt } from "./SageArt";

const institutional = {
  ink: "#f3efe4",
  champagne: "#c9ad78",
  deep: "#123528",
  deeper: "#0d241c",
} as const;

type LoginPageProps = { theme: Theme; onToggleTheme: () => void };

/** Entrada do operador. Sem cadastro e sem credencial persistida. */
export function LoginPage({ theme, onToggleTheme }: LoginPageProps) {
  const { status, error, signIn } = useOperationsAuth();
  const location = useLocation();
  const module = moduleForPath(location.pathname);
  const palette = palettes[theme];
  const [login, setLogin] = useState("");
  const [password, setPassword] = useState("");
  const [showPassword, setShowPassword] = useState(false);
  const [recoveryOpen, setRecoveryOpen] = useState(false);
  const busy = status === "signingIn";

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const user = login.trim();
    if (!user || !password || busy) return;
    setPassword("");
    void signIn(user, password);
  }

  function openRecovery() {
    setRecoveryOpen(true);
  }

  return <Box sx={{
    minHeight: "100dvh", display: "grid", color: palette.text, background: palette.background,
    gridTemplateColumns: { xs: "1fr", md: "minmax(0, 1.04fr) minmax(0, 0.96fr)" },
    gridTemplateRows: { xs: "auto 1fr", md: "1fr" },
  }}>
    {/* Área institucional: arte gastronômica própria, sempre em verde profundo */}
    <Box component="aside" aria-label="RhemAlice-Food"
      sx={{
        position: "relative", overflow: "hidden", isolation: "isolate",
        minHeight: { xs: 248, sm: 300, md: "100%" },
        display: "flex", flexDirection: "column", justifyContent: "space-between",
        px: { xs: 3, sm: 5, lg: 7 }, py: { xs: 3, sm: 4, lg: 6 },
        color: institutional.ink,
        background: `
          radial-gradient(circle at 22% 18%, rgba(143,166,140,0.34), transparent 46%),
          radial-gradient(circle at 86% 78%, rgba(191,162,106,0.20), transparent 42%),
          linear-gradient(155deg, ${institutional.deep} 0%, ${institutional.deeper} 100%)`,
        "&::after": {
          content: '""', position: "absolute", inset: 0, zIndex: -1, pointerEvents: "none",
          background: "linear-gradient(180deg, rgba(13,36,28,0.10), rgba(13,36,28,0.72) 78%)",
        },
      }}>
      <SageArt />
      <Stack direction="row" spacing={1.5} alignItems="center" sx={{ position: "relative" }}>
        <Box aria-hidden="true" sx={{
          width: 44, height: 44, borderRadius: "50%", display: "grid", placeItems: "center",
          border: `1px solid ${alpha(institutional.champagne, 0.75)}`,
          fontFamily: typography.headingFamily, fontSize: 22, color: institutional.champagne,
          background: alpha(institutional.champagne, 0.08),
        }}>R</Box>
        <Box>
          <Typography sx={{ fontFamily: typography.headingFamily, fontSize: { xs: 22, sm: 26 },
            lineHeight: 1.1, letterSpacing: "0.01em" }}>
            RhemAlice<span style={{ color: institutional.champagne }}>·</span>Food
          </Typography>
          <Typography sx={{ fontSize: 11, letterSpacing: typography.tracking.brand,
            textTransform: "uppercase", color: alpha(institutional.ink, 0.62), mt: 0.5 }}>
            Gestão de restaurantes
          </Typography>
        </Box>
      </Stack>

      <Box sx={{ position: "relative", maxWidth: 520, mt: { xs: 2, md: 0 } }}>
        <Box aria-hidden="true" sx={{
          width: 44, height: 1, mb: 2, background: institutional.champagne, opacity: 0.8,
        }} />
        <Typography component="h1" sx={{
          fontFamily: typography.headingFamily, fontWeight: 400,
          fontSize: { xs: 30, sm: 38, lg: 48 }, lineHeight: 1.1, letterSpacing: "-0.015em",
          color: institutional.ink,
        }}>
          A arte de receber,<br />com precisão.
        </Typography>
        <Typography sx={{
          mt: 2, maxWidth: 420, color: alpha(institutional.ink, 0.74),
          fontSize: { xs: 15, sm: typography.sizes.bodyLarge }, lineHeight: 1.65,
          display: { xs: "none", sm: "block" },
        }}>
          Salão, cozinha, caixa e retaguarda no mesmo ritmo — com a hospitalidade
          que o seu restaurante já pratica.
        </Typography>

        <Stack spacing={1.25} sx={{ mt: 3.5, display: { xs: "none", sm: "flex" } }}>
          {["Operação local, mesmo sem internet",
            "Cardápio, pedidos e produção integrados",
            "Seus dados permanecem no seu servidor"].map(item =>
            <Stack key={item} direction="row" spacing={1.5} alignItems="center">
              <Box aria-hidden="true" sx={{
                width: 5, height: 5, borderRadius: "50%", background: institutional.champagne,
                boxShadow: `0 0 0 4px ${alpha(institutional.champagne, 0.14)}`, flex: "none",
              }} />
              <Typography sx={{ fontSize: 14, color: alpha(institutional.ink, 0.78) }}>
                {item}
              </Typography>
            </Stack>)}
        </Stack>
      </Box>

      <Typography sx={{
        position: "relative", mt: { xs: 2, md: 0 }, fontSize: 12, letterSpacing: "0.06em",
        textTransform: "uppercase", color: alpha(institutional.ink, 0.46),
        display: { xs: "none", md: "block" },
      }}>
        Servidor local · rede do restaurante
      </Typography>
    </Box>

    {/* Área de autenticação: marfim texturizado + cartão translúcido */}
    <Box component="main" sx={{
      position: "relative", display: "grid", placeItems: "center",
      px: { xs: 2, sm: 4, lg: 6 }, py: { xs: 4, sm: 6 },
      backgroundImage: `
        radial-gradient(circle at 84% 8%, ${alpha(palette.sage, 0.22)}, transparent 42%),
        radial-gradient(circle at 8% 92%, ${alpha(palette.champagne, 0.16)}, transparent 40%),
        repeating-linear-gradient(0deg, ${alpha(palette.text, 0.018)} 0 1px, transparent 1px 3px)`,
    }}>
      <Tooltip title={theme === "dark" ? "Usar tema claro" : "Usar tema escuro"}>
        <IconButton onClick={onToggleTheme} aria-label="Alternar tema"
          sx={{
            position: "absolute", top: { xs: 12, sm: 24 }, right: { xs: 12, sm: 24 },
            color: "text.secondary",
            border: 1, borderColor: "divider", bgcolor: alpha(palette.surface, 0.6),
            "&:hover": { color: "primary.main", borderColor: "secondary.main" },
          }}>
          {theme === "dark" ? <LightModeRounded /> : <DarkModeRounded />}
        </IconButton>
      </Tooltip>

      <Box sx={{ width: "100%", maxWidth: 452, position: "relative" }}>
        <Box component="form" onSubmit={submit} noValidate sx={{
          position: "relative", overflow: "hidden",
          borderRadius: `${radius.large}px`,
          border: `1px solid ${alpha(palette.border, 0.9)}`,
          borderTop: `3px solid ${palette.primary}`,
          backgroundColor: theme === "light" ? "rgba(255,253,247,0.74)" : "rgba(23,35,29,0.74)",
          backdropFilter: "blur(20px) saturate(150%)",
          WebkitBackdropFilter: "blur(20px) saturate(150%)",
          boxShadow: `0 32px 80px -48px ${alpha(palette.text, 0.75)}, 0 1px 0 ${alpha("#ffffff", 0.35)} inset`,
          p: { xs: 3, sm: 4.5 },
        }}>
          <Typography sx={{
            fontSize: 11, letterSpacing: typography.tracking.brand, textTransform: "uppercase",
            color: "secondary.main", fontWeight: 700,
          }}>
            Acesso restrito
          </Typography>
          <Typography component="h2" sx={{
            fontFamily: typography.headingFamily, fontWeight: 400, mt: 1,
            fontSize: { xs: 28, sm: 34 }, lineHeight: 1.15, color: "text.primary",
          }}>
            Bem-vindo de volta
          </Typography>
          <Typography sx={{ mt: 1, color: "text.secondary", lineHeight: 1.55, fontSize: 15 }}>
            {module
              ? `Entre com sua conta para acessar ${module.label}.`
              : "Entre com sua conta para continuar o atendimento."}
          </Typography>

          <Stack spacing={2} sx={{ mt: 3 }}>
            {error && <Alert severity="error" role="alert">{error}</Alert>}

            <TextField label="Usuário" value={login} onChange={event => setLogin(event.target.value)}
              autoComplete="username" autoFocus required inputProps={{ minLength: 3, maxLength: 80 }}
              disabled={busy} fullWidth
              InputProps={{ startAdornment: <InputAdornment position="start">
                <PersonOutlineRounded fontSize="small" />
              </InputAdornment> }} />

            <Box>
              <TextField label="Senha" type={showPassword ? "text" : "password"} value={password}
                onChange={event => setPassword(event.target.value)} autoComplete="current-password"
                required inputProps={{ maxLength: 1024 }} disabled={busy} fullWidth
                InputProps={{
                  startAdornment: <InputAdornment position="start">
                    <LockRounded fontSize="small" />
                  </InputAdornment>,
                  endAdornment: <InputAdornment position="end">
                    <IconButton edge="end" size="small" disabled={busy}
                      aria-label={showPassword ? "Ocultar senha" : "Mostrar senha"}
                      onClick={() => setShowPassword(value => !value)}>
                      {showPassword ? <VisibilityOffOutlined fontSize="small" />
                        : <VisibilityOutlined fontSize="small" />}
                    </IconButton>
                  </InputAdornment>,
                }} />
              <Box sx={{ display: "flex", justifyContent: "flex-end", mt: 0.5 }}>
                <Link component="button" type="button" underline="hover" onClick={openRecovery}
                  sx={{ fontSize: 13.5, color: "text.secondary", fontWeight: 500,
                    "&:hover": { color: "primary.main" } }}>
                  Esqueci minha senha
                </Link>
              </Box>
            </Box>

            <Button type="submit" variant="contained" size="large"
              disabled={busy || !login.trim() || !password}
              endIcon={busy ? <CircularProgress size={18} color="inherit" />
                : <ArrowForwardRounded />}>
              {busy ? "Entrando..." : "Entrar no sistema"}
            </Button>
          </Stack>

          <Divider sx={{ my: 3 }} />
          <Typography sx={{ fontSize: 12.5, color: "text.secondary", lineHeight: 1.5,
            textAlign: "center" }}>
            A sessão permanece apenas nesta aba. Sem cadastro público.
          </Typography>
        </Box>

        <Typography sx={{ mt: 2.5, textAlign: "center", fontSize: 12,
          color: alpha(palette.textSecondary, 0.85), letterSpacing: "0.04em" }}>
          RhemAlice-Food · plataforma de gestão
        </Typography>
      </Box>
    </Box>

    <RecoveryDialog open={recoveryOpen} initialLogin={login}
      onClose={() => setRecoveryOpen(false)} />
  </Box>;
}

type Feedback = { text: string; tone: "info" | "error" | "success" } | null;

/** Recuperação de senha reaproveitando o contrato existente /v1/password/*. */
function RecoveryDialog({ open, initialLogin, onClose }: {
  open: boolean; initialLogin: string; onClose: () => void;
}) {
  const base = apiBaseUrl(import.meta.env.VITE_API_BASE_URL);
  const [step, setStep] = useState<1 | 2>(1);
  const [login, setLogin] = useState(initialLogin);
  const [token, setToken] = useState("");
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [feedback, setFeedback] = useState<Feedback>(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (open) setLogin(initialLogin);
  }, [open, initialLogin]);

  async function post(path: string, body: unknown): Promise<Response> {
    return fetch(`${base}${path}`, {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify(body),
    });
  }

  async function requestCode() {
    if (!login.trim()) { setFeedback({ text: "Informe seu login.", tone: "error" }); return; }
    setBusy(true); setFeedback({ text: "Solicitando o código...", tone: "info" });
    try {
      const response = await post("/v1/password/forgot", { login: login.trim() });
      if (!response.ok) throw new Error(`Falha (${response.status})`);
      setStep(2);
      setFeedback({ text: "Se o usuário existir e tiver e-mail cadastrado, o código será enviado. " +
        "O código vale 30 minutos e só pode ser usado uma vez.", tone: "info" });
    } catch (error) {
      setFeedback({ text: error instanceof Error ? error.message
        : "Não foi possível solicitar o código.", tone: "error" });
    } finally { setBusy(false); }
  }

  async function resetPassword() {
    if (!token.trim()) {
      setFeedback({ text: "Informe o código recebido por e-mail.", tone: "error" }); return;
    }
    if (password !== confirm) {
      setFeedback({ text: "As senhas não coincidem.", tone: "error" }); return;
    }
    setBusy(true); setFeedback({ text: "Alterando a senha...", tone: "info" });
    try {
      const response = await post("/v1/password/reset",
        { token: token.trim(), new_password: password });
      if (!response.ok) throw new Error(response.status === 422
        ? "Código inválido ou expirado." : `Falha (${response.status})`);
      setFeedback({ text: "Senha alterada. Entre novamente com a nova senha.", tone: "success" });
      setToken(""); setPassword(""); setConfirm("");
    } catch (error) {
      setFeedback({ text: error instanceof Error ? error.message
        : "Não foi possível alterar a senha.", tone: "error" });
    } finally { setBusy(false); }
  }

  function close() {
    setStep(1); setToken(""); setPassword(""); setConfirm("");
    setFeedback(null); onClose();
  }

  return <Dialog open={open} onClose={busy ? undefined : close} fullWidth maxWidth="xs">
    <DialogTitle sx={{ fontFamily: typography.headingFamily, fontWeight: 400, fontSize: 26,
      pb: 0.5 }}>
      Recuperar senha
    </DialogTitle>
    <DialogContent>
      <Typography sx={{ color: "text.secondary", fontSize: 14.5, lineHeight: 1.55, mb: 2.5 }}>
        {step === 1
          ? "Informe seu login. Enviaremos um código de uso único ao e-mail cadastrado."
          : "Digite o código recebido e defina a nova senha."}
      </Typography>

      {step === 1
        ? <Stack spacing={2}>
          <TextField label="Usuário" value={login} onChange={event => setLogin(event.target.value)}
            autoFocus fullWidth disabled={busy}
            InputProps={{ startAdornment: <InputAdornment position="start">
              <PersonOutlineRounded fontSize="small" />
            </InputAdornment> }} />
        </Stack>
        : <Stack spacing={2}>
          <TextField label="Código recebido" value={token}
            onChange={event => setToken(event.target.value)} autoFocus fullWidth disabled={busy} />
          <TextField label="Nova senha" type="password" value={password}
            onChange={event => setPassword(event.target.value)}
            autoComplete="new-password" fullWidth disabled={busy} />
          <TextField label="Confirmar nova senha" type="password" value={confirm}
            onChange={event => setConfirm(event.target.value)}
            autoComplete="new-password" fullWidth disabled={busy} />
          <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>
            Sem e-mail cadastrado, peça ao administrador a redefinição assistida no Desktop.
          </Typography>
        </Stack>}

      {feedback && <Alert severity={feedback.tone} role="status" sx={{ mt: 2 }}>
        {feedback.text}
      </Alert>}
    </DialogContent>
    <DialogActions sx={{ px: 3, pb: 2.5, gap: 1 }}>
      {step === 1
        ? <>
          <Button onClick={close} disabled={busy} color="inherit">Cancelar</Button>
          <Button variant="contained" onClick={() => void requestCode()} disabled={busy ||
            !login.trim()}>
            {busy ? "Enviando..." : "Enviar código"}
          </Button>
        </>
        : <>
          <Button onClick={() => { setStep(1); setFeedback(null); }} disabled={busy}
            color="inherit">Voltar</Button>
          <Button variant="contained" onClick={() => void resetPassword()}
            disabled={busy || !token.trim() || !password || !confirm}>
            {busy ? "Alterando..." : "Alterar senha"}
          </Button>
        </>}
    </DialogActions>
  </Dialog>;
}
