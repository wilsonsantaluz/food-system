import { AccessTime, Campaign, History, LocalFireDepartment, NotificationsActive, NotificationsOff, Refresh,
  WarningAmber } from "@mui/icons-material";
import { Alert, Box, Button, Chip, Dialog, DialogActions, DialogContent, DialogTitle, IconButton,
  Paper, Stack, TextField, ToggleButton, ToggleButtonGroup, Typography, useMediaQuery } from "@mui/material";
import { useTheme } from "@mui/material/styles";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useEffect, useMemo, useRef, useState } from "react";
import { ApiError, apiBaseUrl } from "../../../shared/api/client";
import { createProductionApi } from "../../../features/production/api";
import type { ProductionApi, ProductionEvent, ProductionItem, ProductionSector, ProductionStatus } from "../../../features/production/api";
import { useOnlineStatus } from "../../../shared/hooks/useOnlineStatus";
import type { Theme } from "../../../shared/theme/preference";
import { useOperationsAuth } from "../AuthContext";
import { OperationsShell } from "../OperationsShell";
import { StateView } from "../components/StateView";
import { StatusBadge } from "../components/StatusBadge";
import type { OperationalModule } from "../moduleAccess";

const columns: { status: ProductionStatus; label: string }[] = [
  { status: "waiting", label: "Aguardando" },
  { status: "preparing", label: "Em preparação" },
  { status: "ready", label: "Prontos" },
];

const eventLabel: Record<string, string> = {
  created: "Registrado", started: "Preparo iniciado", ready: "Pronto", delivered: "Entregue",
  cancel_requested: "Cancelamento solicitado", cancel_authorized: "Cancelamento autorizado",
  cancel_denied: "Cancelamento negado", commercial_cancelled: "Cancelamento comercial",
};

function clock(value: string | null): string {
  if (!value) return "—";
  return new Date(value).toLocaleTimeString("pt-BR", { hour: "2-digit", minute: "2-digit" });
}

function elapsedText(seconds: number): string {
  if (seconds < 3600) return `${Math.floor(seconds / 60)} min`;
  return `${Math.floor(seconds / 3600)}h ${Math.floor((seconds % 3600) / 60)}min`;
}

function secondsSince(value: string | null, now: number): number {
  if (!value) return 0;
  const parsed = Date.parse(value);
  return Number.isNaN(parsed) ? 0 : Math.max(0, Math.floor((now - parsed) / 1000));
}

