import { AddCircle, Lock, LockOpen, ReceiptLong, TableRestaurant } from "@mui/icons-material";
import { Alert, Box, Button, Chip, Paper, Stack, ToggleButton, ToggleButtonGroup, Typography, useMediaQuery } from "@mui/material";
import { useTheme } from "@mui/material/styles";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { useMemo, useState } from "react";
import { ApiError, apiBaseUrl, formatCents } from "../../../shared/api/client";
import type { MenuItem } from "../../../shared/api/client";
import { createCashApi } from "../../../features/cash/api";
import { createOrdersApi } from "../../../features/orders/api";
import type { Order, OrderItem, PaymentMethod } from "../../../features/orders/api";
import { pdvCatalogChannel } from "../../../features/catalog/channel";
import { useOperationsAuth } from "../AuthContext";
import { OperationsShell } from "../OperationsShell";
import type { OperationalModule } from "../moduleAccess";
import { StateView } from "../components/StateView";
import { CashDialog } from "./CashDialog";
import { ComandaDialog, comandaMessage } from "./ComandaDialog";
import { OrderPanel } from "./OrderPanel";
import { OrdersDialog } from "./OrdersDialog";
import { PaymentDialog } from "./PaymentDialog";
import { ProductGrid } from "./ProductGrid";
import { ProductOptionsDialog } from "./ProductOptionsDialog";
import { MergeDialog } from "./MergeDialog";
import { SplitDialog } from "./SplitDialog";
import { createPublicPanelApi } from "../../../features/publicPanel/api";
import { TrackingQrDialog } from "../../../features/publicPanel/TrackingQrDialog";

const fmtDateTime = (value: string | null) => value ? new Date(value).toLocaleString("pt-BR") : "—";

