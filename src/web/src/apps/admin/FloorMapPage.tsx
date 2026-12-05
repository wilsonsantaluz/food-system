// Mapa de mesas do console: visão de consulta do salão em tempo real. A situação de cada mesa
// vem do SalonBoard; o valor em aberto é cruzado com as comandas ativas quando o perfil tem
// acesso a pedidos. Nenhuma operação de salão é feita aqui.
import { useEffect, useMemo, useState } from "react";
import type { ReactElement, ReactNode } from "react";
import {
  Alert, Box, Button, Chip, Drawer, FormControlLabel, IconButton, Skeleton, Stack, Switch,
  Tab, Tabs, Tooltip, Typography,
} from "@mui/material";
import { alpha, useTheme } from "@mui/material/styles";
import CheckCircleRounded from "@mui/icons-material/CheckCircleRounded";
import CloseRounded from "@mui/icons-material/CloseRounded";
import FullscreenRounded from "@mui/icons-material/FullscreenRounded";
import FullscreenExitRounded from "@mui/icons-material/FullscreenExitRounded";
import NotificationsActiveRounded from "@mui/icons-material/NotificationsActiveRounded";
import PeopleAltRounded from "@mui/icons-material/PeopleAltRounded";
import ReceiptLongRounded from "@mui/icons-material/ReceiptLongRounded";
import RefreshRounded from "@mui/icons-material/RefreshRounded";
import RestaurantRounded from "@mui/icons-material/RestaurantRounded";
import TableRestaurantRounded from "@mui/icons-material/TableRestaurantRounded";
import ViewCompactRounded from "@mui/icons-material/ViewCompactRounded";
import ViewComfyRounded from "@mui/icons-material/ViewComfyRounded";
import WarningAmberRounded from "@mui/icons-material/WarningAmberRounded";
import { useNavigate } from "react-router-dom";
import { useQuery } from "@tanstack/react-query";
import { apiBaseUrl, formatCents } from "../../shared/api/client";
import { createOrdersApi } from "../../features/orders/api";
import type { Order, SalonTable } from "../../features/orders/api";
import { adminApi } from "./adminApi";
import {
  EmptyState, LoadingState, PageHeader, SearchInput,
} from "../../shared/components/admin/primitives";
import { salonStatePalettes } from "../../shared/theme/tokens";
import type { SalonStateKey } from "../../shared/theme/tokens";
import { useOperationsAuth } from "../operations/AuthContext";
import { SalonTableCard, tableStatus } from "./SalonTableCard";
import {
  channelLabel, formatElapsed, groupTablesByRoom, indexOrdersById, orderValueCents,
} from "./salon";

type StateFilter = SalonStateKey | "";

const stateIcon = (key: SalonStateKey, size = 18): ReactNode => {
  switch (key) {
    case "free": return <TableRestaurantRounded sx={{ fontSize: size }} />;
    case "occupied": return <PeopleAltRounded sx={{ fontSize: size }} />;
    case "ready": return <CheckCircleRounded sx={{ fontSize: size }} />;
    case "call": return <NotificationsActiveRounded sx={{ fontSize: size }} />;
    case "bill": return <ReceiptLongRounded sx={{ fontSize: size }} />;
    default: return <WarningAmberRounded sx={{ fontSize: size }} />;
  }
};