export function KdsPage({ module, theme, onToggleTheme }: {
  module: OperationalModule; theme: Theme; onToggleTheme: () => void;
}) {
  const auth = useOperationsAuth();
  const muiTheme = useTheme();
  const mobile = useMediaQuery(muiTheme.breakpoints.down("md"));
  const online = useOnlineStatus();
  const token = auth.token ?? "";
  const establishmentId = auth.establishmentId;
  const permissions = auth.contexts?.permissions ?? [];
  const can = (permission: string) => permissions.includes(permission);
  const baseUrl = apiBaseUrl(import.meta.env.VITE_API_BASE_URL);
  const api = useMemo(() => createProductionApi(window.fetch.bind(window), baseUrl), [baseUrl]);
  const queryClient = useQueryClient();
  const [sector, setSector] = useState("");
  const [mode, setMode] = useState<"interactive" | "display">("interactive");
  const [mobileColumn, setMobileColumn] = useState<ProductionStatus>("waiting");
  const [now, setNow] = useState(Date.now());
  const [audio, setAudio] = useState(false);
  const [dialog, setDialog] = useState<{ item: ProductionItem; kind: "cancel" | "deliver" } | null>(null);
  const [history, setHistory] = useState<ProductionItem | null>(null);
  const [error, setError] = useState("");

  useEffect(() => {
    const timer = window.setInterval(() => setNow(Date.now()), 10_000);
    return () => window.clearInterval(timer);
  }, []);

  const board = useQuery({
    queryKey: ["kds-board", establishmentId, sector],
    queryFn: () => api.board(token, establishmentId, { sectorId: sector || undefined, status: "active", limit: 500 }),
    enabled: Boolean(token && establishmentId && can("production.read")),
    refetchInterval: 4_000,
    refetchIntervalInBackground: false,
    retry: (count, failure) => failure instanceof ApiError && failure.status === 0 && count < 3,
    retryDelay: attempt => Math.min(1_000 * 2 ** attempt, 10_000),
  });
  const sectors = useQuery({
    queryKey: ["kds-sectors", establishmentId],
    queryFn: () => api.sectors(token, establishmentId),
    enabled: Boolean(token && establishmentId && can("production_sectors.read")),
    staleTime: 60_000,
  });

  const items = board.data ?? [];
  const sectorOptions: ProductionSector[] = sectors.data ?? [];
  const visibleItems = sector === "unassigned" ? items.filter(item => item.sector_missing) : items;
  const grouped = useMemo(() => {
    const result: Record<ProductionStatus, ProductionItem[]> = { waiting: [], preparing: [], ready: [], delivered: [], cancelled: [] };
    for (const item of visibleItems) result[item.status].push(item);
    return result;
  }, [visibleItems]);
  const waitingIds = items.filter(item => item.status === "waiting").map(item => item.id).sort().join("|");
  const previousWaiting = useRef("");
  const audioContext = useRef<AudioContext | null>(null);
  useEffect(() => {
    if (previousWaiting.current === "") { previousWaiting.current = waitingIds; return; }
    if (audio && waitingIds !== previousWaiting.current && waitingIds.split("|").filter(Boolean).length >
      previousWaiting.current.split("|").filter(Boolean).length) {
      try {
        const context = audioContext.current ?? new AudioContext();
        audioContext.current = context;
        const oscillator = context.createOscillator();
        const gain = context.createGain();
        oscillator.frequency.value = 880;
        gain.gain.value = 0.08;
        oscillator.connect(gain); gain.connect(context.destination);
        oscillator.start(); oscillator.stop(context.currentTime + 0.18);
      } catch { /* áudio opcional */ }
    }
    previousWaiting.current = waitingIds;
  }, [waitingIds, audio]);

  const mutate = useMutation({
    mutationFn: async (action: () => Promise<ProductionItem>) => action(),
    onSuccess: () => { setDialog(null); setError(""); void queryClient.invalidateQueries({ queryKey: ["kds-board"] }); },
    onError: (failure: unknown) => {
      setError(failure instanceof ApiError ? failure.message : "Não foi possível atualizar a produção.");
      void queryClient.invalidateQueries({ queryKey: ["kds-board"] });
    },
  });
  const run = (action: () => Promise<ProductionItem>) => mutate.mutate(action);
  const refresh = () => { setError(""); void board.refetch(); };

  if (!token || !establishmentId) return <StateView state="error" title="Estabelecimento indisponível" />;
  if (!can("production.read")) return <StateView state="empty" title="Sem acesso à produção">
    Seu perfil não tem permissão para visualizar o KDS.
  </StateView>;

  const columnsToShow = mobile ? columns.filter(column => column.status === mobileColumn) : columns;
  const stale = board.dataUpdatedAt > 0 && Date.now() - board.dataUpdatedAt > 15_000;
  return <OperationsShell module={module} theme={theme} onToggleTheme={onToggleTheme}
    headerExtra={<Chip size="small" icon={stale ? <WarningAmber /> : <AccessTime />}
      color={stale ? "warning" : "default"} label={stale ? "Leitura desatualizada" : "Atualização a cada 4s"} />}>
    <Stack spacing={2}>
      <Stack direction={{ xs: "column", lg: "row" }} gap={1} alignItems={{ lg: "center" }}>
        <Box sx={{ flex: 1 }}>
          <Typography variant="h1" sx={{ fontSize: { xs: 24, sm: 30 }, m: 0 }}>Produção</Typography>
          <Typography color="text.secondary">Acompanhamento por estação, sem valores financeiros.</Typography>
        </Box>
        <ToggleButtonGroup exclusive value={mode} size="small"
          onChange={(_, value: "interactive" | "display") => { if (value) setMode(value); }}
          aria-label="Modo do KDS">
          <ToggleButton value="interactive">Interativo</ToggleButton>
          <ToggleButton value="display">Visualização</ToggleButton>
        </ToggleButtonGroup>
        <Button startIcon={audio ? <NotificationsActive /> : <NotificationsOff />} onClick={() => setAudio(value => !value)}
          variant={audio ? "contained" : "outlined"} sx={{ minHeight: 48 }}>
          {audio ? "Som ativo" : "Ativar som"}
        </Button>
        <IconButton aria-label="Atualizar produção" onClick={refresh} disabled={board.isFetching}>
          <Refresh />
        </IconButton>
      </Stack>
      {error && <Alert severity="error" role="alert" onClose={() => setError("")}>{error}</Alert>}
      {!online && <Alert severity="warning">Sem conexão. A última leitura permanece visível e será atualizada ao reconectar.</Alert>}
      <Stack direction="row" spacing={1} sx={{ overflowX: "auto", pb: 1 }} role="group" aria-label="Setores">
        <Chip label="Todos os setores" clickable color={sector === "" ? "primary" : "default"}
          onClick={() => setSector("")} />
        {sectorOptions.map(option => <Chip key={option.id} label={option.name} clickable
          color={sector === option.id ? "primary" : "default"} onClick={() => setSector(option.id)} />)}
        {items.some(item => item.sector_missing) && <Chip label="Sem setor" clickable color={sector === "unassigned" ? "warning" : "default"}
          onClick={() => setSector("unassigned")} />}
      </Stack>
      {mobile && <ToggleButtonGroup fullWidth exclusive value={mobileColumn}
        onChange={(_, value: ProductionStatus) => { if (value) setMobileColumn(value); }} aria-label="Coluna do KDS">
        {columns.map(column => <ToggleButton key={column.status} value={column.status}>
          {column.label} ({grouped[column.status].length})
        </ToggleButton>)}
      </ToggleButtonGroup>}
      {board.isPending && <StateView state="loading" title="Carregando produção" />}
      {board.isError && !board.data && <StateView state={board.error instanceof ApiError && board.error.status === 0 ? "offline" : "error"}
        title="Produção indisponível" onRetry={refresh}>{board.error instanceof Error ? board.error.message : ""}</StateView>}
      {board.data && <Box sx={{ display: "grid", gap: 2,
        gridTemplateColumns: { xs: "1fr", md: `repeat(${columnsToShow.length}, minmax(0, 1fr))` } }}>
        {columnsToShow.map(column => <Paper key={column.status} variant="outlined" sx={{ p: 1.5, minWidth: 0 }}>
          <Stack direction="row" alignItems="center" gap={1} sx={{ mb: 1 }}>
            <StatusBadge state={column.status} />
            <Chip size="small" label={grouped[column.status].length} />
          </Stack>
          {grouped[column.status].length === 0
            ? <StateView state="empty" title="Nenhum pedido">
              {column.status === "waiting" ? "Novos pedidos aparecerão aqui." : "Nada nesta etapa."}
            </StateView>
            : <Stack spacing={1.5}>
              {grouped[column.status].map(item => <KdsCard key={item.id} item={item} now={now} mode={mode}
                can={can} busy={mutate.isPending} onStart={() => run(() => api.start(token, establishmentId, item.id, item.version))}
                onReady={() => run(() => api.ready(token, establishmentId, item.id, item.version))}
                onDeliver={() => run(() => api.deliver(token, establishmentId, item.id, item.version,
                  item.quantity - item.delivered_quantity))}
                onPartial={() => setDialog({ item, kind: "deliver" })}
                onRequestCancel={() => setDialog({ item, kind: "cancel" })}
                onAuthorize={() => run(() => api.authorizeCancel(token, establishmentId, item.id, item.version))}
                onDeny={() => run(() => api.denyCancel(token, establishmentId, item.id, item.version, "Negado no KDS"))}
                onHistory={() => setHistory(item)} />)}
            </Stack>}
        </Paper>)}
      </Box>}
    </Stack>
    {dialog && <KdsActionDialog dialog={dialog} busy={mutate.isPending} onClose={() => setDialog(null)}
      onConfirm={(kind, reason, quantity) => run(() => kind === "cancel"
        ? api.requestCancel(token, establishmentId, dialog.item.id, dialog.item.version, reason)
        : api.deliver(token, establishmentId, dialog.item.id, dialog.item.version, quantity))} />}
    {history && <HistoryDialog item={history} api={api} token={token} establishmentId={establishmentId}
      onClose={() => setHistory(null)} />}
  </OperationsShell>;
}

