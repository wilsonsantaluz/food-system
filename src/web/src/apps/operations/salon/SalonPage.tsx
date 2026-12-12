import { Add, CheckCircle, LocalDining, NotificationsActive, ReceiptLong, Refresh, TableRestaurant,
  WarningAmber } from "@mui/icons-material";
import { Alert, Box, Button, ButtonBase, Chip, Dialog, DialogContent, DialogTitle, Divider, FormControl,
  IconButton, InputLabel, MenuItem as MuiMenuItem, Paper, Select, Stack, Tab, Tabs, TextField, ToggleButton,
  ToggleButtonGroup, Typography, useMediaQuery } from "@mui/material";
import { useTheme } from "@mui/material/styles";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useMemo, useState } from "react";
import type { ReactNode } from "react";
import { ApiError, apiBaseUrl, formatCents } from "../../../shared/api/client";
import type { MenuItem } from "../../../shared/api/client";
import { createOrdersApi } from "../../../features/orders/api";
import type { Order, OrderItem, SalonTable, TimelineEntry } from "../../../features/orders/api";
import { createProductionApi } from "../../../features/production/api";
import type { ProductionItem } from "../../../features/production/api";
import { createServiceRequestsApi } from "../../../features/serviceRequests/api";
import { createPublicPanelApi } from "../../../features/publicPanel/api";
import { TrackingQrDialog } from "../../../features/publicPanel/TrackingQrDialog";
import type { ServiceRequest } from "../../../features/serviceRequests/api";
import { useOperationsAuth } from "../AuthContext";
import { OperationsShell } from "../OperationsShell";
import type { OperationalModule } from "../moduleAccess";
import { StateView } from "../components/StateView";
import { ProductGrid } from "../pdv/ProductGrid";
import { ProductOptionsDialog } from "../pdv/ProductOptionsDialog";

const fmtTime = (value: string | null) => value ? new Date(value).toLocaleTimeString("pt-BR", {
  hour: "2-digit", minute: "2-digit",
}) : "—";
const elapsed = (value: string | null, now: number) => value
  ? Math.max(0, Math.floor((now - Date.parse(value)) / 1000)) : 0;
const elapsedText = (value: string | null, now: number) => {
  const seconds = elapsed(value, now);
  if (seconds < 60) return "agora";
  return `${Math.floor(seconds / 60)} min`;
};
const kindLabel: Record<ServiceRequest["kind"], string> = {
  waiter: "Chamou o garçom", bill: "Pediu a conta", help: "Precisa de ajuda",
};
const timelineLabel: Record<string, string> = {
  order_opened: "Atendimento aberto", order_closed: "Comanda em fechamento", order_paid: "Comanda paga",
  item_added: "Item registrado", item_sent: "Item enviado à produção", item_cancelled: "Item cancelado",
  created: "Produção criada",
  started: "Preparo iniciado", ready: "Preparo concluído", delivered: "Entrega registrada",
  cancel_requested: "Cancelamento solicitado", cancel_authorized: "Cancelamento de produção autorizado",
  cancel_denied: "Cancelamento negado", commercial_cancelled: "Regularização: item cancelado",
  commercial_kept: "Regularização: cobrança mantida", service_request_created: "Chamado aberto",
  service_request_acknowledged: "Chamado assumido", service_request_resolved: "Chamado concluído",
  payment: "Pagamento", commercial_cancelled_after_delivery: "Correção comercial após entrega",
};

type View = "tables" | "deliveries" | "requests";
type DetailTab = "items" | "timeline" | "requests" | "summary";