/** Indicador compacto e clicável: filtra o mapa pela situação correspondente. */
function MetricTile({ stateKey, label, value, active, tooltip, onClick }: {
  stateKey: SalonStateKey; label: string; value: number; active: boolean;
  tooltip: string; onClick: () => void;
}) {
  const theme = useTheme();
  const colors = salonStatePalettes[theme.palette.mode][stateKey];
  return <Tooltip title={tooltip}>
    <Box component="button" type="button" onClick={onClick} aria-pressed={active}
      aria-label={`${label}: ${value}`}
      sx={{
        display: "flex", alignItems: "center", gap: 1, px: 1.25, height: 68, minWidth: 0,
        font: "inherit", textAlign: "left", cursor: "pointer", borderRadius: 1.5,
        border: 1, borderColor: active ? alpha(colors.accent, 0.55) : "divider",
        backgroundColor: active ? alpha(colors.accent, theme.palette.mode === "light"
          ? 0.10 : 0.16) : "background.paper",
        color: "inherit", transition: "border-color .15s ease, box-shadow .15s ease",
        "&:hover": { borderColor: alpha(colors.accent, 0.55),
          boxShadow: "0 4px 12px rgba(0, 0, 0, 0.07)" },
        "&:focus-visible": { outline: `2px solid ${colors.accent}`, outlineOffset: 2 },
      }}>
      <Box sx={{ width: 34, height: 34, flex: "none", borderRadius: 1, display: "grid",
        placeItems: "center", color: colors.accent, backgroundColor: alpha(colors.accent, 0.14) }}>
        {stateIcon(stateKey, 19)}
      </Box>
      <Box sx={{ minWidth: 0, flex: 1 }}>
        <Typography sx={{ fontSize: 20, fontWeight: 600, lineHeight: 1.1, color: "text.primary" }}>
          {value}
        </Typography>
        {/* Rótulo completo em até duas linhas: em 1366 px não sobra largura para uma linha só. */}
        <Typography sx={{ fontSize: 10.5, color: "text.secondary", lineHeight: 1.15,
          display: "-webkit-box", WebkitLineClamp: 2, WebkitBoxOrient: "vertical",
          overflow: "hidden" }}>
          {label}
        </Typography>
      </Box>
    </Box>
  </Tooltip>;
}

