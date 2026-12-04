import { Fullscreen, NotificationsActive, NotificationsOff, Refresh } from "@mui/icons-material";
import { Alert, Box, Button, Chip, CircularProgress, IconButton, Stack, TextField, Typography } from "@mui/material";
import { ThemeProvider } from "@mui/material/styles";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useEffect, useMemo, useRef, useState } from "react";
import type { ReactNode } from "react";
import { ApiError, apiBaseUrl } from "../../shared/api/client";
import type { Theme } from "../../shared/theme/preference";
import { createAppTheme } from "../../shared/theme/muiTheme";
import { useOnlineStatus } from "../../shared/hooks/useOnlineStatus";
import { createPublicPanelApi } from "../../features/publicPanel/api";
import type { PanelSnapshot, PublicOrder } from "../../features/publicPanel/api";

const modeLabel = { pickup: "Retirada", tracking: "Acompanhamento" } as const;

export function PublicPanelPage(_props: { theme: Theme; onToggleTheme: () => void }) {
  const baseUrl = apiBaseUrl(import.meta.env.VITE_API_BASE_URL);
  const api = useMemo(() => createPublicPanelApi(window.fetch.bind(window), baseUrl), [baseUrl]);
  const queryClient = useQueryClient();
  const online = useOnlineStatus();
  const [now, setNow] = useState(Date.now());
  const [code, setCode] = useState("");
  const [audio, setAudio] = useState(false);
  const [notice, setNotice] = useState("");
  const lastReady = useRef("");
  const audioContext = useRef<AudioContext | null>(null);

  useEffect(() => {
    const timer = window.setInterval(() => setNow(Date.now()), 1000);
    return () => window.clearInterval(timer);
  }, []);

  const panel = useQuery({
    queryKey: ["public-panel"],
    queryFn: () => api.panel(),
    refetchInterval: 4_000,
    retry: (count, error) => error instanceof ApiError && error.status === 0 && count < 3,
  });
  const unauthorized = panel.error instanceof ApiError && (panel.error.status === 401 || panel.error.status === 404);
  const data = panel.data;
  const settings = data?.settings;
  const panelTheme = useMemo(() => createAppTheme(settings?.theme ?? "dark"), [settings?.theme]);
  const pairing = useMutation({
    mutationFn: () => api.pair(code.trim(), navigator.platform, "panel"),
    onSuccess: async () => {
      setNotice("");
      await queryClient.invalidateQueries({ queryKey: ["public-panel"] });
    },
    onError: error => setNotice(pairError(error)),
  });

  useEffect(() => {
    if (!data) return;
    const ready = data.orders.filter(order => order.status === "ready").map(order => order.public_code).sort().join("|");
    if (lastReady.current !== "" && ready !== lastReady.current && audio) {
      const previous = new Set(lastReady.current.split("|"));
      if (ready.split("|").some(value => value && !previous.has(value))) beep(audioContext);
    }
    lastReady.current = ready;
  }, [data, audio]);

  function enableAudio() {
    if (!audio) {
      audioContext.current ??= new AudioContext();
      void audioContext.current.resume();
    }
    setAudio(value => !value);
  }

  function fullscreen() {
    if (document.fullscreenElement) void document.exitFullscreen();
    else void document.documentElement.requestFullscreen?.();
  }

  if (panel.isPending && !data) {
    return <Splash><CircularProgress /></Splash>;
  }
  if (unauthorized) {
    return <ThemeProvider theme={createAppTheme("dark")}><Splash>
      <Stack spacing={2} sx={{ width: "min(420px, 100%)" }} alignItems="stretch">
        <Typography sx={{ fontWeight: 900, fontSize: 28, textAlign: "center" }}>Painel público</Typography>
        <Typography color="text.secondary" sx={{ textAlign: "center" }}>
          Informe o código de pareamento gerado no Desktop para exibir os pedidos.
        </Typography>
        <TextField value={code} onChange={event => setCode(event.target.value)} label="Código de pareamento"
          autoFocus inputProps={{ autoCapitalize: "characters", maxLength: 20 }} />
        {notice && <Alert severity="warning">{notice}</Alert>}
        <Button variant="contained" size="large" sx={{ minHeight: 52 }} disabled={pairing.isPending || code.trim().length < 4}
          onClick={() => pairing.mutate()}>Parear painel</Button>
      </Stack>
    </Splash></ThemeProvider>;
  }

  return <ThemeProvider theme={panelTheme}>
    <Box sx={{ minHeight: "100vh", bgcolor: "background.default", color: "text.primary", display: "flex", flexDirection: "column" }}>
      <Box component="header" sx={{ px: { xs: 2, md: 4 }, py: 1.5, display: "flex", alignItems: "center", gap: 1.5,
        borderBottom: 1, borderColor: "divider", bgcolor: "background.paper", flexWrap: "wrap" }}>
        {data?.has_logo && <img src={api.panelLogoUrl()} alt="" height={44} style={{ maxWidth: 150, objectFit: "contain" }} />}
        <Box sx={{ minWidth: 0 }}>
          <Typography sx={{ fontWeight: 900, fontSize: { xs: 22, md: 30 }, lineHeight: 1.1 }}>
            {data?.display_name || "Painel público"}
          </Typography>
          <Typography color="text.secondary">{data?.establishment_name}
            {settings ? ` · ${modeLabel[settings.mode]}` : ""}</Typography>
        </Box>
        <Box sx={{ flex: 1 }} />
        <Typography sx={{ fontWeight: 800, fontSize: { xs: 22, md: 30 }, fontVariantNumeric: "tabular-nums" }}>
          {new Date(now).toLocaleTimeString("pt-BR", { hour: "2-digit", minute: "2-digit" })}
        </Typography>
        <IconButton aria-label={audio ? "Desativar som" : "Ativar som"} onClick={enableAudio} color={audio ? "primary" : "default"}>
          {audio ? <NotificationsActive /> : <NotificationsOff />}
        </IconButton>
        <IconButton aria-label="Tela cheia" onClick={fullscreen}><Fullscreen /></IconButton>
        <IconButton aria-label="Atualizar painel" onClick={() => void panel.refetch()}><Refresh /></IconButton>
      </Box>
      {(!online || panel.isError) && <Alert severity="warning" sx={{ borderRadius: 0 }}>
        Sem conexão. A última leitura permanece visível e será atualizada ao reconectar.
      </Alert>}
      {settings?.institutional_message && <Typography sx={{ px: { xs: 2, md: 4 }, py: 1, color: "text.secondary" }}>
        {settings.institutional_message}</Typography>}
      <Board data={data} now={now} />
      <Box component="footer" sx={{ px: 2, py: 1, mt: "auto", color: "text.secondary", fontSize: 13,
        borderTop: 1, borderColor: "divider", display: "flex", justifyContent: "space-between", gap: 1 }}>
        <span>Atualização a cada {settings?.refresh_seconds ?? 4}s</span>
        <span>{panel.isError ? "Leitura desatualizada" : data ? `Atualizado ${new Date(data.generated_at).toLocaleTimeString("pt-BR")}` : ""}</span>
      </Box>
    </Box>
  </ThemeProvider>;
}