export function SalonPage({ module, theme, onToggleTheme }: {
  module: OperationalModule; theme: "light" | "dark"; onToggleTheme: () => void;
}) {
  const auth = useOperationsAuth();
  const mui = useTheme();
  const mobile = useMediaQuery(mui.breakpoints.down("md"));
  const token = auth.token;
  const establishmentId = auth.establishmentId;
  const companyId = auth.selected?.company.id ?? "";
  const permissions = auth.contexts?.permissions ?? [];
  const can = (permission: string) => permissions.includes(permission);
  const canMoney = can("orders.close") || can("payments.read");
  const canOperate = can("orders.write");
  const canDeliver = can("production.delivery.confirm");
  const canClose = can("orders.close");
  const canCancelItem = can("orders.cancel_item");
  const baseUrl = apiBaseUrl(import.meta.env.VITE_API_BASE_URL);
  const ordersApi = useMemo(() => createOrdersApi(window.fetch.bind(window), baseUrl), [baseUrl]);
  const productionApi = useMemo(() => createProductionApi(window.fetch.bind(window), baseUrl), [baseUrl]);
  const requestsApi = useMemo(() => createServiceRequestsApi(window.fetch.bind(window), baseUrl), [baseUrl]);
  const publicApi = useMemo(() => createPublicPanelApi(window.fetch.bind(window), baseUrl), [baseUrl]);
  const queryClient = useQueryClient();
  const [view, setView] = useState<View>("tables");
  const [selectedTableId, setSelectedTableId] = useState<string | null>(null);
  const [selectedOrderId, setSelectedOrderId] = useState<string | null>(null);
  const [detailTab, setDetailTab] = useState<DetailTab>("items");
  const [roomFilter, setRoomFilter] = useState("");
  const [occupancy, setOccupancy] = useState<"all" | "free" | "occupied">("occupied");
  const [pendingOnly, setPendingOnly] = useState(false);
  const [composerOpen, setComposerOpen] = useState(false);
  const [product, setProduct] = useState<MenuItem | null>(null);
  const [deliveryItem, setDeliveryItem] = useState<ProductionItem | null>(null);
  const [deliveryQuantity, setDeliveryQuantity] = useState(1);
  const [regularizeItem, setRegularizeItem] = useState<ProductionItem | null>(null);
  const [regularizeDecision, setRegularizeDecision] = useState<"cancel" | "keep_charge">("cancel");
  const [regularizeReason, setRegularizeReason] = useState("");
  const [tracking, setTracking] = useState<{ url: string; code: string; orderId: string } | null>(null);
  const [itemsFilter, setItemsFilter] = useState("");
  const [typesFilter, setTypesFilter] = useState("");
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState<{ severity: "success" | "warning" | "error" | "info"; text: string } | null>(null);

  const board = useQuery({
    queryKey: ["salon-board", establishmentId],
    queryFn: () => ordersApi.salonBoard(token ?? "", establishmentId),
    enabled: Boolean(token && establishmentId && can("floor.read")),
    refetchInterval: 4_000,
    retry: (count, error) => error instanceof ApiError && error.status === 0 && count < 3,
  });
  const production = useQuery({
    queryKey: ["salon-production", establishmentId],
    queryFn: () => productionApi.board(token ?? "", establishmentId, { status: "all", limit: 500 }),
    enabled: Boolean(token && establishmentId && can("production.read")),
    refetchInterval: 4_000,
    retry: (count, error) => error instanceof ApiError && error.status === 0 && count < 3,
  });
  const requests = useQuery({
    queryKey: ["salon-requests", establishmentId],
    queryFn: () => requestsApi.list(token ?? "", establishmentId, true),
    enabled: Boolean(token && establishmentId && can("service_requests.read")),
    refetchInterval: 4_000,
    retry: (count, error) => error instanceof ApiError && error.status === 0 && count < 3,
  });
  const menu = useQuery({
    queryKey: ["salon-menu", establishmentId],
    queryFn: () => auth.api.menuView(token ?? "", establishmentId, "salon"),
    enabled: Boolean(token && establishmentId), staleTime: 60_000,
  });
  const order = useQuery({
    queryKey: ["salon-order", establishmentId, selectedOrderId],
    queryFn: () => ordersApi.read(token ?? "", establishmentId, selectedOrderId ?? ""),
    enabled: Boolean(token && establishmentId && selectedOrderId),
    refetchInterval: 4_000,
  });
  // Mesa com várias comandas (grupos diferentes): o garçom escolhe qual abrir.
  const tabCount = board.data?.data.find(table => table.table_id === selectedTableId)?.tab_count ?? 0;
  const tableTabs = useQuery({
    queryKey: ["salon-tabs", establishmentId, selectedTableId, tabCount],
    queryFn: async () => (await Promise.all(["open", "closing"].map(status =>
      ordersApi.list(token ?? "", establishmentId, { status, tableId: selectedTableId ?? "", limit: 50 }))))
      .flatMap(page => page.data).sort((a, b) => a.number - b.number),
    enabled: Boolean(token && establishmentId && selectedTableId && tabCount > 1),
    refetchInterval: 4_000,
  });
  const timeline = useQuery({
    queryKey: ["salon-timeline", establishmentId, selectedOrderId, canMoney],
    queryFn: () => ordersApi.timeline(token ?? "", establishmentId, selectedOrderId ?? "", canMoney),
    enabled: Boolean(token && establishmentId && selectedOrderId && detailTab === "timeline"),
  });

  const invalidate = () => {
    void queryClient.invalidateQueries({ queryKey: ["salon-board", establishmentId] });
    void queryClient.invalidateQueries({ queryKey: ["salon-production", establishmentId] });
    void queryClient.invalidateQueries({ queryKey: ["salon-requests", establishmentId] });
    if (selectedOrderId) void queryClient.invalidateQueries({ queryKey: ["salon-order", establishmentId, selectedOrderId] });
    if (selectedOrderId) void queryClient.invalidateQueries({ queryKey: ["salon-timeline", establishmentId, selectedOrderId] });
  };

  const action = useMutation({
    mutationFn: async (run: () => Promise<unknown>) => run(),
    onSuccess: () => { setNotice(null); invalidate(); },
    onError: error => setNotice({ severity: "error", text: error instanceof Error ? error.message : "Operação recusada." }),
  });

  function failure(error: unknown, fallback: string) {
    setNotice({ severity: "error", text: error instanceof ApiError ? error.message : fallback });
  }

  const tables = board.data?.data ?? [];
  const summary = board.data?.summary;
  const productionItems = production.data ?? [];
  const requestsData = requests.data ?? [];
  const selectedTable = tables.find(table => table.table_id === selectedTableId) ?? null;
  const selectedOrder = order.data ?? null;
  const rooms = [...new Map(tables.map(table => [table.room_id, table.room_name])).entries()];
  const tablePriority = (table: SalonTable) => {
    if (table.ready_count > 0 || table.service_pending_count > 0 || table.bill_requested ||
      table.commercial_pending_count > 0 || table.legacy_without_production) return 0;
    return table.occupancy === "occupied" ? 1 : 2;
  };
  const filteredTables = tables.filter(table => {
    if (roomFilter && table.room_id !== roomFilter) return false;
    if (occupancy !== "all" && table.occupancy !== occupancy) return false;
    if (pendingOnly && !(table.ready_count > 0 || table.service_pending_count > 0 || table.bill_requested ||
      table.commercial_pending_count > 0 || table.legacy_without_production)) return false;
    return true;
  }).sort((a, b) => tablePriority(a) - tablePriority(b) ||
    a.room_name.localeCompare(b.room_name, "pt-BR") || a.identification.localeCompare(b.identification, "pt-BR"));
  const readyItems = productionItems.filter(item => item.status === "ready");
  const openRequests = requestsData.filter(request => request.status === "pending" || request.status === "acknowledged");
  const orderProduction = productionItems.filter(item => selectedOrder && item.order_id === selectedOrder.id);
  const selectedRequests = openRequests.filter(request =>
    (selectedTable && request.table_id === selectedTable.table_id) ||
    (selectedOrder && request.attendance_id === selectedOrder.id));

  async function selectTable(table: SalonTable) {
    setSelectedTableId(table.table_id);
    setSelectedOrderId(table.order_id);
    setDetailTab("items");
    setNotice(null);
  }

  async function openTable(table: SalonTable) {
    if (!token || !establishmentId) return;
    setBusy(true);
    try {
      const created = await ordersApi.open(token, establishmentId, { channel: "salon", table_id: table.table_id });
      setSelectedTableId(table.table_id);
      setSelectedOrderId(created.id);
      setDetailTab("items");
      invalidate();
    } catch (error) { failure(error, "Não foi possível abrir o atendimento."); }
    finally { setBusy(false); }
  }

  async function send(order: Order) {
    if (!token) return;
    setBusy(true);
    try { await ordersApi.send(token, establishmentId, order.id); invalidate(); }
    catch (error) { failure(error, "Não foi possível enviar à produção."); }
    finally { setBusy(false); }
  }

  async function changeQuantity(item: OrderItem, quantity: number) {
    if (!token || !selectedOrder) return;
    if (quantity <= 0) return;
    setBusy(true);
    try {
      await ordersApi.changeItemQuantity(token, establishmentId, selectedOrder.id, item.id, quantity, selectedOrder.version);
      invalidate();
    } catch (error) { failure(error, "Não foi possível alterar a quantidade."); }
    finally { setBusy(false); }
  }

  async function removeItem(item: OrderItem) {
    if (!token || !selectedOrder) return;
    setBusy(true);
    try { await ordersApi.cancelItem(token, establishmentId, selectedOrder.id, item.id, "Removido no salão"); invalidate(); }
    catch (error) { failure(error, "Não foi possível remover o item."); }
    finally { setBusy(false); }
  }

  async function addChoice(choice: { quantity: number; note: string;
    selections: { optionId: string; quantity: number }[]; sizeId?: string }) {
    if (!token || !selectedOrder || !product) return;
    setBusy(true);
    try {
      await ordersApi.addItem(token, establishmentId, selectedOrder.id, {
        product_id: product.product_id, quantity: choice.quantity, note: choice.note,
        ...(choice.sizeId ? { size_id: choice.sizeId } : {}),
        options: choice.selections.map(item => ({ option_id: item.optionId, quantity: item.quantity })),
      });
      setProduct(null);
      setComposerOpen(false);
      invalidate();
    } catch (error) { failure(error, "Não foi possível adicionar o item."); }
    finally { setBusy(false); }
  }

  async function closeOrder() {
    if (!token || !selectedOrder) return;
    setBusy(true);
    try {
      await ordersApi.close(token, establishmentId, selectedOrder.id, { service_fee: true }, selectedOrder.version);
      setNotice({ severity: "success", text: "Comanda enviada para fechamento." });
      invalidate();
    } catch (error) { failure(error, "Não foi possível solicitar o fechamento."); }
    finally { setBusy(false); }
  }

  async function deliver() {
    if (!token || !deliveryItem) return;
    setBusy(true);
    try {
      await productionApi.deliver(token, establishmentId, deliveryItem.id, deliveryItem.version, deliveryQuantity);
      setDeliveryItem(null);
      invalidate();
    } catch (error) { failure(error, "Não foi possível confirmar a entrega."); }
    finally { setBusy(false); }
  }

  async function issueTracking() {
    if (!token || !selectedOrder) return;
    setBusy(true);
    try {
      const issued = await publicApi.issueTracking(token, establishmentId, selectedOrder.id);
      setTracking({ url: new URL(issued.path, window.location.origin).toString(), code: selectedOrder.number.toString(),
        orderId: selectedOrder.id });
    } catch (error) { failure(error, "Não foi possível gerar o link de rastreio."); }
    finally { setBusy(false); }
  }

  async function resolveCommercial() {
    if (!token || !selectedOrder || !regularizeItem) return;
    setBusy(true);
    try {
      await ordersApi.resolveProductionPending(token, establishmentId, selectedOrder.id, regularizeItem.id,
        regularizeDecision, regularizeReason, selectedOrder.version);
      setRegularizeItem(null);
      setRegularizeReason("");
      invalidate();
    } catch (error) { failure(error, "Não foi possível regularizar a pendência."); }
    finally { setBusy(false); }
  }

  function requestAction(request: ServiceRequest, actionName: "ack" | "resolve") {
    if (!token) return;
    void action.mutateAsync(() => actionName === "ack"
      ? requestsApi.acknowledge(token, establishmentId, request.id)
      : requestsApi.resolve(token, establishmentId, request.id)).catch(() => undefined);
  }

  if (!token || !establishmentId) {
    return <StateView state="error" title="Estabelecimento indisponível">Entre novamente e escolha um estabelecimento.</StateView>;
  }

  return <OperationsShell module={module} theme={theme} onToggleTheme={onToggleTheme}>
    <Stack spacing={1.5}>
      <Stack direction={{ xs: "column", sm: "row" }} justifyContent="space-between" gap={1}>
        <Box>
          <Typography variant="h1" sx={{ fontSize: { xs: 24, sm: 30 }, m: 0 }}>Pedidos e salão</Typography>
          <Typography color="text.secondary">{auth.selected?.company.name} · {auth.selected?.unit.name}</Typography>
        </Box>
        <IconButton aria-label="Atualizar salão" onClick={() => { void board.refetch(); void requests.refetch();
          void production.refetch(); }}><Refresh /></IconButton>
      </Stack>
      {notice && <Alert severity={notice.severity} onClose={() => setNotice(null)}>{notice.text}</Alert>}
      {board.isError && <Alert severity="warning" action={<Button color="inherit" onClick={() => void board.refetch()}>
        Tentar de novo</Button>}>Não foi possível atualizar o salão. A última leitura permanece visível.</Alert>}

      <Box sx={{ display: "grid", gap: 1, gridTemplateColumns: { xs: "repeat(2,minmax(0,1fr))",
        sm: "repeat(3,minmax(0,1fr))", lg: "repeat(6,minmax(0,1fr))" } }}>
        <SummaryCard label="Mesas livres" value={summary?.free ?? 0} icon={<TableRestaurant />} />
        <SummaryCard label="Ocupadas" value={summary?.occupied ?? 0} icon={<LocalDining />} />
        <SummaryCard label="Com itens prontos" value={summary?.ready ?? 0} icon={<CheckCircle />} tone="success" />
        <SummaryCard label="Chamados" value={summary?.calls ?? 0} icon={<NotificationsActive />} tone="warning" />
        <SummaryCard label="Pedidos de conta" value={summary?.bill_requests ?? 0} icon={<ReceiptLong />} tone="info" />
        <SummaryCard label="Pendências comerciais" value={summary?.commercial_pending ?? 0}
          icon={<WarningAmber />} tone="error" />
      </Box>

      <ToggleButtonGroup exclusive value={view} onChange={(_, value: View | null) => { if (value) setView(value); }}
        fullWidth={mobile} aria-label="Visão do salão">
        <ToggleButton value="tables">Mesas</ToggleButton>
        <ToggleButton value="deliveries">Entregas ({readyItems.length})</ToggleButton>
        <ToggleButton value="requests">Chamados ({openRequests.length})</ToggleButton>
      </ToggleButtonGroup>

      {view === "tables" && <Box sx={{ display: "grid", gap: 2,
        gridTemplateColumns: { xs: "minmax(0,1fr)", lg: "minmax(0,1fr) 440px" } }}>
        <Stack spacing={2}>
          <Paper variant="outlined" sx={{ p: 1.5 }}>
            <Stack direction={{ xs: "column", md: "row" }} spacing={1} alignItems={{ md: "center" }}>
              <FormControl size="small" sx={{ minWidth: 180 }}>
                <InputLabel id="salon-room">Ambiente</InputLabel>
                <Select labelId="salon-room" label="Ambiente" value={roomFilter}
                  onChange={event => setRoomFilter(event.target.value)}>
                  <MuiMenuItem value="">Todos</MuiMenuItem>
                  {rooms.map(([id, name]) => <MuiMenuItem key={id} value={id}>{name}</MuiMenuItem>)}
                </Select>
              </FormControl>
              <ToggleButtonGroup size="small" exclusive value={occupancy}
                onChange={(_, value) => { if (value) setOccupancy(value); }} aria-label="Ocupação">
                <ToggleButton value="all">Todas</ToggleButton>
                <ToggleButton value="free">Livres</ToggleButton>
                <ToggleButton value="occupied">Ocupadas</ToggleButton>
              </ToggleButtonGroup>
              <ToggleButton size="small" value="pending" selected={pendingOnly}
                onChange={() => setPendingOnly(value => !value)}>Com pendências</ToggleButton>
            </Stack>
          </Paper>
          {board.isPending && <StateView state="loading" title="Carregando salão" />}
          {board.data && filteredTables.length === 0 && <StateView state="empty" title="Nenhuma mesa em uso">
            Selecione Todas para consultar mesas livres ou ajuste os filtros de ambiente e pendências.
          </StateView>}
          <Box sx={{ display: "grid", gap: 1.5,
            gridTemplateColumns: { xs: "repeat(2,minmax(0,1fr))", sm: "repeat(3,minmax(0,1fr))",
              lg: "repeat(2,minmax(0,1fr))", xl: "repeat(4,minmax(0,1fr))" } }}>
            {filteredTables.map(table => <TableCard key={table.table_id} table={table}
              selected={table.table_id === selectedTableId} now={Date.now()}
              onClick={() => void selectTable(table)} />)}
          </Box>
        </Stack>
        <Box>
          {!selectedTable && <StateView state="empty" title="Selecione uma mesa">
            Toque em uma mesa para ver o atendimento, os itens e as pendências.
          </StateView>}
          {selectedTable && tabCount > 1 && <Stack direction="row" gap={1} flexWrap="wrap" sx={{ mb: 1 }}
            role="group" aria-label="Comandas da mesa">
            {(tableTabs.data ?? []).map(item => <Chip key={item.id} label={item.tab_name ?? `Comanda ${item.number}`}
              color={item.id === selectedOrderId ? "primary" : "default"} aria-pressed={item.id === selectedOrderId}
              onClick={() => setSelectedOrderId(item.id)} sx={{ height: 40 }} />)}
          </Stack>}
          {selectedTable && <TableDetail table={selectedTable} order={selectedOrder} orderLoading={order.isPending}
            production={orderProduction} requests={selectedRequests} timeline={timeline.data ?? []}
            timelineLoading={timeline.isPending} tab={detailTab} onTab={setDetailTab}
            canMoney={canMoney} canOperate={canOperate} canDeliver={canDeliver} canClose={canClose}
            canCancelItem={canCancelItem} busy={busy} itemsFilter={itemsFilter} typesFilter={typesFilter}
            onItemsFilter={setItemsFilter} onTypesFilter={setTypesFilter}
            onOpen={() => void openTable(selectedTable)} onComposer={() => setComposerOpen(true)}
            onSend={() => selectedOrder && void send(selectedOrder)}
            onQuantity={(item, quantity) => void changeQuantity(item, quantity)}
            onRemove={item => void removeItem(item)} onClose={() => void closeOrder()}
            onDeliver={item => { setDeliveryItem(item); setDeliveryQuantity(item.quantity - item.delivered_quantity); }}
            onRegularize={item => { setRegularizeItem(item); setRegularizeDecision("cancel"); setRegularizeReason(""); }}
            canTrack={can("tracking.issue")} onTracking={() => void issueTracking()}
            onRequestAck={request => requestAction(request, "ack")}
            onRequestResolve={request => requestAction(request, "resolve")} />}
        </Box>
      </Box>}

      {view === "deliveries" && <Paper variant="outlined" sx={{ p: 2 }}>
        <Typography sx={{ fontWeight: 800, fontSize: 20 }}>Fila de entregas</Typography>
        <Typography color="text.secondary" sx={{ mb: 2 }}>Itens prontos, do mais antigo ao mais recente.</Typography>
        {readyItems.length === 0 ? <StateView state="empty" title="Nenhum item aguardando entrega">
          Quando a cozinha marcar um item como pronto, ele aparece aqui.
        </StateView> : <Stack spacing={1.5}>
          {[...readyItems].sort((a, b) => (a.ready_at ?? "").localeCompare(b.ready_at ?? "")).map(item =>
            <Paper key={item.id} variant="outlined" sx={{ p: 1.5, borderLeft: 5, borderLeftColor: "success.main" }}>
              <Stack direction={{ xs: "column", sm: "row" }} gap={1} alignItems={{ sm: "center" }}>
                <Box sx={{ flex: 1, minWidth: 0 }}>
                  <Typography sx={{ fontWeight: 800 }}>
                    #{item.order_number} · {item.table_identification ? `Mesa ${item.table_identification}`
                      : item.call_number ? `Senha ${item.call_number}` : "Balcão"}
                  </Typography>
                  <Typography variant="body2" color="text.secondary">
                    {item.quantity} × {item.description} · {item.sector_name ?? "Sem setor"} · pronto {fmtTime(item.ready_at)}
                    {" · "}{elapsedText(item.ready_at, Date.now())} aguardando entrega
                  </Typography>
                </Box>
                <Button variant="contained" disabled={!canDeliver || busy} sx={{ minHeight: 44 }}
                  onClick={() => { setDeliveryItem(item); setDeliveryQuantity(item.quantity - item.delivered_quantity); }}>
                  Entregar
                </Button>
                <Button disabled={!item.order_id} onClick={() => {
                  const table = tables.find(row => row.order_id === item.order_id);
                  if (table) { setSelectedTableId(table.table_id); setSelectedOrderId(table.order_id); setView("tables"); }
                }}>Abrir mesa</Button>
              </Stack>
            </Paper>)}
        </Stack>}
      </Paper>}

      {view === "requests" && <Paper variant="outlined" sx={{ p: 2 }}>
        <Typography sx={{ fontWeight: 800, fontSize: 20 }}>Central de chamados</Typography>
        <Typography color="text.secondary" sx={{ mb: 2 }}>Chamados do tablet, do mais antigo ao mais recente.</Typography>
        {openRequests.length === 0 ? <StateView state="empty" title="Nenhum chamado aberto">
          Os chamados das mesas aparecerão aqui.
        </StateView> : <Stack spacing={1.5}>
          {openRequests.map(request => <Paper key={request.id} variant="outlined"
            sx={{ p: 1.5, borderLeft: 5, borderLeftColor: request.status === "pending" ? "warning.main" : "info.main" }}>
            <Stack direction={{ xs: "column", sm: "row" }} gap={1} alignItems={{ sm: "center" }}>
              <Box sx={{ flex: 1, minWidth: 0 }}>
                <Typography sx={{ fontWeight: 800 }}>Mesa {request.table_identification} · {kindLabel[request.kind]}{request.tab_name ? ` · ${request.tab_name}` : ""}</Typography>
                <Typography variant="body2" color="text.secondary">
                  {request.room_name} · {fmtTime(request.created_at)} · {elapsedText(request.created_at, Date.now())}
                  {request.status === "acknowledged" ? ` · em atendimento${request.acknowledged_by_name
                    ? ` (${request.acknowledged_by_name})` : ""}` : " · aguardando"}
                </Typography>
              </Box>
              {request.status === "pending" && <Button disabled={busy} onClick={() => requestAction(request, "ack")}
                sx={{ minHeight: 44 }}>Assumir</Button>}
              <Button variant="contained" disabled={busy} onClick={() => requestAction(request, "resolve")}
                sx={{ minHeight: 44 }}>Concluir</Button>
            </Stack>
          </Paper>)}
        </Stack>}
      </Paper>}

      {composerOpen && <Dialog open fullWidth maxWidth="lg" fullScreen={mobile} onClose={() => setComposerOpen(false)}>
        <DialogTitle>Adicionar pedido {selectedTable ? `· Mesa ${selectedTable.identification}` : ""}</DialogTitle>
        <DialogContent dividers>
          {!selectedOrder && <Alert severity="info">Abra o atendimento da mesa antes de adicionar produtos.</Alert>}
          {selectedOrder && menu.data && <ProductGrid items={menu.data.items}
            categories={[...new Set(menu.data.items.map(item => item.category))]} api={auth.api}
            token={token} companyId={companyId} onPick={setProduct} />}
          {menu.isPending && <StateView state="loading" title="Carregando catálogo" />}
          {menu.isError && <StateView state="error" title="Catálogo indisponível" onRetry={() => void menu.refetch()} />}
        </DialogContent>
      </Dialog>}
      {product && selectedOrder && <ProductOptionsDialog item={product} api={ordersApi} token={token}
        establishmentId={establishmentId} onClose={() => setProduct(null)} onConfirm={choice => void addChoice(choice)} />}

      {deliveryItem && <DeliveryDialog item={deliveryItem} quantity={deliveryQuantity} busy={busy}
        onChange={setDeliveryQuantity} onClose={() => setDeliveryItem(null)} onConfirm={() => void deliver()} />}
      {tracking && <TrackingQrDialog url={tracking.url} code={tracking.code} onClose={() => setTracking(null)}
        onPrint={token ? async () => {
          const printed = await publicApi.printTrackingReceipt(token, establishmentId, tracking.orderId,
            window.location.origin);
          const url = new URL(printed.tracking.path, window.location.origin).toString();
          setTracking(current => current ? { ...current, url } : current);
          return { url };
        } : undefined} />}
      {regularizeItem && <RegularizeDialog item={regularizeItem} decision={regularizeDecision}
        reason={regularizeReason} busy={busy} onDecision={setRegularizeDecision} onReason={setRegularizeReason}
        onClose={() => setRegularizeItem(null)} onConfirm={() => void resolveCommercial()} />}
    </Stack>
  </OperationsShell>;
}

