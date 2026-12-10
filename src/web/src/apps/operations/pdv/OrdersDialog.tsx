import { Close, Groups, ReceiptLong } from "@mui/icons-material";
import { Box, Button, Chip, Dialog, DialogContent, DialogTitle, IconButton, Stack, Tab, Tabs, Typography,
  useMediaQuery } from "@mui/material";
import { useTheme } from "@mui/material/styles";
import { useState } from "react";
import { formatCents } from "../../../shared/api/client";
import type { DiningTable, Room } from "../../../shared/api/client";
import type { Order } from "../../../features/orders/api";
import { StateView } from "../components/StateView";

const statusLabel: Record<Order["status"], string> = {
  open: "Aberta", closing: "Em fechamento", paid: "Paga", cancelled: "Cancelada",
};

export function OrdersDialog({ open, onClose, orders, rooms, tables, canOpenTable, onSelectOrder, onOpenTable }: {
  open: boolean; onClose: () => void; orders: Order[]; rooms: Room[]; tables: DiningTable[];
  canOpenTable: boolean; onSelectOrder: (id: string) => void; onOpenTable: (tableId: string) => void;
}) {
  const theme = useTheme();
  const fullScreen = useMediaQuery(theme.breakpoints.down("sm"));
  const [tab, setTab] = useState<"orders" | "tables">("orders");
  const [tableFilter, setTableFilter] = useState("");
  const ordersByTable = new Map<string, Order[]>();
  for (const order of orders) if (order.table_id) ordersByTable.set(order.table_id, [...(ordersByTable.get(order.table_id) ?? []), order]);
  const visibleOrders = tableFilter ? orders.filter(order => order.table_id === tableFilter) : orders;
  const filterTable = tables.find(table => table.id === tableFilter);

  return <Dialog open={open} onClose={onClose} fullWidth maxWidth="md" fullScreen={fullScreen}>
    <DialogTitle sx={{ pr: 6 }}>
      Comandas e mesas
      <IconButton aria-label="Fechar" onClick={onClose} sx={{ position: "absolute", right: 8, top: 8 }}>
        <Close />
      </IconButton>
    </DialogTitle>
    <Tabs value={tab} onChange={(_, value: "orders" | "tables") => setTab(value)} aria-label="Comandas ou mesas">
      <Tab value="orders" label="Comandas" icon={<ReceiptLong />} iconPosition="start" />
      <Tab value="tables" label="Mesas" icon={<Groups />} iconPosition="start" />
    </Tabs>
    <DialogContent dividers>
      {tab === "orders" && tableFilter && <Chip sx={{ mb: 1 }} label={`Mesa ${filterTable?.identification ?? ""}`} onDelete={() => setTableFilter("")} />}
      {tab === "orders" && (visibleOrders.length === 0
        ? <StateView state="empty" title="Nenhuma comanda em andamento">
          Abra uma nova venda ou inicie uma mesa.
        </StateView>
        : <Stack spacing={1}>
          {visibleOrders.map(order => <Button key={order.id} onClick={() => onSelectOrder(order.id)} variant="outlined"
            sx={{ minHeight: 64, justifyContent: "space-between", textAlign: "left", gap: 1, flexWrap: "wrap" }}>
            <Box>
              <Typography sx={{ fontWeight: 800 }}>Comanda {order.tab_name ?? order.number}</Typography>
              <Typography variant="body2" color="text.secondary">
                {order.table_identification ? `Mesa ${order.table_identification}` : order.channel === "counter" ? "Balcão" : order.channel}
                {order.call_number ? ` · Senha ${order.call_number}` : ""}
              </Typography>
            </Box>
            <Stack direction="row" gap={1} alignItems="center">
              <Chip size="small" label={statusLabel[order.status]} />
              <Typography sx={{ fontWeight: 800 }}>{formatCents(order.balance_cents > 0 ? order.balance_cents : order.total_cents)}</Typography>
            </Stack>
          </Button>)}
        </Stack>)}
      {tab === "tables" && (!canOpenTable
        ? <StateView state="empty" title="Sem acesso às mesas">
          Seu perfil não tem permissão para consultar ou abrir mesas.
        </StateView>
        : rooms.length === 0
          ? <StateView state="empty" title="Nenhum ambiente cadastrado">
            Cadastre ambientes e mesas no administrativo.
          </StateView>
          : <Stack spacing={2}>
            {rooms.filter(room => room.active).sort((a, b) => a.position - b.position).map(room => {
              const roomTables = tables.filter(table => table.active && table.room_id === room.id)
                .sort((a, b) => a.position - b.position);
              return <Box key={room.id}>
                <Typography component="h3" sx={{ fontWeight: 700, mb: 1 }}>{room.name}</Typography>
                <Box sx={{ display: "grid", gap: 1, gridTemplateColumns: "repeat(auto-fill,minmax(min(150px,100%),1fr))" }}>
                  {roomTables.map(table => {
                    const onTable = ordersByTable.get(table.id) ?? [];
                    const order = onTable[0];
                    return <Button key={table.id} variant={order ? "contained" : "outlined"}
                      color={order ? "primary" : "inherit"}
                      onClick={() => {
                        if (onTable.length === 0) onOpenTable(table.id);
                        else if (onTable.length === 1) onSelectOrder(order.id);
                        else { setTableFilter(table.id); setTab("orders"); }
                      }}
                      disabled={!order && !canOpenTable}
                      sx={{ minHeight: 88, flexDirection: "column", gap: 0.5 }}>
                      <Typography sx={{ fontWeight: 800, fontSize: 18 }}>{table.identification}</Typography>
                      <Typography variant="body2">{onTable.length === 0 ? "Livre" : onTable.length === 1
                        ? `Comanda ${order.tab_name ?? order.number}` : `${onTable.length} comandas`}</Typography>
                      {order && <Typography variant="body2">{formatCents(onTable.reduce((sum, item) => sum + item.balance_cents, 0))}</Typography>}
                    </Button>;
                  })}
                </Box>
              </Box>;
            })}
          </Stack>)}
    </DialogContent>
  </Dialog>;
}
