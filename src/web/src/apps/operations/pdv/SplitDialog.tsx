import { Alert, Box, Button, Dialog, DialogContent, DialogTitle, Stack, TextField, Typography } from "@mui/material";
import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { formatCents } from "../../../shared/api/client";
import type { OrdersApi, Order } from "../../../features/orders/api";

export function SplitDialog({ open, order, api, token, establishmentId, onClose }: {
  open: boolean; order: Order; api: OrdersApi; token: string; establishmentId: string; onClose: () => void;
}) {
  const [parts, setParts] = useState(2);
  const valid = Number.isInteger(parts) && parts >= 2 && parts <= 99;
  const split = useQuery({
    queryKey: ["pdv-split", order.id, parts],
    queryFn: () => api.split(token, establishmentId, order.id, parts),
    enabled: open && valid,
  });
  return <Dialog open={open} onClose={onClose} fullWidth maxWidth="sm" aria-labelledby="split-title">
    <DialogTitle id="split-title">Dividir comanda {order.number}</DialogTitle>
    <DialogContent dividers>
      <Stack spacing={2}>
        <Alert severity="info">Esta é apenas uma simulação de divisão. Nenhum pagamento é registrado aqui.</Alert>
        <TextField label="Partes" type="number" value={parts} onChange={event => setParts(Number(event.target.value))}
          inputProps={{ min: 2, max: 99 }} sx={{ width: 160 }} error={!valid} />
        {split.isError && <Alert severity="error">Não foi possível calcular a divisão.</Alert>}
        {split.data && <Box>
          <Typography sx={{ fontWeight: 700, mb: 1 }}>Saldo restante</Typography>
          <Stack spacing={0.5}>
            {split.data.balance_parts.map((value, index) => <Stack key={index} direction="row" justifyContent="space-between">
              <Typography>Parte {index + 1}</Typography>
              <Typography sx={{ fontWeight: 700 }}>{formatCents(value)}</Typography>
            </Stack>)}
          </Stack>
          <Typography variant="body2" color="text.secondary" sx={{ mt: 2 }}>
            Total da comanda: {formatCents(split.data.total_cents)} · Saldo: {formatCents(split.data.balance_cents)}
          </Typography>
        </Box>}
        <Button onClick={onClose} sx={{ alignSelf: "flex-end", minHeight: 48 }}>Fechar</Button>
      </Stack>
    </DialogContent>
  </Dialog>;
}