function SummaryCard({ label, value, icon, tone }: {
  label: string; value: number; icon: ReactNode; tone?: "success" | "warning" | "info" | "error";
}) {
  return <Paper variant="outlined" sx={{ p: 1, borderTop: 3, borderTopColor: tone ? `${tone}.main` : "primary.main" }}>
    <Stack direction="row" alignItems="center" gap={1}>
      <Box sx={{ color: tone ? `${tone}.main` : "primary.main" }}>{icon}</Box>
      <Box>
        <Typography sx={{ fontWeight: 900, fontSize: 22, lineHeight: 1 }}>{value}</Typography>
        <Typography variant="body2" color="text.secondary">{label}</Typography>
      </Box>
    </Stack>
  </Paper>;
}

function TableCard({ table, selected, now, onClick }: {
  table: SalonTable; selected: boolean; now: number; onClick: () => void;
}) {
  const pending = table.ready_count > 0 || table.service_pending_count > 0 || table.bill_requested ||
    table.commercial_pending_count > 0 || table.legacy_without_production;
  return <Paper variant="outlined" sx={{ borderLeft: 5, borderLeftColor: table.occupancy === "free" ? "divider"
    : pending ? "warning.main" : "success.main", bgcolor: selected ? "action.selected" : undefined }}>
    <ButtonBase onClick={onClick} sx={{ p: 1.25, width: "100%", textAlign: "left", display: "block", minHeight: 112 }}>
      <Stack spacing={0.75}>
        <Stack direction="row" alignItems="center" justifyContent="space-between">
          <Typography sx={{ fontWeight: 900, fontSize: 22 }}>{table.identification}</Typography>
          <Chip size="small" label={table.occupancy === "free" ? "Livre" : "Ocupada"}
            color={table.occupancy === "free" ? "default" : "success"} variant="outlined" />
        </Stack>
        <Typography variant="body2" color="text.secondary">{table.room_name}</Typography>
        {table.occupancy === "occupied" ? <>
          <Typography variant="body2">{(table.tab_count ?? 0) > 1 ? `${table.tab_count} comandas`
            : `Comanda ${table.order_number}`} · {elapsedText(table.opened_at, now)}</Typography>
          <Stack direction="row" gap={0.5} flexWrap="wrap">
            {table.ready_count > 0 && <Chip size="small" color="success" label={`${table.ready_count} pronto(s)`} />}
            {table.service_pending_count > 0 && <Chip size="small" color="warning"
              label={`${table.service_pending_count} chamado(s)`} />}
            {table.bill_requested && <Chip size="small" color="info" label="Conta" />}
            {table.commercial_pending_count > 0 && <Chip size="small" color="error"
              icon={<WarningAmber />} label="Pendência" />}
            {table.legacy_without_production && <Chip size="small" color="warning" variant="outlined"
              label="Sem projeção no KDS" />}
            {table.preparing_count > 0 && <Chip size="small" variant="outlined" label={`${table.preparing_count} em preparo`} />}
          </Stack>
        </> : <Typography variant="body2" color="text.secondary">Toque para abrir o atendimento.</Typography>}
      </Stack>
    </ButtonBase>
  </Paper>;
}