function Board({ data, now }: { data?: PanelSnapshot; now: number }) {
  const orders = data?.orders ?? [];
  const preparing = orders.filter(order => order.status === "received" || order.status === "preparing");
  const ready = orders.filter(order => order.status === "ready");
  const delivered = orders.filter(order => order.status === "delivered");
  return <Box component="main" sx={{ flex: 1, p: { xs: 2, md: 3 }, display: "flex", flexDirection: "column", gap: 2 }}>
    <Box sx={{ display: "grid", gap: 2, gridTemplateColumns: { xs: "1fr", md: "1fr 1fr" }, flex: 1 }}>
      <Column title="Em preparação" tone="warning" orders={preparing} now={now} empty="Nenhum pedido em preparação" />
      <Column title={data?.settings.mode === "pickup" ? "Prontos para retirada" : "Prontos"}
        tone="success" orders={ready} now={now} empty="Nenhum pedido pronto" />
    </Box>
    {delivered.length > 0 && <Box>
      <Typography sx={{ fontWeight: 800, color: "text.secondary", mb: 1 }}>Concluídos recentemente</Typography>
      <Stack direction="row" gap={1.5} flexWrap="wrap">
        {delivered.map(order => <Chip key={order.public_code} size="medium" color="success" variant="outlined"
          label={`${order.label} ${order.public_code}`} sx={{ fontSize: 18, minHeight: 40 }} />)}
      </Stack>
    </Box>}
  </Box>;
}