export function KdsCard({ item, now, mode, can, busy, onStart, onReady, onDeliver, onPartial, onRequestCancel,
  onAuthorize, onDeny, onHistory }: {
  item: ProductionItem; now: number; mode: "interactive" | "display";
  can: (permission: string) => boolean; busy: boolean;
  onStart: () => void; onReady: () => void; onDeliver: () => void; onPartial: () => void;
  onRequestCancel: () => void; onAuthorize: () => void; onDeny: () => void; onHistory: () => void;
}) {
  const elapsed = secondsSince(item.sent_at ?? item.opened_at, now);
  const critical = elapsed >= item.critical_minutes * 60;
  const attention = !critical && elapsed >= item.attention_minutes * 60;
  const pendingCancel = item.cancel_request_status === "pending";
  const canStart = can("production.start") && !item.sector_missing && item.status === "waiting";
  const canComplete = can("production.complete") && item.status === "preparing";
  const canDeliver = can("production.delivery.confirm") && item.status === "ready";
  const canRequest = can("production.cancel.request") && !item.paid && !pendingCancel &&
    !item.direct_delivery && item.status !== "delivered";
  return <Paper data-kds-item={item.id} variant="outlined" sx={{ p: 1.5, borderLeft: 5,
    borderLeftColor: critical ? "error.main" : attention ? "warning.main" : "divider" }}>
    <Stack direction="row" justifyContent="space-between" alignItems="flex-start" gap={1}>
      <Box minWidth={0}>
        <Typography sx={{ fontWeight: 900, fontSize: mode === "display" ? 24 : 18 }}>
          #{item.order_number} · {item.table_identification ? `Mesa ${item.table_identification}`
            : item.call_number ? `Senha ${item.call_number}` : "Balcão"}
        </Typography>
        <Typography variant="body2" color="text.secondary">
          {item.sector_name ?? (item.sector_missing ? "Setor não configurado" : "Sem preparo")} ·
          entrada {clock(item.sent_at)} · {elapsedText(elapsed)}
        </Typography>
      </Box>
      <Stack direction="row" gap={0.5} alignItems="center">
        {item.status === "waiting" && elapsed < 60 && <Chip size="small" color="info" label="Novo" />}
        <StatusBadge state={item.status} />
      </Stack>
    </Stack>
    {critical && <Alert severity="error" icon={<LocalFireDepartment />} sx={{ mt: 1 }}>Atrasado — prioridade</Alert>}
    {!critical && attention && <Alert severity="warning" icon={<WarningAmber />} sx={{ mt: 1 }}>Atenção ao tempo</Alert>}
    {item.sector_missing && <Alert severity="warning" sx={{ mt: 1 }} icon={<WarningAmber />}>
      Este produto exige preparo, mas não tem setor configurado. Configure antes de iniciar.
    </Alert>}
    {item.direct_delivery && <Alert severity="info" sx={{ mt: 1 }}>Produto sem preparo: entrega direta.</Alert>}
    <Box sx={{ mt: 1.5 }}>
      <Typography sx={{ fontWeight: 800, fontSize: mode === "display" ? 20 : 16 }}>
        {item.quantity} × {item.description}
      </Typography>
      {item.children.map((child, index) => <Typography key={index} variant="body2" color="text.secondary">
        + {child.quantity} × {child.description}{child.note ? ` · ${child.note}` : ""}
      </Typography>)}
      {item.note && <Alert severity="info" icon={<Campaign />} sx={{ mt: 1 }}>{item.note}</Alert>}
      {item.delivered_quantity > 0 && <Chip size="small" color="info" sx={{ mt: 1 }}
        label={`${item.delivered_quantity}/${item.quantity} entregue`} />}
      {pendingCancel && <Alert severity="warning" sx={{ mt: 1 }} icon={<WarningAmber />}>
        Cancelamento solicitado: {item.cancel_reason ?? "sem motivo"}
        {can("production.cancel.authorize") && mode === "interactive" && <Stack direction="row" gap={1} sx={{ mt: 1 }}>
          <Button size="small" variant="contained" color="error" onClick={onAuthorize} disabled={busy}>Autorizar</Button>
          <Button size="small" onClick={onDeny} disabled={busy}>Negar</Button>
        </Stack>}
      </Alert>}
    </Box>
    {mode === "interactive" && <Stack direction="row" gap={1} flexWrap="wrap" sx={{ mt: 1.5 }}>
      {canStart && <Button size="small" variant="contained" onClick={onStart} disabled={busy}>Iniciar preparo</Button>}
      {canComplete && <Button size="small" variant="contained" onClick={onReady} disabled={busy}>Marcar pronto</Button>}
      {canDeliver && <Button size="small" variant="contained" color="success" onClick={onDeliver} disabled={busy}>
        Entregar</Button>}
      {canDeliver && item.quantity - item.delivered_quantity > 1 && <Button size="small" onClick={onPartial} disabled={busy}>
        Entrega parcial</Button>}
      {canRequest && <Button size="small" color="error" onClick={onRequestCancel} disabled={busy}>Solicitar cancelamento</Button>}
      <Button size="small" startIcon={<History />} onClick={onHistory}>Histórico</Button>
    </Stack>}
  </Paper>;
}