/** Detalhamento da mesa em painel lateral; usa somente os dados já carregados pelo quadro. */
function TableDetails({ table, capacity, order, loadingOrder, now, canOrders, onClose }:
{ table: SalonTable; capacity: number | null; order: Order | null; loadingOrder: boolean;
  now: number; canOrders: boolean; onClose: () => void; }) {
  const navigate = useNavigate();
  const theme = useTheme();
  const status = tableStatus(table);
  const occupied = Boolean(table.order_id);
  const elapsed = formatElapsed(table.opened_at, now);
  const items = (order?.items ?? []).filter(item => item.status !== "cancelled");
  const colors = salonStatePalettes[theme.palette.mode];
  const facts: { label: string; value: string }[] = occupied ? [
    { label: "Tempo de atendimento", value: elapsed === "—" ? "—" : elapsed },
    { label: "Valor em aberto", value: order ? formatCents(order.total_cents) : "—" },
    { label: "Garçom", value: table.opened_by_name ?? "Não informado" },
    { label: "Clientes", value: table.people ? String(table.people) : "—" },
    { label: "Comanda", value: table.order_number ? `#${table.order_number}` : "—" },
    { label: "Canal", value: channelLabel(table.channel) },
  ] : [
    { label: "Ambiente", value: table.room_name },
    { label: "Lugares", value: capacity ? String(capacity) : "—" },
  ];
  const events = [
    table.service_pending_count > 0 && { key: "call" as const,
      text: `${table.service_pending_count} chamado(s) de garçom` },
    table.ready_count > 0 && { key: "ready" as const,
      text: `${table.ready_count} pedido(s) pronto(s)` },
    table.bill_requested && { key: "bill" as const, text: "Conta solicitada" },
    table.commercial_pending_count > 0 && { key: "pending" as const,
      text: `${table.commercial_pending_count} pendência(s) comercial(is)` },
  ].filter(Boolean) as { key: SalonStateKey; text: string }[];

  return <Box sx={{ display: "flex", flexDirection: "column", height: "100%" }}>
    <Stack direction="row" alignItems="flex-start" justifyContent="space-between"
      sx={{ px: 2.5, pt: 2, pb: 1.5 }}>
      <Box sx={{ minWidth: 0 }}>
        <Typography component="h2" sx={{ fontSize: 22, fontWeight: 600, lineHeight: 1.2 }}>
          Mesa {table.identification}
        </Typography>
        <Typography sx={{ fontSize: 12.5, color: "text.secondary", mt: 0.25 }}>
          {table.room_name}{capacity ? ` · ${capacity} lugares` : ""}
        </Typography>
      </Box>
      <IconButton size="small" onClick={onClose} aria-label="Fechar detalhes">
        <CloseRounded fontSize="small" />
      </IconButton>
    </Stack>

    <Box sx={{ px: 2.5, pb: 1.5 }}>
      <Box sx={{ display: "inline-flex", alignItems: "center", gap: 0.75, px: 1.25,
        height: 30, borderRadius: 1, color: colors[status.key].accent,
        backgroundColor: colors[status.key].background, fontSize: 12.5, fontWeight: 600 }}>
        {stateIcon(status.key, 16)}
        {status.label}
      </Box>
    </Box>

    {events.length > 0 && <Stack direction="row" flexWrap="wrap" useFlexGap spacing={0.75}
      sx={{ px: 2.5, pb: 1.5 }}>
      {events.map(event => <Chip key={event.key} size="small" icon={
        stateIcon(event.key, 15) as ReactElement} label={event.text}
        sx={{ fontSize: 11.5, color: colors[event.key].accent,
          backgroundColor: colors[event.key].background, border: 0,
          "& .MuiChip-icon": { color: colors[event.key].accent } }} />)}
    </Stack>}

    <Box sx={{ px: 2.5, display: "grid", gap: 1.25, gridTemplateColumns: "repeat(2, minmax(0,1fr))",
      pb: 2 }}>
      {facts.map(fact => <Box key={fact.label}>
        <Typography sx={{ fontSize: 11, textTransform: "uppercase", letterSpacing: "0.04em",
          color: "text.secondary", fontWeight: 600 }}>{fact.label}</Typography>
        <Typography sx={{ fontSize: 14.5, fontWeight: 500, mt: 0.25 }} noWrap>
          {fact.value}
        </Typography>
      </Box>)}
    </Box>

    <Box sx={{ borderTop: 1, borderColor: "divider", flex: 1, minHeight: 0,
      overflowY: "auto", px: 2.5, py: 2 }}>
      <Typography sx={{ fontSize: 12.5, fontWeight: 600, textTransform: "uppercase",
        letterSpacing: "0.04em", color: "text.secondary", mb: 1 }}>
        Consumo da mesa
      </Typography>
      {!occupied
        ? <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
            Mesa livre, sem consumo em aberto.
          </Typography>
        : !canOrders
          ? <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
              O consumo detalhado exige permissão de pedidos.
            </Typography>
          : items.length === 0
            ? <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
                {loadingOrder ? "Carregando consumo…" : "Nenhum item lançado nesta comanda."}
              </Typography>
            : <Stack spacing={1}>
                {items.map(item => <Stack key={item.id} direction="row" spacing={1}
                  alignItems="flex-start" justifyContent="space-between">
                  <Typography sx={{ fontSize: 13, minWidth: 0 }}>
                    <Box component="span" sx={{ color: "text.secondary", mr: 0.75 }}>
                      {item.quantity}×
                    </Box>
                    {item.description}
                  </Typography>
                  <Typography sx={{ fontSize: 13, fontWeight: 500, whiteSpace: "nowrap" }}>
                    {formatCents(item.total_cents)}
                  </Typography>
                </Stack>)}
              </Stack>}
    </Box>

    {occupied && <Box sx={{ borderTop: 1, borderColor: "divider", px: 2.5, py: 2 }}>
      <Stack direction="row" justifyContent="space-between" sx={{ mb: 1.5 }}>
        <Typography sx={{ fontSize: 13.5, fontWeight: 600 }}>Total</Typography>
        <Typography sx={{ fontSize: 16, fontWeight: 700 }}>
          {order ? formatCents(order.total_cents) : "—"}
        </Typography>
      </Stack>
      <Button fullWidth variant="contained" startIcon={<RestaurantRounded />}
        onClick={() => navigate("/admin/salao/atendimentos")}>
        Consultar atendimento
      </Button>
    </Box>}
  </Box>;
}