function TableDetail({ table, order, orderLoading, production, requests, timeline, timelineLoading, tab, onTab,
  canMoney, canOperate, canDeliver, canClose, canCancelItem, canTrack, busy, itemsFilter, typesFilter, onItemsFilter,
  onTypesFilter, onOpen, onComposer, onSend, onQuantity, onRemove, onClose, onDeliver, onRegularize, onTracking,
  onRequestAck, onRequestResolve }: {
  table: SalonTable; order: Order | null; orderLoading: boolean; production: ProductionItem[];
  requests: ServiceRequest[]; timeline: TimelineEntry[]; timelineLoading: boolean; tab: DetailTab;
  onTab: (tab: DetailTab) => void; canMoney: boolean; canOperate: boolean; canDeliver: boolean;
  canClose: boolean; canCancelItem: boolean; canTrack: boolean; busy: boolean; itemsFilter: string; typesFilter: string;
  onItemsFilter: (value: string) => void; onTypesFilter: (value: string) => void;
  onOpen: () => void; onComposer: () => void; onSend: () => void;
  onQuantity: (item: OrderItem, quantity: number) => void; onRemove: (item: OrderItem) => void;
  onClose: () => void; onDeliver: (item: ProductionItem) => void; onRegularize: (item: ProductionItem) => void;
  onTracking: () => void;
  onRequestAck: (request: ServiceRequest) => void; onRequestResolve: (request: ServiceRequest) => void;
}) {
  const productionByItem = new Map(production.map(item => [item.order_item_id, item]));
  const pendingItems = order?.items.filter(item => item.kind === "product" && item.status === "pending") ?? [];
  const commercialPending = production.filter(item => item.commercial_resolution === "pending");
  const timelineItems = [...new Set(timeline.map(entry => entry.order_item_id).filter(Boolean))] as string[];
  const timelineTypes = [...new Set(timeline.map(entry => entry.type))];
  const filteredTimeline = timeline.filter(entry => (!itemsFilter || entry.order_item_id === itemsFilter) &&
    (!typesFilter || entry.type === typesFilter));
  return <Paper variant="outlined" sx={{ p: 1.5, minWidth: 0, position: { lg: "sticky" }, top: { lg: 76 },
    maxHeight: { lg: "calc(100dvh - 92px)" }, overflowY: { lg: "auto" }, overflowX: "hidden" }}>
    <Stack direction="row" alignItems="flex-start" gap={1}>
      <Box sx={{ flex: 1, minWidth: 0 }}>
        <Typography sx={{ fontWeight: 900, fontSize: 22 }}>Mesa {table.identification}</Typography>
        <Typography color="text.secondary">{table.room_name}
          {table.occupancy === "occupied" ? ` · Comanda ${table.order_number} · ${table.opened_by_name || "atendente"}` : ""}
        </Typography>
      </Box>
      <Chip label={table.occupancy === "free" ? "Livre" : "Ocupada"} color={table.occupancy === "free" ? "default" : "success"} />
    </Stack>
    {table.occupancy === "free" ? <Stack spacing={2} sx={{ mt: 2 }}>
      <Alert severity="info">Esta mesa está livre. Abra o atendimento para registrar pedidos.</Alert>
      <Button variant="contained" disabled={!canOperate || busy} onClick={onOpen} sx={{ minHeight: 48 }}>
        Abrir atendimento
      </Button>
    </Stack> : orderLoading ? <StateView state="loading" title="Carregando comanda" /> : !order ?
      <StateView state="error" title="Comanda indisponível" /> : <Stack spacing={1.5} sx={{ mt: 2 }}>
      {commercialPending.length > 0 && <Alert severity="error" icon={<WarningAmber />}>
        Produção cancelada com cobrança pendente. Resolva antes de fechar a comanda.
      </Alert>}
      {table.legacy_without_production && <Alert severity="warning">
        Comanda anterior à projeção de produção: os itens enviados não aparecem no KDS.
        Acompanhe pelo salão/Desktop e não reenvie os itens antigos automaticamente.
      </Alert>}
      {order.status === "closing" && <Alert severity="info">Comanda em fechamento.</Alert>}
      {order.status === "paid" && <Alert severity="success">Comanda paga.</Alert>}
      <Tabs value={tab} onChange={(_, value: DetailTab) => onTab(value)} variant="scrollable"
        allowScrollButtonsMobile sx={{ minHeight: 44, "& .MuiTab-root": { minWidth: 0, px: 1.25 } }}>
        <Tab value="items" label="Itens" />
        <Tab value="timeline" label="Histórico" />
        <Tab value="requests" label={`Chamados${requests.length ? ` (${requests.length})` : ""}`} />
        <Tab value="summary" label="Consumo" />
      </Tabs>
      {tab === "items" && <Stack spacing={1.5}>
        <Stack direction="row" gap={1} flexWrap="wrap">
          <Button variant="contained" startIcon={<Add />} disabled={!canOperate || busy || order.status !== "open"}
            onClick={onComposer} sx={{ minHeight: 44 }}>Adicionar pedido</Button>
          <Button variant="outlined" disabled={!canOperate || busy || pendingItems.length === 0 || order.status !== "open"}
            onClick={onSend} sx={{ minHeight: 44 }}>Enviar produção</Button>
        </Stack>
        {order.items.filter(item => item.kind === "product").length === 0 && <StateView state="empty" title="Sem itens" />}
        <Stack divider={<Divider flexItem />} spacing={1}>
          {order.items.filter(item => item.kind === "product").map(item => {
            const productionItem = productionByItem.get(item.id);
            return <Box key={item.id}>
              <Stack direction="row" gap={1} alignItems="flex-start">
                <Box sx={{ flex: 1, minWidth: 0 }}>
                  <Typography sx={{ fontWeight: 700 }}>{item.quantity} × {item.description}</Typography>
                  <Typography variant="body2" color="text.secondary">
                    {item.status === "pending" ? "Pendente" : item.status === "sent" ? "Enviado" : "Cancelado"}
                    {productionItem ? ` · ${productionStatus(productionItem)}` : ""}
                    {item.note ? ` · ${item.note}` : ""}
                  </Typography>
                  {order.items.filter(child => child.parent_item_id === item.id && child.status !== "cancelled")
                    .map(child => <Typography key={child.id} variant="body2" color="text.secondary" sx={{ pl: 1 }}>
                      + {child.quantity} × {child.description}</Typography>)}
                  {productionItem?.commercial_resolution === "pending" && <Stack direction="row" gap={1}
                    alignItems="center" sx={{ mt: 0.5 }}>
                    <Chip size="small" color="error" label="Regularização pendente" />
                    <Button size="small" disabled={!canCancelItem || busy} onClick={() => onRegularize(productionItem)}>
                      Resolver
                    </Button>
                  </Stack>}
                </Box>
                {canMoney && <Typography sx={{ fontWeight: 700, whiteSpace: "nowrap" }}>{formatCents(item.total_cents)}</Typography>}
                {item.status === "pending" && order.status === "open" ? <Stack direction="row" alignItems="center">
                  <IconButton aria-label={`Diminuir ${item.description}`} disabled={!canOperate || busy}
                    onClick={() => onQuantity(item, item.quantity - 1)}>−</IconButton>
                  <Typography sx={{ minWidth: 24, textAlign: "center" }}>{item.quantity}</Typography>
                  <IconButton aria-label={`Aumentar ${item.description}`} disabled={!canOperate || busy}
                    onClick={() => onQuantity(item, item.quantity + 1)}>+</IconButton>
                  <IconButton aria-label={`Remover ${item.description}`} disabled={!canOperate || busy}
                    onClick={() => onRemove(item)}>×</IconButton>
                </Stack> : productionItem?.status === "ready" ? <Button size="small" variant="outlined"
                  disabled={!canDeliver || busy} onClick={() => onDeliver(productionItem)}>Entregar</Button> : null}
              </Stack>
            </Box>;
          })}
        </Stack>
        {commercialPending.map(item => <Alert key={item.id} severity="warning" action={<Button color="inherit"
          size="small" disabled={!canCancelItem || busy} onClick={() => onRegularize(item)}>Resolver</Button>}>
          {item.description}: produção cancelada; cobrança ainda ativa.
        </Alert>)}
        <Stack direction="row" gap={1} flexWrap="wrap" sx={{ position: { lg: "sticky" }, bottom: { lg: 0 },
          zIndex: 1, bgcolor: "background.paper", py: 1, borderTop: 1, borderColor: "divider" }}>
          <Button variant="contained" disabled={!canClose || busy || order.status !== "open" ||
            order.commercial_pending_count > 0} onClick={onClose} sx={{ minHeight: 44 }}>Solicitar fechamento</Button>
          {order.channel !== "salon" && canTrack && <Button variant="outlined" disabled={busy} onClick={onTracking}
            sx={{ minHeight: 44 }}>Link de rastreio</Button>}
          {!canClose && <Typography variant="body2" color="text.secondary" sx={{ alignSelf: "center" }}>
            Fechamento exige permissão do caixa.</Typography>}
        </Stack>
      </Stack>}
      {tab === "timeline" && <Stack spacing={1.5}>
        <Stack direction={{ xs: "column", sm: "row" }} gap={1}>
          <FormControl size="small" fullWidth>
            <InputLabel id="timeline-item">Item</InputLabel>
            <Select labelId="timeline-item" label="Item" value={itemsFilter}
              onChange={event => onItemsFilter(event.target.value)}>
              <MuiMenuItem value="">Todos os itens</MuiMenuItem>
              {timelineItems.map(id => <MuiMenuItem key={id} value={id}>
                {order.items.find(item => item.id === id)?.description ?? id.slice(0, 8)}
              </MuiMenuItem>)}
            </Select>
          </FormControl>
          <FormControl size="small" fullWidth>
            <InputLabel id="timeline-type">Tipo</InputLabel>
            <Select labelId="timeline-type" label="Tipo" value={typesFilter}
              onChange={event => onTypesFilter(event.target.value)}>
              <MuiMenuItem value="">Todos</MuiMenuItem>
              {timelineTypes.map(type => <MuiMenuItem key={type} value={type}>
                {timelineLabel[type] ?? type}</MuiMenuItem>)}
            </Select>
          </FormControl>
        </Stack>
        {timelineLoading && <StateView state="loading" title="Carregando histórico" />}
        {!timelineLoading && filteredTimeline.length === 0 && <StateView state="empty" title="Sem eventos para este filtro" />}
        <Stack spacing={1}>
          {filteredTimeline.map(entry => <Box key={entry.id} sx={{ borderLeft: 3, borderColor: "divider", pl: 1.5 }}>
            <Typography sx={{ fontWeight: 700 }}>{timelineLabel[entry.type] ?? entry.type}</Typography>
            <Typography variant="body2" color="text.secondary">
              {fmtTime(entry.occurred_at)} · {entry.item_description ?? "Comanda"}
              {entry.quantity > 0 ? ` · ${entry.quantity}` : ""}{entry.sector_name ? ` · ${entry.sector_name}` : ""}
            </Typography>
            <Typography variant="body2" color="text.secondary">
              {entry.actor_name || "Sistema"}{entry.terminal ? ` · ${entry.terminal}` : ""}
              {entry.reason ? ` · ${entry.type.startsWith("service_request") &&
                (entry.reason in kindLabel) ? kindLabel[entry.reason as ServiceRequest["kind"]] : entry.reason}` : ""}
              {canMoney && entry.amount_cents !== null ? ` · ${formatCents(entry.amount_cents)}` : ""}
            </Typography>
          </Box>)}
        </Stack>
      </Stack>}
      {tab === "requests" && <Stack spacing={1.5}>
        {requests.length === 0 ? <StateView state="empty" title="Nenhum chamado desta mesa" /> :
          requests.map(request => <Paper key={request.id} variant="outlined" sx={{ p: 1.5 }}>
            <Stack direction="row" gap={1} alignItems="center">
              <Box sx={{ flex: 1 }}>
                <Typography sx={{ fontWeight: 700 }}>{kindLabel[request.kind]}{request.tab_name ? ` · ${request.tab_name}` : ""}</Typography>
                <Typography variant="body2" color="text.secondary">
                  {fmtTime(request.created_at)} · {request.status === "pending" ? "aguardando" :
                    `em atendimento${request.acknowledged_by_name ? ` (${request.acknowledged_by_name})` : ""}`}
                  {request.status === "resolved" && request.resolved_by_name
                    ? ` · concluído por ${request.resolved_by_name}` : ""}
                </Typography>
              </Box>
              {request.status === "pending" && <Button disabled={busy} onClick={() => onRequestAck(request)}>Assumir</Button>}
              <Button variant="contained" disabled={busy} onClick={() => onRequestResolve(request)}>Concluir</Button>
            </Stack>
          </Paper>)}
      </Stack>}
      {tab === "summary" && <Stack spacing={1}>
        <Typography sx={{ fontWeight: 800, fontSize: 18 }}>Consumo</Typography>
        {order.items.filter(item => item.kind === "product" && item.status !== "cancelled").map(item =>
          <Stack key={item.id} direction="row" justifyContent="space-between">
            <Typography>{item.quantity} × {item.description}</Typography>
            {canMoney && <Typography>{formatCents(item.total_cents)}</Typography>}
          </Stack>)}
        {canMoney && <>
          <Divider />
          <Stack direction="row" justifyContent="space-between"><Typography>Subtotal</Typography>
            <Typography>{formatCents(order.subtotal_cents)}</Typography></Stack>
          {order.service_fee_cents > 0 && <Stack direction="row" justifyContent="space-between">
            <Typography>Taxa de serviço</Typography><Typography>{formatCents(order.service_fee_cents)}</Typography></Stack>}
          <Stack direction="row" justifyContent="space-between"><Typography sx={{ fontWeight: 800 }}>Total</Typography>
            <Typography sx={{ fontWeight: 800 }}>{formatCents(order.total_cents)}</Typography></Stack>
          <Stack direction="row" justifyContent="space-between"><Typography>Saldo</Typography>
            <Typography>{formatCents(order.balance_cents)}</Typography></Stack>
        </>}
        {!canMoney && <Alert severity="info">Valores financeiros exigem permissão do caixa.</Alert>}
      </Stack>}
    </Stack>}
  </Paper>;
}