function KdsActionDialog({ dialog, busy, onClose, onConfirm }: {
  dialog: { item: ProductionItem; kind: "cancel" | "deliver" };
  busy: boolean; onClose: () => void;
  onConfirm: (kind: "cancel" | "deliver", reason: string, quantity: number) => void;
}) {
  const [reason, setReason] = useState("");
  const [quantity, setQuantity] = useState(String(dialog.item.quantity - dialog.item.delivered_quantity));
  const isCancel = dialog.kind === "cancel";
  return <Dialog open onClose={onClose} fullWidth maxWidth="sm">
    <DialogTitle>{isCancel ? "Solicitar cancelamento" : "Entrega parcial"} · #{dialog.item.order_number}</DialogTitle>
    <DialogContent dividers>
      <Stack spacing={2}>
        {isCancel ? <TextField label="Motivo obrigatório" value={reason} onChange={event => setReason(event.target.value)}
          multiline minRows={2} inputProps={{ maxLength: 255 }} autoFocus /> :
          <TextField label="Quantidade entregue" type="number" value={quantity}
            onChange={event => setQuantity(event.target.value)} inputProps={{ min: 1, max: dialog.item.quantity - dialog.item.delivered_quantity }} />}
        <Alert severity="info">{isCancel
          ? "A cozinha apenas solicita; o cancelamento comercial só é efetivado por um autorizador."
          : `Saldo a entregar: ${dialog.item.quantity - dialog.item.delivered_quantity}.`}</Alert>
      </Stack>
    </DialogContent>
    <DialogActions>
      <Button onClick={onClose} disabled={busy}>Voltar</Button>
      <Button variant="contained" disabled={busy || (isCancel && reason.trim().length < 3)}
        onClick={() => onConfirm(dialog.kind, reason.trim(), Number(quantity))}>
        {busy ? "Registrando..." : isCancel ? "Solicitar" : "Confirmar entrega"}
      </Button>
    </DialogActions>
  </Dialog>;
}