function Column({ title, tone, orders, now, empty }: {
  title: string; tone: "warning" | "success"; orders: PublicOrder[]; now: number; empty: string;
}) {
  return <Box sx={{ display: "flex", flexDirection: "column", gap: 1.5 }}>
    <Stack direction="row" alignItems="center" gap={1}>
      <Typography sx={{ fontWeight: 900, fontSize: { xs: 22, md: 28 } }}>{title}</Typography>
      <Chip size="small" label={orders.length} color={tone} />
    </Stack>
    {orders.length === 0 ? <Box sx={{ flex: 1, minHeight: 180, display: "grid", placeItems: "center",
      border: 1, borderStyle: "dashed", borderColor: "divider", borderRadius: 2, color: "text.secondary", fontSize: 18 }}>
      {empty}
    </Box> : <Stack spacing={1.5}>
      {orders.map(order => <Box key={order.public_code} sx={{ p: { xs: 1.5, md: 2.5 }, borderRadius: 2,
        bgcolor: tone === "success" ? "success.main" : "warning.main",
        color: tone === "success" ? "success.contrastText" : "warning.contrastText",
        border: 4, borderColor: order.highlight ? "primary.main" : "transparent",
        boxShadow: order.highlight ? 6 : 1 }}>
        <Stack direction="row" alignItems="baseline" justifyContent="space-between" gap={1}>
          <Box>
            <Typography sx={{ fontSize: { xs: 40, md: 62 }, fontWeight: 900, lineHeight: 0.95,
              letterSpacing: 1, fontVariantNumeric: "tabular-nums" }}>{order.public_code}</Typography>
            <Typography sx={{ fontWeight: 700, fontSize: { xs: 16, md: 20 } }}>{order.label}</Typography>
          </Box>
          <Box sx={{ textAlign: "right" }}>
            <Typography sx={{ fontWeight: 800 }}>{order.status_text}</Typography>
            <Typography variant="body2" sx={{ opacity: 0.85 }}>
              {order.ready_at ? `${Math.max(0, Math.floor((now - Date.parse(order.ready_at)) / 60000))} min` : ""}
            </Typography>
          </Box>
        </Stack>
      </Box>)}
    </Stack>}
  </Box>;
}

function Splash({ children }: { children: ReactNode }) {
  return <Box sx={{ minHeight: "100vh", display: "grid", placeItems: "center", bgcolor: "background.default", p: 2 }}>
    {children}
  </Box>;
}

function beep(context: React.RefObject<AudioContext | null>) {
  const audio = context.current;
  if (!audio) return;
  const oscillator = audio.createOscillator();
  const gain = audio.createGain();
  oscillator.type = "sine";
  oscillator.frequency.value = 880;
  gain.gain.setValueAtTime(0.0001, audio.currentTime);
  gain.gain.exponentialRampToValueAtTime(0.18, audio.currentTime + 0.02);
  gain.gain.exponentialRampToValueAtTime(0.0001, audio.currentTime + 0.45);
  oscillator.connect(gain);
  gain.connect(audio.destination);
  oscillator.start();
  oscillator.stop(audio.currentTime + 0.5);
}

function pairError(error: unknown): string {
  if (!(error instanceof ApiError)) return "Não foi possível parear o painel.";
  if (error.code === "pairing_code_expired") return "O código expirou. Gere outro no Desktop.";
  if (error.code === "pairing_code_used") return "Este código já foi utilizado.";
  if (error.code === "pairing_code_invalid") return "Código inválido.";
  if (error.code === "pairing_temporarily_limited") return "Muitas tentativas. Aguarde e tente novamente.";
  return error.message;
}
