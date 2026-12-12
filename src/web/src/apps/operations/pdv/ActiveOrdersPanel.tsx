import { Box, Chip, List, ListItemButton, Paper, Stack, Typography } from "@mui/material";
import { formatCents } from "../../../shared/api/client";
import type { Order } from "../../../features/orders/api";
import { StateView } from "../components/StateView";

const statusLabel: Record<Order["status"], string> = {
  open: "Aberta", closing: "Em fechamento", paid: "Paga", cancelled: "Cancelada",
};

export function ActiveOrdersPanel({ orders, selectedId, busy, loading, onSelect }: {
  orders: Order[]; selectedId: string | null; busy: boolean; loading: boolean; onSelect: (id: string) => void;
}) {
  return <Paper variant="outlined" sx={{ p: 1.5, minWidth: 0 }}>
    <Stack direction="row" alignItems="center" justifyContent="space-between" gap={1} sx={{ mb: 1 }}>
      <Typography sx={{ fontWeight: 800, fontSize: 18 }}>Comandas em andamento</Typography>
      <Chip size="small" label={orders.length} aria-label={`${orders.length} comandas em andamento`} />
    </Stack>
    {loading ? <StateView state="loading" title="Carregando comandas" />
      : orders.length === 0 ? <StateView state="empty" title="Nenhuma comanda em andamento">
        Inicie uma nova venda ou consulte mesas e comandas na barra acima.
      </StateView> : <List disablePadding aria-label="Comandas em andamento"
        sx={{ maxHeight: { lg: "calc(100dvh - 220px)" }, overflowY: { lg: "auto" } }}>
        {orders.map(order => <ListItemButton key={order.id} selected={order.id === selectedId}
          disabled={busy} onClick={() => onSelect(order.id)}
          sx={{ minHeight: 60, px: 1, borderBottom: 1, borderColor: "divider", gap: 1 }}>
          <Box sx={{ flex: 1, minWidth: 0 }}>
            <Typography sx={{ fontWeight: 700 }} noWrap>
              Comanda {order.tab_name ?? order.number}
              {order.table_identification ? ` · Mesa ${order.table_identification}` : ""}
            </Typography>
            <Typography variant="body2" color="text.secondary" noWrap>
              {order.channel === "counter" ? "Balcão" : order.channel}
              {order.call_number ? ` · Senha ${order.call_number}` : ""}
            </Typography>
          </Box>
          <Stack alignItems="flex-end" spacing={0.25}>
            <Chip size="small" label={statusLabel[order.status]} />
            <Typography variant="body2" sx={{ fontWeight: 700, whiteSpace: "nowrap" }}>
              {formatCents(order.balance_cents > 0 ? order.balance_cents : order.total_cents)}
            </Typography>
          </Stack>
        </ListItemButton>)}
      </List>}
  </Paper>;
}