export function PdvPage({ module, theme, onToggleTheme }: {
  module: OperationalModule; theme: "light" | "dark"; onToggleTheme: () => void;
}) {
  const auth = useOperationsAuth();
  const themeMui = useTheme();
  const mobile = useMediaQuery(themeMui.breakpoints.down("md"));
  const queryClient = useQueryClient();
  const token = auth.token;
  const establishmentId = auth.establishmentId;
  const companyId = auth.selected?.company.id ?? "";
  const permissions = auth.contexts?.permissions ?? [];
  const { orderChannel, menuChannel } = pdvCatalogChannel();
  const baseUrl = apiBaseUrl(import.meta.env.VITE_API_BASE_URL);
  const ordersApi = useMemo(() => createOrdersApi(window.fetch.bind(window), baseUrl), [baseUrl]);
  const cashApi = useMemo(() => createCashApi(window.fetch.bind(window), baseUrl), [baseUrl]);
  const publicApi = useMemo(() => createPublicPanelApi(window.fetch.bind(window), baseUrl), [baseUrl]);
  const [order, setOrder] = useState<Order | null>(null);
  const [product, setProduct] = useState<MenuItem | null>(null);
  const [cashOpen, setCashOpen] = useState(false);
  const [cashClose, setCashClose] = useState(false);
  const [ordersOpen, setOrdersOpen] = useState(false);
  const [saleDialog, setSaleDialog] = useState<{ tableId: string } | null>(null);
  const [paymentOpen, setPaymentOpen] = useState(false);
  const [splitOpen, setSplitOpen] = useState(false);
  const [mergeOpen, setMergeOpen] = useState(false);
  const [mobileView, setMobileView] = useState<"catalog" | "order">("catalog");
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState<{ severity: "success" | "warning" | "error" | "info"; text: string } | null>(null);
  const [tracking, setTracking] = useState<{ url: string; code: string; orderId: string } | null>(null);

  const menu = useQuery({
    queryKey: ["pdv-menu", establishmentId, menuChannel],
    queryFn: () => auth.api.menuView(token ?? "", establishmentId, menuChannel),
    enabled: Boolean(token && establishmentId), staleTime: 60_000,
  });
  const cash = useQuery({
    queryKey: ["pdv-cash", establishmentId],
    queryFn: () => cashApi.current(token ?? "", establishmentId),
    enabled: Boolean(token && establishmentId), refetchInterval: 15_000,
    retry: (count, error) => error instanceof ApiError && error.status === 0 && count < 2,
  });
  const methods = useQuery({
    queryKey: ["pdv-methods", companyId],
    queryFn: () => ordersApi.paymentMethods(token ?? "", companyId),
    enabled: Boolean(token && companyId), staleTime: 60_000,
  });
  const active = useQuery({
    queryKey: ["pdv-orders", establishmentId],
    queryFn: () => ordersApi.list(token ?? "", establishmentId, { status: "active", limit: 200 }),
    enabled: Boolean(token && establishmentId), refetchInterval: 15_000,
    retry: (count, error) => error instanceof ApiError && error.status === 0 && count < 2,
  });
  const canTables = permissions.includes("floor.read");
  const rooms = useQuery({
    queryKey: ["pdv-rooms", establishmentId],
    queryFn: () => auth.api.rooms(token ?? "", establishmentId),
    enabled: Boolean(token && establishmentId && canTables),
  });
  const tables = useQuery({
    queryKey: ["pdv-tables", establishmentId],
    queryFn: () => auth.api.tables(token ?? "", establishmentId),
    enabled: Boolean(token && establishmentId && canTables),
  });

  const invalidateOrders = () => void queryClient.invalidateQueries({ queryKey: ["pdv-orders", establishmentId] });
  const invalidateCash = () => void queryClient.invalidateQueries({ queryKey: ["pdv-cash", establishmentId] });

  function failure(error: unknown, fallback: string) {
    setNotice({ severity: "error", text: error instanceof ApiError ? error.message : fallback });
  }

  async function refreshOrder(id = order?.id) {
    if (!token || !establishmentId || !id) return;
    try { setOrder(await ordersApi.read(token, establishmentId, id)); }
    catch (error) { failure(error, "Não foi possível atualizar a comanda."); }
  }

  /** Toda venda é uma comanda: pede o código do cartão (e, opcionalmente, a mesa) antes de abrir. */
  function openNewSale(tableId = "") {
    setOrdersOpen(false);
    setSaleDialog({ tableId });
  }

  async function confirmSale(code: string, tableId: string): Promise<string> {
    if (!token || !establishmentId) return "Sessão inválida. Entre novamente.";
    setBusy(true); setNotice(null);
    try {
      const created = await ordersApi.open(token, establishmentId, tableId
        ? { channel: "salon", table_id: tableId, tab_code: code } : { channel: orderChannel, tab_code: code });
      setOrder(created); setSaleDialog(null); setMobileView("order"); invalidateOrders();
      return "";
    } catch (error) {
      return error instanceof ApiError ? comandaMessage(error) : "Não foi possível abrir a comanda.";
    } finally { setBusy(false); }
  }

  async function selectOrder(id: string) {
    setBusy(true); setNotice(null);
    try { setOrder(await ordersApi.read(token ?? "", establishmentId, id)); setOrdersOpen(false); setMobileView("order"); }
    catch (error) { failure(error, "Não foi possível abrir a comanda."); }
    finally { setBusy(false); }
  }

  async function addChoice(choice: { quantity: number; note: string;
    selections: { optionId: string; quantity: number }[]; sizeId?: string }) {
    if (!token || !establishmentId || !order || !product) return;
    setBusy(true); setNotice(null);
    try {
      const updated = await ordersApi.addItem(token, establishmentId, order.id, {
        product_id: product.product_id, quantity: choice.quantity, note: choice.note,
        ...(choice.sizeId ? { size_id: choice.sizeId } : {}),
        options: choice.selections.map(item => ({ option_id: item.optionId, quantity: item.quantity })),
      });
      setOrder(updated); setProduct(null); invalidateOrders(); invalidateCash();
    } catch (error) { failure(error, "Não foi possível adicionar o item."); }
    finally { setBusy(false); }
  }

  async function sendOrder() {
    if (!token || !order) return;
    setBusy(true); setNotice(null);
    try { setOrder(await ordersApi.send(token, establishmentId, order.id)); invalidateOrders(); }
    catch (error) { failure(error, "Não foi possível enviar à produção."); }
    finally { setBusy(false); }
  }

  async function removeItem(item: OrderItem) {
    if (!token || !order) return;
    setBusy(true); setNotice(null);
    try { setOrder(await ordersApi.cancelItem(token, establishmentId, order.id, item.id, "Removido no PDV")); invalidateOrders(); }
    catch (error) { failure(error, "Não foi possível remover o item."); }
    finally { setBusy(false); }
  }

  async function changeQuantity(item: OrderItem, quantity: number) {
    if (!token || !order || item.status !== "pending") return;
    if (quantity <= 0) { await removeItem(item); return; }
    setBusy(true); setNotice(null);
    try {
      const updated = await ordersApi.changeItemQuantity(token, establishmentId, order.id, item.id,
        quantity, order.version);
      setOrder(updated);
      invalidateOrders();
    } catch (error) {
      await refreshOrder(order.id);
      failure(error, "Não foi possível alterar a quantidade. A comanda foi atualizada.");
    } finally { setBusy(false); }
  }

  async function issueTracking() {
    if (!token || !order) return;
    setBusy(true); setNotice(null);
    try {
      const issued = await publicApi.issueTracking(token, establishmentId, order.id);
      setTracking({ url: new URL(issued.path, window.location.origin).toString(), code: order.number.toString(),
        orderId: order.id });
    } catch (error) { failure(error, "Não foi possível gerar o link de rastreio."); }
    finally { setBusy(false); }
  }

  function cashChanged(message: string) {
    setNotice({ severity: "success", text: message });
    invalidateCash(); invalidateOrders();
  }

  function paymentUpdated(updated: Order) {
    setOrder(updated); invalidateOrders(); invalidateCash();
  }

  const mainItems = order?.items.filter(item => item.kind === "product" && item.status !== "cancelled") ?? [];
  const itemCount = mainItems.reduce((sum, item) => sum + item.quantity, 0);
  const cashSession = cash.data ?? null;
  const methodsData: PaymentMethod[] = methods.data ?? [];

  if (!token || !establishmentId) {
    return <StateView state="error" title="Estabelecimento indisponível">Entre novamente e escolha um estabelecimento.</StateView>;
  }

  return <OperationsShell module={module} theme={theme} onToggleTheme={onToggleTheme}
    headerExtra={<CashChip session={cashSession} onClick={() => { setCashClose(false); setCashOpen(true); }} />}>
    <Stack spacing={2}>
      <Box>
        <Typography variant="h1" sx={{ fontSize: { xs: 24, sm: 30 }, m: 0 }}>Ponto de venda</Typography>
        <Typography color="text.secondary">{auth.selected?.company.name} · {auth.selected?.unit.name}</Typography>
      </Box>
      <Paper variant="outlined" sx={{ p: 1, display: "flex", gap: 1, flexWrap: "wrap" }}>
        <Button startIcon={<AddCircle />} variant="contained" onClick={() => openNewSale()} disabled={busy}
          sx={{ minHeight: 48 }}>Nova venda</Button>
        <Button startIcon={<TableRestaurant />} onClick={() => setOrdersOpen(true)} disabled={busy}
          sx={{ minHeight: 48 }}>Mesas</Button>
        <Button startIcon={<ReceiptLong />} onClick={() => setOrdersOpen(true)} disabled={busy}
          sx={{ minHeight: 48 }}>Comandas</Button>
        <Box sx={{ flex: 1 }} />
        {cashSession ? <>
          <Button startIcon={<Lock />} onClick={() => { setCashClose(false); setCashOpen(true); }}
            disabled={busy} sx={{ minHeight: 48 }}>Caixa</Button>
          <Button onClick={() => { setCashClose(true); setCashOpen(true); }} disabled={busy}
            sx={{ minHeight: 48 }}>Fechar caixa</Button>
        </> : <Button startIcon={<LockOpen />} onClick={() => { setCashClose(false); setCashOpen(true); }}
          disabled={busy} sx={{ minHeight: 48 }}>Abrir caixa</Button>}
      </Paper>
      {notice && <Alert severity={notice.severity} onClose={() => setNotice(null)}>{notice.text}</Alert>}
      {cash.isError && <Alert severity="warning" action={<Button color="inherit" onClick={() => void cash.refetch()}>
        Tentar de novo</Button>}>Não foi possível consultar o caixa. O recebimento exige caixa aberto.</Alert>}
      {mobile && <ToggleButtonGroup fullWidth exclusive value={mobileView}
        onChange={(_, value: "catalog" | "order") => { if (value) setMobileView(value); }} aria-label="Catálogo ou comanda">
        <ToggleButton value="catalog">Catálogo</ToggleButton>
        <ToggleButton value="order">
          <Box component="span" sx={{ display: "flex", flexDirection: "column" }}>
            <span>Comanda{order ? ` · ${itemCount}` : ""}</span>
            {order && itemCount > 0 && <Box component="span" sx={{ fontSize: 12 }}>
              {formatCents(order.total_cents)}
            </Box>}
          </Box>
        </ToggleButton>
      </ToggleButtonGroup>}
      <Box sx={{ display: "grid", gap: 2, gridTemplateColumns: { xs: "1fr", lg: "minmax(0,1fr) 380px" } }}>
        {(!mobile || mobileView === "catalog") && <Box>
          {menu.isPending && <StateView state="loading" title="Carregando catálogo" />}
          {menu.isError && <StateView state="error" title="Catálogo indisponível" onRetry={() => void menu.refetch()}>
            {menu.error instanceof ApiError ? menu.error.message : "Não foi possível carregar o cardápio."}
          </StateView>}
          {menu.data && <ProductGrid items={menu.data.items} categories={[...new Set(menu.data.items.map(item => item.category))]}
            api={auth.api} token={token} companyId={companyId}
            onPick={item => {
              if (!order) {
                setNotice({ severity: "warning", text: "Abra uma nova venda ou escolha uma comanda antes de incluir produtos." });
                return;
              }
              setProduct(item);
            }} />}
        </Box>}
        {(!mobile || mobileView === "order") && <Box>
          <OrderPanel order={order} busy={busy} canTrack={permissions.includes("tracking.issue")} onNewSale={() => openNewSale()} onOpenOrders={() => setOrdersOpen(true)}
            onRefresh={() => void refreshOrder()} onSend={() => void sendOrder()} onRemove={item => void removeItem(item)}
            onQuantity={(item, quantity) => void changeQuantity(item, quantity)}
            onPay={() => order && setPaymentOpen(true)} onSplit={() => order && setSplitOpen(true)}
            onMerge={permissions.includes("orders.write") ? () => order && setMergeOpen(true) : undefined}
            onTracking={() => void issueTracking()} />
          {order && <Typography variant="body2" color="text.secondary" sx={{ mt: 1 }}>
            Aberta em {fmtDateTime(order.opened_at)} · Operador: {auth.contexts?.display_name}
          </Typography>}
        </Box>}
      </Box>
    </Stack>
    {product && <ProductOptionsDialog item={product} api={ordersApi} token={token} establishmentId={establishmentId}
      onClose={() => setProduct(null)} onConfirm={choice => void addChoice(choice)} />}
    <OrdersDialog open={ordersOpen} onClose={() => setOrdersOpen(false)} orders={active.data?.data ?? []}
      rooms={rooms.data?.data ?? []} tables={tables.data?.data ?? []} canOpenTable={permissions.includes("orders.write")}
      onSelectOrder={id => void selectOrder(id)} onOpenTable={id => openNewSale(id)} />
    <ComandaDialog open={saleDialog !== null} initialTableId={saleDialog?.tableId ?? ""} rooms={rooms.data?.data ?? []}
      tables={tables.data?.data ?? []} busy={busy} onClose={() => setSaleDialog(null)} onConfirm={confirmSale} />
    <CashDialog open={cashOpen} onClose={() => setCashOpen(false)} session={cashSession} methods={methodsData}
      api={cashApi} token={token} establishmentId={establishmentId} onChanged={cashChanged}
      initialTab={cashClose ? "close" : "session"} />
    {order && <PaymentDialog open={paymentOpen} order={order} methods={methodsData} cashOpen={cashSession !== null}
      canReadCustomers={permissions.includes("customers.read")} canRefund={permissions.includes("payments.refund")}
      api={ordersApi} token={token}
      establishmentId={establishmentId} companyId={companyId} onClose={() => setPaymentOpen(false)}
      onUpdate={paymentUpdated} onOpenCash={() => { setPaymentOpen(false); setCashClose(false); setCashOpen(true); }} />}
    {order && <SplitDialog open={splitOpen} order={order} api={ordersApi} token={token}
      establishmentId={establishmentId} onClose={() => setSplitOpen(false)} />}
    {order && <MergeDialog open={mergeOpen} order={order} others={active.data?.data ?? []} api={ordersApi}
      token={token ?? ""} establishmentId={establishmentId} onClose={() => setMergeOpen(false)}
      onDone={updated => { setOrder(updated); invalidateOrders(); }} />}
    {tracking && <TrackingQrDialog url={tracking.url} code={tracking.code} onClose={() => setTracking(null)}
      onPrint={token ? async () => {
        const printed = await publicApi.printTrackingReceipt(token, establishmentId, tracking.orderId,
          window.location.origin);
        const url = new URL(printed.tracking.path, window.location.origin).toString();
        setTracking(current => current ? { ...current, url } : current);
        return { url };
      } : undefined} />}
  </OperationsShell>;
}

function CashChip({ session, onClick }: { session: { expected_cents: number } | null; onClick: () => void }) {
  return <Chip icon={session ? <Lock /> : <LockOpen />} clickable onClick={onClick}
    color={session ? "success" : "warning"} variant={session ? "filled" : "outlined"}
    label={session ? `Caixa aberto · ${formatCents(session.expected_cents)}` : "Caixa fechado"}
    sx={{ minHeight: 48 }} />;
}