function HistoryDialog({ item, api, token, establishmentId, onClose }: {
  item: ProductionItem; api: ProductionApi; token: string; establishmentId: string; onClose: () => void;
}) {
  const query = useQuery({
    queryKey: ["kds-history", item.id],
    queryFn: () => api.events(token, establishmentId, item.id),
  });
  return <Dialog open onClose={onClose} fullWidth maxWidth="sm">
    <DialogTitle>Histórico · #{item.order_number}</DialogTitle>
    <DialogContent dividers>
      {query.isPending && <Typography>Carregando...</Typography>}
      {query.isError && <Alert severity="error">Não foi possível carregar o histórico.</Alert>}
      {query.data?.map((event: ProductionEvent) => <Box key={event.id} sx={{ py: 1, borderBottom: 1, borderColor: "divider" }}>
        <Typography sx={{ fontWeight: 700 }}>{eventLabel[event.event_type] ?? event.event_type}</Typography>
        <Typography variant="body2" color="text.secondary">
          {new Date(event.occurred_at).toLocaleString("pt-BR")} · qtd. {event.quantity}
          {event.reason ? ` · ${event.reason}` : ""}
          {event.waste_quantity > 0 ? ` · desperdício ${event.waste_quantity}` : ""}
        </Typography>
      </Box>)}
      {query.data?.length === 0 && <Typography color="text.secondary">Nenhum evento.</Typography>}
    </DialogContent>
    <DialogActions><Button onClick={onClose}>Fechar</Button></DialogActions>
  </Dialog>;
}