function productionStatus(item: ProductionItem) {
  const labels: Record<string, string> = { waiting: "aguardando preparo", preparing: "em preparo", ready: "pronto",
    delivered: "entregue", cancelled: "produção cancelada" };
  return labels[item.status] ?? item.status;
}

function DeliveryDialog({ item, quantity, busy, onChange, onClose, onConfirm }: {
  item: ProductionItem; quantity: number; busy: boolean; onChange: (value: number) => void;
  onClose: () => void; onConfirm: () => void;
}) {
  const remaining = item.quantity - item.delivered_quantity;
  return <Dialog open onClose={onClose} fullWidth maxWidth="xs">
    <DialogTitle>Confirmar entrega · {item.description}</DialogTitle>
    <DialogContent dividers>
      <Stack spacing={2}>
        <Typography>Saldo a entregar: {remaining}. Já entregue: {item.delivered_quantity}.</Typography>
        <TextField label="Quantidade" type="number" value={quantity} inputProps={{ min: 1, max: remaining }}
          onChange={event => onChange(Math.max(1, Math.min(remaining, Number(event.target.value))))} />
      </Stack>
    </DialogContent>
    <Stack direction="row" justifyContent="flex-end" gap={1} sx={{ p: 2 }}>
      <Button onClick={onClose} disabled={busy}>Voltar</Button>
      <Button variant="contained" onClick={onConfirm} disabled={busy || quantity < 1 || quantity > remaining}>
        Confirmar entrega
      </Button>
    </Stack>
  </Dialog>;
}

