import { CheckCircle, LocalDining, Refresh, Schedule, SoupKitchen } from "@mui/icons-material";
import { Alert, Box, Button, CircularProgress, Stack, Typography } from "@mui/material";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { useEffect, useMemo, useState } from "react";
import type { ReactNode } from "react";
import { ApiError, apiBaseUrl } from "../../shared/api/client";
import type { Theme } from "../../shared/theme/preference";
import { useOnlineStatus } from "../../shared/hooks/useOnlineStatus";
import { createPublicPanelApi } from "../../features/publicPanel/api";
import type { PublicOrderStatus } from "../../features/publicPanel/api";

const statusIcon: Record<PublicOrderStatus, ReactNode> = {
  received: <Schedule />, preparing: <SoupKitchen />, ready: <CheckCircle />, delivered: <LocalDining />,
  cancelled: <Schedule />,
};
const statusTitle: Record<PublicOrderStatus, string> = {
  received: "Pedido recebido", preparing: "Em preparação", ready: "Pronto", delivered: "Entregue",
  cancelled: "Indisponível",
};

export function TrackingPage(_props: { theme: Theme; onToggleTheme: () => void }) {
  const baseUrl = apiBaseUrl(import.meta.env.VITE_API_BASE_URL);
  const api = useMemo(() => createPublicPanelApi(window.fetch.bind(window), baseUrl), [baseUrl]);
  const queryClient = useQueryClient();
  const online = useOnlineStatus();
  const [token, setToken] = useState(() => {
    const params = new URLSearchParams(window.location.hash.replace(/^#/, ""));
    return params.get("t") ?? "";
  });
  const [notice, setNotice] = useState("");
  useEffect(() => {
    const readHash = () => {
      const params = new URLSearchParams(window.location.hash.replace(/^#/, ""));
      const next = params.get("t");
      if (next) setToken(next);
    };
    window.addEventListener("hashchange", readHash);
    return () => window.removeEventListener("hashchange", readHash);
  }, []);
  const tracking = useQuery({
    queryKey: ["public-tracking", token],
    queryFn: () => token ? api.trackingSession(token) : api.tracking(),
    refetchInterval: query => query.state.error instanceof ApiError && query.state.error.status === 404 ? false : 4_000,
    retry: (count, error) => error instanceof ApiError && error.status === 0 && count < 3,
  });
  const data = tracking.data;
  const invalid = tracking.error instanceof ApiError && (tracking.error.status === 404 || tracking.error.status === 401);
  const limited = tracking.error instanceof ApiError && tracking.error.status === 429;

  useEffect(() => {
    if (data && token) {
      window.history.replaceState(null, "", window.location.pathname + window.location.search);
      setToken("");
    }
  }, [data, token]);

  async function end() {
    try { await api.endTracking(); } catch { /* cookie expira sozinho */ }
    setToken("");
    setNotice("Acompanhamento encerrado neste dispositivo.");
    void queryClient.removeQueries({ queryKey: ["public-tracking"] });
  }

  return <Box sx={{ minHeight: "100vh", bgcolor: "background.default", display: "flex", flexDirection: "column" }}>
    <Box component="header" sx={{ px: { xs: 2, md: 4 }, py: 2, borderBottom: 1, borderColor: "divider",
      bgcolor: "background.paper", display: "flex", alignItems: "center", gap: 2 }}>
      <img src={api.trackingLogoUrl()} alt="" height={40} style={{ maxWidth: 120, objectFit: "contain" }}
        onError={event => { event.currentTarget.style.display = "none"; }} />
      <Box sx={{ minWidth: 0 }}>
        <Typography sx={{ fontWeight: 900, color: "primary.main", fontSize: 20 }}>RhemAlice-Food</Typography>
        <Typography variant="body2" color="text.secondary">Acompanhamento do pedido</Typography>
      </Box>
      <Box sx={{ flex: 1 }} />
      <Button startIcon={<Refresh />} onClick={() => void tracking.refetch()} disabled={tracking.isFetching}>Atualizar</Button>
    </Box>
    {!online && <Alert severity="warning" sx={{ borderRadius: 0 }}>
      Sem conexão. A última leitura permanece visível e será atualizada ao reconectar.
    </Alert>}
    {notice && <Alert severity="info" sx={{ borderRadius: 0 }} onClose={() => setNotice("")}>{notice}</Alert>}
    <Box component="main" sx={{ flex: 1, width: "100%", maxWidth: 720, mx: "auto", p: { xs: 2, sm: 3 } }}>
      {tracking.isPending && !data && <Box sx={{ display: "grid", placeItems: "center", py: 8 }}><CircularProgress /></Box>}
      {invalid && !data && <Stack spacing={2} sx={{ py: 6, textAlign: "center" }}>
        <Typography sx={{ fontWeight: 900, fontSize: 28 }}>Acompanhamento indisponível</Typography>
        <Typography color="text.secondary">Este link expirou, foi revogado ou não pertence a um pedido autorizado.</Typography>
      </Stack>}
      {limited && !data && <Alert severity="warning">Muitas consultas. Aguarde alguns instantes e tente novamente.</Alert>}
      {tracking.isError && !invalid && !limited && !data && <Alert severity="error">Não foi possível consultar o pedido.</Alert>}
      {data && <Stack spacing={3}>
        <Box sx={{ p: { xs: 2, sm: 3 }, borderRadius: 2, bgcolor: "background.paper", border: 1, borderColor: "divider" }}>
          <Stack direction="row" alignItems="center" justifyContent="space-between" gap={1}>
            <Box>
              <Typography color="text.secondary" sx={{ fontWeight: 700 }}>{data.label}</Typography>
              <Typography sx={{ fontWeight: 900, fontSize: { xs: 42, sm: 56 }, lineHeight: 1 }}>{data.public_code}</Typography>
            </Box>
            <Box sx={{ color: statusColor(data.status), fontSize: { xs: 44, sm: 56 } }}>{statusIcon[data.status]}</Box>
          </Stack>
          <Typography sx={{ mt: 2, fontWeight: 900, fontSize: { xs: 24, sm: 30 }, color: statusColor(data.status) }}>
            {statusTitle[data.status]}
          </Typography>
          <Typography sx={{ fontSize: { xs: 17, sm: 20 }, mt: 0.5 }}>{data.message}</Typography>
          <Typography variant="body2" color="text.secondary" sx={{ mt: 2 }}>
            {tracking.isError ? "Leitura desatualizada · " : ""}Atualizado {new Date(data.updated_at).toLocaleTimeString("pt-BR")}
          </Typography>
        </Box>
        <Box>
          <Typography sx={{ fontWeight: 800, fontSize: 20, mb: 1 }}>Etapas</Typography>
          {data.events.length === 0 ? <Typography color="text.secondary">As etapas aparecerão aqui.</Typography> :
            <Stack spacing={0}>
              {data.events.map((event, index) => <Box key={`${event.type}-${event.occurred_at}`} sx={{
                display: "grid", gridTemplateColumns: "28px 1fr", gap: 1.5, position: "relative",
                pb: index === data.events.length - 1 ? 0 : 2.5 }}>
                {index < data.events.length - 1 && <Box sx={{ position: "absolute", left: 13, top: 26, bottom: 0,
                  width: 2, bgcolor: "divider" }} />}
                <Box sx={{ width: 28, height: 28, borderRadius: "50%", bgcolor: index === data.events.length - 1
                  ? "primary.main" : "success.main", color: "primary.contrastText", display: "grid", placeItems: "center",
                  fontSize: 14, fontWeight: 900, zIndex: 1 }}>{index + 1}</Box>
                <Box>
                  <Typography sx={{ fontWeight: 800 }}>{event.label}</Typography>
                  <Typography variant="body2" color="text.secondary">
                    {new Date(event.occurred_at).toLocaleString("pt-BR", { hour: "2-digit", minute: "2-digit" })}
                  </Typography>
                </Box>
              </Box>)}
            </Stack>}
        </Box>
        <Button onClick={() => void end()} sx={{ alignSelf: "flex-start" }}>Encerrar acompanhamento neste aparelho</Button>
      </Stack>}
    </Box>
  </Box>;
}

function statusColor(status: PublicOrderStatus) {
  if (status === "ready" || status === "delivered") return "success.main";
  if (status === "preparing") return "warning.main";
  if (status === "cancelled") return "error.main";
  return "info.main";
}
