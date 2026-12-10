import { Add, CallMerge, DeleteOutline, LockClock, Remove, Refresh, ReceiptLong, Send } from "@mui/icons-material";
import { Alert, Box, Button, Chip, Divider, IconButton, Paper, Stack, Typography } from "@mui/material";
import { formatCents } from "../../../shared/api/client";
import type { Order, OrderItem } from "../../../features/orders/api";
import { StateView } from "../components/StateView";

const statusLabel: Record<Order["status"], string> = {
  open: "Aberta", closing: "Em fechamento", paid: "Paga", cancelled: "Cancelada",
};

export function OrderPanel({ order, busy, canTrack, onNewSale, onOpenOrders, onRefresh, onSend, onRemove, onQuantity,
  onPay, onSplit, onMerge, onTracking }: {
  order: Order | null; busy: boolean; canTrack: boolean;
  onNewSale: () => void; onOpenOrders: () => void; onRefresh: () => void;
  onSend: () => void; onRemove: (item: OrderItem) => void; onQuantity: (item: OrderItem, quantity: number) => void;
  onPay: () => void; onSplit: () => void; onMerge?: () => void; onTracking: () => void;
}) {
  if (!order) {
    return <Paper variant="outlined" sx={{ p: 2, position: { lg: "sticky" }, top: { lg: 120 } }}>
      <StateView state="empty" title="Nenhuma comanda selecionada">
        Abra uma nova venda, escolha uma mesa ou recupere uma comanda em andamento.
      </StateView>
      <Stack spacing={1}>
        <Button variant="contained" onClick={onNewSale} sx={{ minHeight: 48 }}>Nova venda</Button>
        <Button variant="outlined" onClick={onOpenOrders} sx={{ minHeight: 48 }}>Abrir comandas</Button>
      </Stack>
    </Paper>;
  }

  const mains = order.items.filter(item => item.kind === "product");
  const pending = mains.filter(item => item.status === "pending");
  const paid = order.status === "paid";
  return <Paper variant="outlined" sx={{ p: 2, position: { lg: "sticky" }, top: { lg: 120 },
    display: "flex", flexDirection: "column", gap: 1.5, maxHeight: { lg: "calc(100vh - 140px)" } }}>
    <Stack direction="row" alignItems="flex-start" gap={1}>
      <Box sx={{ flex: 1, minWidth: 0 }}>
        <Typography sx={{ fontWeight: 800, fontSize: 20 }}>Comanda {order.tab_name ?? order.number}</Typography>
        <Typography variant="body2" color="text.secondary">
          {order.table_identification ? `Mesa ${order.table_identification}` : order.channel === "counter" ? "Balcão" : order.channel}
          {order.call_number ? ` · Senha ${order.call_number}` : ""}
        </Typography>
      </Box>
      <Chip size="small" label={statusLabel[order.status]} color={paid ? "success" : "default"} />
      <IconButton aria-label="Atualizar comanda" onClick={onRefresh} disabled={busy}><Refresh /></IconButton>
    </Stack>

    {order.commercial_pending_count > 0 && <Alert severity="warning">
      Há produção cancelada com cobrança pendente. Regularize no salão antes de fechar a comanda.
    </Alert>}
    {paid && <Alert severity="success">Comanda paga. Documento fiscal: {order.fiscal
      ? order.fiscal.status : "não emitido ou desativado"}.</Alert>}
    {order.fiscal && order.fiscal.status !== "authorized" && <Alert severity="warning">
      NFC-e {order.fiscal.status}. O pagamento comercial não foi desfeito.
    </Alert>}

    <Box sx={{ overflowY: "auto", pr: 0.5, flex: 1, minHeight: 80 }}>
      {mains.length === 0 ? <Typography color="text.secondary" sx={{ py: 3, textAlign: "center" }}>
        Nenhum item na comanda. Escolha produtos no catálogo.
      </Typography> : <Stack divider={<Divider flexItem />}>
        {mains.map(item => {
          const children = order.items.filter(child => child.parent_item_id === item.id && child.status !== "cancelled");
          const editable = item.status === "pending" && order.status === "open";
          return <Box key={item.id} sx={{ py: 1.25 }}>
            <Stack direction="row" gap={1} alignItems="flex-start">
              <Box sx={{ flex: 1, minWidth: 0 }}>
                <Typography sx={{ fontWeight: 700 }}>{item.description}</Typography>
                <Typography variant="body2" color="text.secondary">
                  {formatCents(item.unit_price_cents)} · {item.status === "pending" ? "Pendente" : "Enviado"}
                  {item.note ? ` · ${item.note}` : ""}
                </Typography>
                {children.map(child => <Typography key={child.id} variant="body2" color="text.secondary"
                  sx={{ pl: 1 }}>+ {child.quantity} × {child.description}</Typography>)}
              </Box>
              <Stack alignItems="flex-end" gap={0.25}>
                <Typography sx={{ fontWeight: 700, whiteSpace: "nowrap" }}>{formatCents(item.total_cents)}</Typography>
                {editable ? <Stack direction="row" alignItems="center">
                  <IconButton size="small" aria-label={`Diminuir ${item.description}`} disabled={busy}
                    onClick={() => onQuantity(item, item.quantity - 1)}><Remove fontSize="small" /></IconButton>
                  <Typography sx={{ minWidth: 24, textAlign: "center" }}>{item.quantity}</Typography>
                  <IconButton size="small" aria-label={`Aumentar ${item.description}`} disabled={busy}
                    onClick={() => onQuantity(item, item.quantity + 1)}><Add fontSize="small" /></IconButton>
                  <IconButton size="small" aria-label={`Remover ${item.description}`} disabled={busy}
                    onClick={() => onRemove(item)}><DeleteOutline fontSize="small" /></IconButton>
                </Stack> : <Stack direction="row" alignItems="center" gap={0.5} color="text.secondary">
                  <LockClock fontSize="inherit" /><Typography variant="body2">{item.quantity} ×</Typography>
                </Stack>}
              </Stack>
            </Stack>
          </Box>;
        })}
      </Stack>}
    </Box>

    <Divider />
    <Stack spacing={0.5}>
      <TotalLine label="Subtotal" value={order.subtotal_cents} />
      {order.service_fee_cents > 0 && <TotalLine label={`Taxa de serviço (${order.service_fee_bps / 100}%)`}
        value={order.service_fee_cents} />}
      {order.discount_cents > 0 && <Stack direction="row" justifyContent="space-between">
        <Typography color="text.secondary">Desconto</Typography>
        <Typography>- {formatCents(order.discount_cents)}</Typography>
      </Stack>}
      <Stack direction="row" justifyContent="space-between" alignItems="baseline">
        <Typography sx={{ fontWeight: 700 }}>Total</Typography>
        <Typography sx={{ fontWeight: 800, fontSize: 24 }}>{formatCents(order.total_cents)}</Typography>
      </Stack>
      {order.paid_cents > 0 && <TotalLine label="Recebido" value={order.paid_cents} />}
      {order.balance_cents > 0 && <Stack direction="row" justifyContent="space-between">
        <Typography color="warning.main" sx={{ fontWeight: 700 }}>Saldo</Typography>
        <Typography color="warning.main" sx={{ fontWeight: 800 }}>{formatCents(order.balance_cents)}</Typography>
      </Stack>}
    </Stack>

    <Stack gap={1}>
      <Button variant="outlined" startIcon={<Send />} disabled={busy || pending.length === 0 || order.status !== "open"}
        onClick={onSend} sx={{ minHeight: 48 }}>Enviar produção</Button>
      {onMerge && order.channel === "salon" && order.status === "open" && <Button variant="outlined"
        startIcon={<CallMerge />} disabled={busy} onClick={onMerge} sx={{ minHeight: 48 }}>
        Unir / mover itens</Button>}
      <Stack direction="row" gap={1}>
        <Button variant="outlined" startIcon={<ReceiptLong />} disabled={busy || order.balance_cents <= 0}
          onClick={onSplit} sx={{ minHeight: 48, flex: 1 }}>Dividir</Button>
        <Button variant="contained" disabled={busy || order.balance_cents <= 0 || order.status === "cancelled"}
          onClick={onPay} sx={{ minHeight: 48, flex: 1 }}>Receber</Button>
      </Stack>
    </Stack>
    <Stack direction="row" gap={1}>
      {order.channel !== "salon" && canTrack && <Button fullWidth onClick={onTracking} disabled={busy} sx={{ minHeight: 44 }}>
        Link de rastreio</Button>}
      <Button fullWidth onClick={onNewSale} disabled={busy} sx={{ minHeight: 44 }}>Nova venda</Button>
      <Button fullWidth onClick={onOpenOrders} disabled={busy} sx={{ minHeight: 44 }}>Comandas</Button>
    </Stack>
  </Paper>;
}

function TotalLine({ label, value }: { label: string; value: number }) {
  return <Stack direction="row" justifyContent="space-between">
    <Typography color="text.secondary">{label}</Typography>
    <Typography>{formatCents(value)}</Typography>
  </Stack>;
}