function RegularizeDialog({ item, decision, reason, busy, onDecision, onReason, onClose, onConfirm }: {
  item: ProductionItem; decision: "cancel" | "keep_charge"; reason: string; busy: boolean;
  onDecision: (value: "cancel" | "keep_charge") => void; onReason: (value: string) => void;
  onClose: () => void; onConfirm: () => void;
}) {
  return <Dialog open onClose={onClose} fullWidth maxWidth="sm">
    <DialogTitle>Regularizar produção cancelada · {item.description}</DialogTitle>
    <DialogContent dividers>
      <Stack spacing={2}>
        <Alert severity="warning">A produção já foi cancelada. Escolha como regularizar a cobrança; a ação fica registrada.</Alert>
        <ToggleButtonGroup exclusive value={decision} onChange={(_, value) => { if (value) onDecision(value); }}>
          <ToggleButton value="cancel">Cancelar o item comercialmente</ToggleButton>
          <ToggleButton value="keep_charge">Manter a cobrança com autorização</ToggleButton>
        </ToggleButtonGroup>
        <TextField label="Justificativa obrigatória" value={reason} multiline minRows={2}
          inputProps={{ maxLength: 140 }} onChange={event => onReason(event.target.value)} />
      </Stack>
    </DialogContent>
    <Stack direction="row" justifyContent="flex-end" gap={1} sx={{ p: 2 }}>
      <Button onClick={onClose} disabled={busy}>Voltar</Button>
      <Button variant="contained" onClick={onConfirm} disabled={busy || reason.trim().length < 3}>
        Confirmar regularização
      </Button>
    </Stack>
  </Dialog>;
}