export function FloorMapPage() {
  const auth = useOperationsAuth();
  const token = auth.token;
  const establishmentId = auth.establishmentId;
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("floor.read");
  const canOrders = permissions.includes("orders.read");
  const theme = useTheme();

  const baseUrl = apiBaseUrl(import.meta.env.VITE_API_BASE_URL);
  const ordersApi = useMemo(() => createOrdersApi(window.fetch.bind(window), baseUrl), [baseUrl]);

  const [roomFilter, setRoomFilter] = useState("");
  const [stateFilter, setStateFilter] = useState<StateFilter>("");
  const [search, setSearch] = useState("");
  const [autoRefresh, setAutoRefresh] = useState(false);
  const [monitor, setMonitor] = useState(false);
  const [compact, setCompact] = useState(false);
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [selectedSnapshot, setSelectedSnapshot] = useState<SalonTable | null>(null);
  const [now, setNow] = useState(() => Date.now());

  useEffect(() => {
    const timer = window.setInterval(() => setNow(Date.now()), 30_000);
    return () => window.clearInterval(timer);
  }, []);

  const live = autoRefresh || monitor;

  const board = useQuery({
    queryKey: ["admin-salon-board", establishmentId],
    queryFn: () => ordersApi.salonBoard(token!, establishmentId),
    enabled: canRead && Boolean(token) && Boolean(establishmentId),
    refetchInterval: live ? 15_000 : false,
  });

  const rooms = useQuery({
    queryKey: ["admin-ref", "establishment", establishmentId, "rooms"],
    queryFn: () => adminApi.lookup(token!, "establishment", establishmentId, "rooms"),
    enabled: canRead && Boolean(token) && Boolean(establishmentId),
    staleTime: 60_000,
  });

  // Capacidade cadastrada de cada mesa: reaproveita o cadastro de mesas (sem novo endpoint).
  const tableRecords = useQuery({
    queryKey: ["admin-ref", "establishment", establishmentId, "tables"],
    queryFn: () => adminApi.lookup(token!, "establishment", establishmentId, "tables"),
    enabled: canRead && Boolean(token) && Boolean(establishmentId),
    staleTime: 60_000,
  });

  const openOrders = useQuery({
    queryKey: ["admin-salon-open-orders", establishmentId],
    queryFn: () => ordersApi.list(token!, establishmentId, { status: "active", limit: 500 }),
    enabled: canRead && canOrders && Boolean(token) && Boolean(establishmentId),
    refetchInterval: live ? 15_000 : false,
  });

  const tables = board.data?.data ?? [];
  const ordersById = useMemo(
    () => indexOrdersById(openOrders.data?.data ?? []), [openOrders.data]);
  const capacityById = useMemo(() => {
    const map = new Map<string, number | null>();
    for (const row of tableRecords.data ?? []) {
      const capacity = Number(row.capacity);
      map.set(row.id, Number.isFinite(capacity) && capacity > 0 ? capacity : null);
    }
    return map;
  }, [tableRecords.data]);

  const counts = useMemo(() => ({
    total: tables.length,
    free: tables.filter(table => !table.order_id).length,
    occupied: tables.filter(table => Boolean(table.order_id)).length,
    ready: tables.filter(table => table.ready_count > 0).length,
    call: tables.filter(table => table.service_pending_count > 0).length,
    bill: tables.filter(table => table.bill_requested).length,
    pending: tables.filter(table => table.commercial_pending_count > 0).length,
  }), [tables]);

  const roomGroups = useMemo(() => groupTablesByRoom(tables), [tables]);

  const roomOptions = useMemo(() => {
    const names = new Map<string, string>();
    for (const row of rooms.data ?? []) names.set(row.id, String(row.name ?? row.id));
    for (const group of roomGroups) if (!names.has(group.roomId)) names.set(group.roomId, group.roomName);
    return [...names.entries()].map(([value, label]) => ({ value, label,
      count: roomGroups.find(group => group.roomId === value)?.tables.length ?? 0 }));
  }, [rooms.data, roomGroups]);

  const matchesState = (table: SalonTable): boolean => {
    switch (stateFilter) {
      case "free": return !table.order_id;
      case "occupied": return Boolean(table.order_id);
      case "ready": return table.ready_count > 0;
      case "call": return table.service_pending_count > 0;
      case "bill": return table.bill_requested;
      case "pending": return table.commercial_pending_count > 0;
      default: return true;
    }
  };

  const term = search.trim().toLocaleLowerCase("pt-BR");
  const visible = tables.filter(table =>
    (roomFilter ? table.room_id === roomFilter : true)
    && matchesState(table)
    && (!term || table.identification.toLocaleLowerCase("pt-BR").includes(term)));
  const visibleGroups = groupTablesByRoom(visible);

  const selected = tables.find(table => table.table_id === selectedId)
    ?? (selectedSnapshot?.table_id === selectedId ? selectedSnapshot : null);
  const selectedOrder = selected?.order_id ? ordersById.get(selected.order_id) ?? null : null;
  // A listagem de comandas ativas não traz itens: o detalhamento lê a comanda selecionada.
  const orderDetail = useQuery({
    queryKey: ["admin-order-detail", establishmentId, selected?.order_id],
    queryFn: () => ordersApi.read(token!, establishmentId, selected!.order_id!),
    enabled: canOrders && Boolean(selected?.order_id) && Boolean(token) && Boolean(establishmentId),
    refetchInterval: live ? 15_000 : false,
  });

  function refresh() {
    void board.refetch();
    if (canOrders) void openOrders.refetch();
  }

  function openTable(table: SalonTable) {
    setSelectedId(table.table_id);
    setSelectedSnapshot(table);
  }

  if (!canRead) {
    return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
      <PageHeader title="Mapa de mesas"
        description="Visão por ambiente com a situação de cada mesa e o valor em aberto." />
      <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2,
        backgroundColor: "background.paper" }}>
        <EmptyState title="Acesso restrito ao salão"
          description="Seu perfil não possui a permissão floor.read. Peça ao administrador para liberar o módulo de salão." />
      </Box>
    </Box>;
  }

  const updatedAt = board.dataUpdatedAt
    ? new Date(board.dataUpdatedAt).toLocaleTimeString("pt-BR",
      { hour: "2-digit", minute: "2-digit", second: "2-digit" }) : "—";

  const metrics = <Box sx={{ display: "grid", gap: 1.25,
    gridTemplateColumns: { xs: "repeat(2,minmax(0,1fr))", sm: "repeat(3,minmax(0,1fr))",
      lg: "repeat(6,minmax(0,1fr))" } }}>
    <MetricTile stateKey="free" label="Mesas livres" value={counts.free}
      active={stateFilter === "free"} tooltip="Mostrar somente mesas livres"
      onClick={() => setStateFilter(current => current === "free" ? "" : "free")} />
    <MetricTile stateKey="occupied" label="Mesas ocupadas" value={counts.occupied}
      active={stateFilter === "occupied"} tooltip="Mostrar somente mesas ocupadas"
      onClick={() => setStateFilter(current => current === "occupied" ? "" : "occupied")} />
    <MetricTile stateKey="ready" label="Itens prontos" value={counts.ready}
      active={stateFilter === "ready"} tooltip="Mesas com pedidos prontos para servir"
      onClick={() => setStateFilter(current => current === "ready" ? "" : "ready")} />
    <MetricTile stateKey="call" label="Chamados de garçom" value={counts.call}
      active={stateFilter === "call"} tooltip="Mesas aguardando atendimento"
      onClick={() => setStateFilter(current => current === "call" ? "" : "call")} />
    <MetricTile stateKey="bill" label="Contas pedidas" value={counts.bill}
      active={stateFilter === "bill"} tooltip="Mesas com conta solicitada"
      onClick={() => setStateFilter(current => current === "bill" ? "" : "bill")} />
    <MetricTile stateKey="pending" label="Pendências comerciais" value={counts.pending}
      active={stateFilter === "pending"} tooltip="Mesas com pendências comerciais"
      onClick={() => setStateFilter(current => current === "pending" ? "" : "pending")} />
  </Box>;

  const filters = <Stack spacing={1.25}>
    {/* Ambientes em abas: o ambiente escolhido ocupa a tela sem rolagem vertical longa. */}
    <Tabs value={roomFilter} onChange={(_event, value: string) => setRoomFilter(value)}
      variant="scrollable" scrollButtons="auto" aria-label="Ambientes do salão"
      sx={{ minHeight: 38, borderBottom: 1, borderColor: "divider",
        "& .MuiTabs-indicator": { height: 2, borderRadius: 2 },
        "& .MuiTab-root": { minHeight: 38, minWidth: 0, px: 1.75, py: 0.5,
          fontSize: 13, fontWeight: 500, textTransform: "none" },
        "& .Mui-selected": { fontWeight: 600 } }}>
      <Tab value="" label={`Todos (${counts.total})`} />
      {roomOptions.filter(room => room.count > 0).map(room =>
        <Tab key={room.value} value={room.value} label={`${room.label} (${room.count})`} />)}
    </Tabs>
    <Box sx={{ display: "flex", flexWrap: "wrap", gap: 1, alignItems: "center" }}>
      <Box sx={{ minWidth: 210, maxWidth: 280, flex: { xs: 1, sm: "0 1 260px" } }}>
        <SearchInput value={search} onChange={setSearch} label="Buscar mesa"
          placeholder="Buscar mesa…" />
      </Box>
      <Box sx={{ flex: 1 }} />
      {stateFilter && <Chip size="small" label={stateFilterLabel(stateFilter)}
        onDelete={() => setStateFilter("")} sx={{ fontSize: 11.5 }} />}
    </Box>
  </Stack>;

  const grid = <Stack spacing={2.25}>
    {visibleGroups.length === 0
      ? <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2,
        backgroundColor: "background.paper" }}>
        <EmptyState title="Nenhuma mesa com os filtros atuais"
          description="Ajuste o ambiente, a situação ou a busca para ver outras mesas." />
      </Box>
      : visibleGroups.map(group => <Box component="section" key={group.roomId}
        aria-label={`Ambiente ${group.roomName}`}>
        {/* Com um ambiente selecionado na aba o título é redundante; em "Todos" ele agrupa. */}
        {!roomFilter && <Stack direction="row" alignItems="baseline" spacing={1} sx={{ mb: 1.25 }}>
          <Typography sx={{ fontSize: 15, fontWeight: 600 }}>{group.roomName}</Typography>
          <Typography sx={{ fontSize: 12, color: "text.secondary" }}>
            {group.tables.length} {group.tables.length === 1 ? "mesa" : "mesas"}
          </Typography>
        </Stack>}
        <Box sx={{ display: "grid", gap: 1.5, gridTemplateColumns: compact
          ? "repeat(auto-fill, minmax(140px, 1fr))"
          : "repeat(auto-fill, minmax(158px, 1fr))" }}>
          {group.tables.map(table => <SalonTableCard key={table.table_id} table={table}
            capacity={capacityById.get(table.table_id) ?? null}
            valueCents={orderValueCents(table.order_id, ordersById)} now={now}
            compact={compact}
            onOpen={openTable} />)}
        </Box>
      </Box>)}
  </Stack>;

  const body = <Stack spacing={2}>
    {metrics}
    {filters}
    {board.error && <Alert severity="warning" action={<Button color="inherit" size="small"
      onClick={refresh}>Tentar de novo</Button>}>
      Não foi possível atualizar o quadro do salão. A última leitura permanece visível.
    </Alert>}
    {board.isLoading && !board.data
      ? <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2,
        backgroundColor: "background.paper" }}>
        <LoadingState label="Carregando mapa de mesas" rows={6} />
      </Box>
      : grid}
  </Stack>;

  const drawer = <Drawer anchor="right" open={selected !== null}
    onClose={() => { setSelectedId(null); setSelectedSnapshot(null); }}
    slotProps={{ paper: { sx: { width: { xs: "100%", sm: 400 }, maxWidth: "100%",
      backgroundColor: "background.paper", backgroundImage: "none" } } }}>
    {selected && <TableDetails table={selected}
      capacity={capacityById.get(selected.table_id) ?? null}
      order={orderDetail.data ?? selectedOrder} loadingOrder={canOrders && orderDetail.isLoading}
      now={now} canOrders={canOrders}
      onClose={() => { setSelectedId(null); setSelectedSnapshot(null); }} />}
  </Drawer>;

  const densityToggle = <Tooltip title={compact ? "Conforto: mesas maiores" : "Compacto: mais mesas por tela"}>
    <IconButton size="small" onClick={() => setCompact(current => !current)}
      aria-label={compact ? "Usar densidade confortável" : "Usar densidade compacta"}>
      {compact ? <ViewComfyRounded fontSize="small" /> : <ViewCompactRounded fontSize="small" />}
    </IconButton>
  </Tooltip>;

  if (monitor) {
    return <Box role="dialog" aria-label="Modo monitoramento do salão"
      sx={{ position: "fixed", inset: 0, zIndex: theme.zIndex.drawer,
      backgroundColor: "background.default", display: "flex", flexDirection: "column" }}>
      <Stack direction="row" spacing={1.5} alignItems="center"
        sx={{ px: 2.5, py: 1.25, borderBottom: 1, borderColor: "divider",
          backgroundColor: "background.paper" }}>
        <Typography sx={{ fontSize: 17, fontWeight: 600 }}>Mapa de mesas</Typography>
        <Typography sx={{ fontSize: 12, color: "text.secondary" }}>
          Atualizado às {updatedAt}{live ? " · atualização a cada 15 s" : ""}
        </Typography>
        <Box sx={{ flex: 1 }} />
        {densityToggle}
        <Tooltip title="Sair do modo monitoramento">
          <Button variant="outlined" size="small" startIcon={<FullscreenExitRounded />}
            onClick={() => setMonitor(false)}>Sair</Button>
        </Tooltip>
      </Stack>
      <Box sx={{ flex: 1, minHeight: 0, overflowY: "auto", p: { xs: 2, md: 2.5 } }}>
        {body}
      </Box>
      {drawer}
    </Box>;
  }

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Mapa de mesas"
      description="Situação das mesas por ambiente, com o valor em aberto da comanda. Tela somente de consulta: os pedidos são operados no PDV."
      actions={<>
        <Stack direction="row" alignItems="center" spacing={0.5}>
          {densityToggle}
          {board.isFetching && <Skeleton variant="circular" width={14} height={14} />}
          <Typography sx={{ fontSize: 11.5, color: "text.secondary", mr: 1 }}>
            {board.error && board.data ? "Falha na atualização" : `Atualizado às ${updatedAt}`}
          </Typography>
        </Stack>
        <FormControlLabel control={<Switch size="small" checked={autoRefresh}
          onChange={event => setAutoRefresh(event.target.checked)} />}
          label={<Typography sx={{ fontSize: 13.5 }}>Atualizar a cada 15 s</Typography>} />
        <Button variant="outlined" size="small" startIcon={<RefreshRounded />}
          onClick={refresh} disabled={board.isFetching}>Atualizar</Button>
        <Tooltip title="Modo monitoramento em tela cheia">
          <Button variant="outlined" size="small" startIcon={<FullscreenRounded />}
            onClick={() => { setMonitor(true); setAutoRefresh(true); }}>
            Monitorar
          </Button>
        </Tooltip>
      </>} />

    <Box sx={{ flex: 1, minHeight: 0, overflowY: "auto", pr: 0.5 }}>{body}</Box>
    {drawer}
  </Box>;
}

function stateFilterLabel(state: Exclude<StateFilter, "">): string {
  switch (state) {
    case "free": return "Mesas livres";
    case "occupied": return "Mesas ocupadas";
    case "ready": return "Itens prontos";
    case "call": return "Chamados";
    case "bill": return "Contas pedidas";
    default: return "Pendências";
  }
}
