import { Alert, Box, Button, Checkbox, Dialog, DialogContent, DialogTitle, FormControlLabel, List, ListItemButton,
  ListItemText, Radio, RadioGroup, Stack, TextField, ToggleButton, ToggleButtonGroup, Typography } from "@mui/material";
import { useState } from "react";
import { ApiError, formatCents } from "../../../shared/api/client";
import type { Order, OrdersApi } from "../../../features/orders/api";

type Mode = "bring" | "move";

/** Mensagem ao operador para as recusas do servidor ao unir ou mover. */
export function mergeMessage(error: unknown): string {
  if (!(error instanceof ApiError)) return "Não foi possível concluir. Tente novamente.";
  const known: Record<string, string> = {
    "required_field:reason": "Informe o motivo (3 a 140 letras).",
    order_not_open: "As duas comandas precisam estar abertas e no salão.",
    order_has_payments: "A comanda trazida já tem pagamento: quite ou estorne antes de unir.",
    order_has_discount: "A comanda trazida tem desconto: remova antes de unir.",
    card_payment_pending: "Há cobrança no cartão em andamento nessa comanda.",
    item_paid: "Um dos itens já foi pago por item e não pode mudar de comanda.",
    item_cancelled: "Um dos itens já foi cancelado.",
    "invalid_reference:item_ids": "Um dos itens não pertence a esta comanda.",
    "invalid_field:item_ids": "Escolha ao menos um item.",
  };
  if (error.status === 412) return "A comanda mudou enquanto você escolhia. Atualize e tente de novo.";
  return known[error.code] ?? "Não foi possível concluir. Tente novamente.";
}

const label = (order: Order) =>
  `Comanda ${order.number}${order.tab_name ? ` · ${order.tab_name}` : ""}` +
  `${order.table_identification ? ` · Mesa ${order.table_identification}` : ""} · ${formatCents(order.total_cents)}`;

/**
 * Unir comandas e mover itens (cartão-comanda). "Trazer outra comanda para esta": os itens dela passam
 * para a comanda do painel e a outra é encerrada sem cobrança. "Mover itens desta": só os escolhidos vão
 * para a comanda de destino. Sempre com motivo; nada é apagado.
 */
export function MergeDialog({ open, order, others, api, token, establishmentId, onClose, onDone }: {
  open: boolean; order: Order; others: Order[]; api: OrdersApi; token: string; establishmentId: string;
  onClose: () => void; onDone: (current: Order) => void;
}) {
  const [mode, setMode] = useState<Mode>("bring");
  const [otherId, setOtherId] = useState("");
  const [picked, setPicked] = useState<string[]>([]);
  const [reason, setReason] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  const candidates = others.filter(entry => entry.id !== order.id && entry.channel === "salon" && entry.status === "open");
  const movable = order.items.filter(item => item.kind === "product" && item.status !== "cancelled" &&
    item.paid_quantity === 0);
  const ready = otherId !== "" && reason.trim().length >= 3 && (mode === "bring" || picked.length > 0);

  function close() {
    setOtherId(""); setPicked([]); setReason(""); setError(""); setMode("bring");
    onClose();
  }

  async function confirm() {
    const other = candidates.find(entry => entry.id === otherId);
    if (!other || !ready) return;
    setBusy(true);
    setError("");
    try {
      const current = mode === "bring"
        ? await api.merge(token, establishmentId, order.id, order.version, other.id, other.version, reason.trim())
        : (await api.moveItems(token, establishmentId, order.id, order.version, other.id, other.version, picked,
          reason.trim())).source;
      onDone(current);
      close();
    } catch (cause) {
      setError(mergeMessage(cause));
    } finally {
      setBusy(false);
    }
  }

  return <Dialog open={open} onClose={busy ? undefined : close} fullWidth maxWidth="sm" aria-labelledby="merge-title">
    <DialogTitle id="merge-title">Unir / mover itens · Comanda {order.number}</DialogTitle>
    <DialogContent dividers>
      <Stack spacing={2}>
        <ToggleButtonGroup exclusive value={mode} onChange={(_, value: Mode | null) => { if (value) { setMode(value); setError(""); } }}
          size="small" fullWidth>
          <ToggleButton value="bring">Trazer outra comanda para esta</ToggleButton>
          <ToggleButton value="move">Mover itens desta</ToggleButton>
        </ToggleButtonGroup>
        <Typography variant="body2" color="text.secondary">
          {mode === "bring"
            ? "Os itens da comanda escolhida passam para esta, e ela é encerrada sem cobrança (o código do cartão dela fica livre)."
            : "Os itens marcados saem desta comanda e entram na comanda escolhida."}
        </Typography>
        {candidates.length === 0
          ? <Alert severity="info">Não há outra comanda aberta no salão.</Alert>
          : <RadioGroup value={otherId} onChange={event => setOtherId(event.target.value)}>
              <List dense disablePadding>
                {candidates.map(entry => <ListItemButton key={entry.id} onClick={() => setOtherId(entry.id)}
                  selected={otherId === entry.id}>
                  <Radio checked={otherId === entry.id} value={entry.id} />
                  <ListItemText primary={label(entry)} />
                </ListItemButton>)}
              </List>
            </RadioGroup>}
        {mode === "move" && <Box>
          <Typography sx={{ fontWeight: 700 }}>Itens a mover</Typography>
          {movable.length === 0 && <Typography color="text.secondary">Nenhum item movível nesta comanda.</Typography>}
          {movable.map(item => <FormControlLabel key={item.id} sx={{ display: "flex" }}
            control={<Checkbox checked={picked.includes(item.id)} onChange={(_, on) =>
              setPicked(on ? [...picked, item.id] : picked.filter(id => id !== item.id))} />}
            label={`${item.quantity}× ${item.description} · ${formatCents(item.total_cents)}`} />)}
        </Box>}
        <TextField label="Motivo" value={reason} onChange={event => setReason(event.target.value)} required
          inputProps={{ maxLength: 140 }} helperText="Fica registrado com o seu nome." />
        {error && <Alert severity="error" role="alert">{error}</Alert>}
        <Stack direction="row" justifyContent="flex-end" gap={1}>
          <Button onClick={close} disabled={busy} sx={{ minHeight: 48 }}>Cancelar</Button>
          <Button variant="contained" onClick={() => void confirm()} disabled={busy || !ready} sx={{ minHeight: 48 }}>
            {mode === "bring" ? "Unir comandas" : "Mover itens"}</Button>
        </Stack>
      </Stack>
    </DialogContent>
  </Dialog>;
}
