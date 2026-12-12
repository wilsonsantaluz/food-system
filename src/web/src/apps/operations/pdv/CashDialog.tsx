import { Close, LockOpen, MoveDown, MoveUp } from "@mui/icons-material";
import { Alert, Box, Button, Dialog, DialogContent, DialogTitle, Divider, IconButton, Stack, Tab, Tabs,
  TextField, Typography, useMediaQuery } from "@mui/material";
import { useTheme } from "@mui/material/styles";
import { useEffect, useState } from "react";
import { ApiError, formatCents } from "../../../shared/api/client";
import type { CashApi, CashSession } from "../../../features/cash/api";
import type { PaymentMethod } from "../../../features/orders/api";
import { inputCents } from "./money";

export function CashDialog({ open, onClose, session, methods, api, token, establishmentId, onChanged, initialTab = "session" }: {
  open: boolean; onClose: () => void; session: CashSession | null; methods: PaymentMethod[];
  api: CashApi; token: string; establishmentId: string; onChanged: (message: string) => void;
  initialTab?: "session" | "close";
}) {
  const theme = useTheme();
  const fullScreen = useMediaQuery(theme.breakpoints.down("sm"));
  const [tab, setTab] = useState<"session" | "close">("session");
  const [opening, setOpening] = useState("");
  const [note, setNote] = useState("");
  const [kind, setKind] = useState<"supply" | "withdrawal">("supply");
  const [movement, setMovement] = useState("");
  const [movementReason, setMovementReason] = useState("");
  const [counted, setCounted] = useState<Record<string, string>>({});
  const [closingNote, setClosingNote] = useState("");
  const [confirmingClose, setConfirmingClose] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [message, setMessage] = useState("");

  useEffect(() => {
    if (!open) return;
    setTab(initialTab); setOpening(""); setNote(""); setMovement(""); setMovementReason("");
    setCounted({}); setClosingNote(""); setConfirmingClose(false); setError(""); setMessage("");
  }, [open, session?.id, initialTab]);

  async function openCash() {
    const cents = inputCents(opening);
    if (cents === null) { setError("Informe um saldo inicial válido."); return; }
    setBusy(true); setError("");
    try {
      await api.open(token, establishmentId, cents, note.trim());
      onChanged("Caixa aberto.");
      onClose();
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : "Não foi possível abrir o caixa.");
    } finally { setBusy(false); }
  }

  async function addMovement() {
    if (!session) return;
    const cents = inputCents(movement);
    if (cents === null || cents <= 0) { setError("Informe um valor de movimento válido."); return; }
    if (movementReason.trim() === "") { setError("Informe o motivo do movimento."); return; }
    setBusy(true); setError("");
    try {
      await api.movement(token, establishmentId, session.id, kind, cents, movementReason.trim());
      setMovement(""); setMovementReason(""); setMessage("Movimento registrado.");
      onChanged("Movimento de caixa registrado.");
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : "Não foi possível registrar o movimento.");
    } finally { setBusy(false); }
  }

  async function closeCash() {
    if (!session) return;
    const values = methods.map(method => {
      const text = counted[method.id] ?? "";
      const cents = text.trim() === "" ? 0 : inputCents(text);
      return { method, cents };
    });
    if (values.some(item => item.cents === null)) { setError("Há um valor contado inválido."); return; }
    setBusy(true); setError("");
    try {
      await api.close(token, establishmentId, session.id, session.version,
        values.map(item => ({ payment_method_id: item.method.id, amount_cents: item.cents ?? 0 })), closingNote.trim());
      onChanged("Caixa fechado.");
      onClose();
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : "Não foi possível fechar o caixa.");
    } finally { setBusy(false); }
  }

  return <Dialog open={open} onClose={busy ? undefined : onClose} fullWidth maxWidth="md" fullScreen={fullScreen}
    aria-labelledby="cash-title">
    <DialogTitle id="cash-title" sx={{ pr: 6 }}>
      Caixa do operador
      <IconButton aria-label="Fechar" onClick={onClose} disabled={busy} sx={{ position: "absolute", right: 8, top: 8 }}>
        <Close />
      </IconButton>
    </DialogTitle>
    <DialogContent dividers sx={{ minHeight: 0 }}>
      {!session ? <Stack spacing={2}>
        <Alert severity="info">Não há caixa aberto. O recebimento exige o caixa do próprio operador.</Alert>
        {error && <Alert severity="error" role="alert">{error}</Alert>}
        <TextField label="Saldo inicial (R$)" value={opening} onChange={event => setOpening(event.target.value)}
          inputMode="decimal" autoFocus />
        <TextField label="Observação de abertura" value={note} onChange={event => setNote(event.target.value)}
          inputProps={{ maxLength: 140 }} />
        <Button variant="contained" startIcon={<LockOpen />} onClick={() => void openCash()} disabled={busy}
          sx={{ minHeight: 48 }}>Abrir caixa</Button>
      </Stack> : <>
        <Stack direction={{ xs: "column", sm: "row" }} justifyContent="space-between" gap={1} sx={{ mb: 2 }}>
          <Box>
            <Typography sx={{ fontWeight: 800, fontSize: 20 }}>Caixa aberto</Typography>
            <Typography color="text.secondary">Abertura {session.opened_at} · {formatCents(session.opening_cents)}</Typography>
          </Box>
          <Box textAlign={{ sm: "right" }}>
            <Typography variant="body2" color="text.secondary">Esperado</Typography>
            <Typography sx={{ fontWeight: 800, fontSize: 22 }}>{formatCents(session.expected_cents)}</Typography>
          </Box>
        </Stack>
        <Tabs value={tab} onChange={(_, value: "session" | "close") => setTab(value)} sx={{ mb: 2 }}>
          <Tab value="session" label="Movimentações" />
          <Tab value="close" label="Fechamento" />
        </Tabs>
        {error && <Alert severity="error" role="alert" sx={{ mb: 2 }}>{error}</Alert>}
        {message && <Alert severity="success" sx={{ mb: 2 }}>{message}</Alert>}
        {tab === "session" && <Stack spacing={2}>
          <Box sx={{ display: "grid", gridTemplateColumns: { xs: "1fr", sm: "1fr 1fr" }, gap: 1 }}>
            <TextField select label="Tipo" value={kind} onChange={event => setKind(event.target.value as "supply" | "withdrawal")}
              SelectProps={{ native: true }}>
              <option value="supply">Suprimento</option>
              <option value="withdrawal">Sangria</option>
            </TextField>
            <TextField label="Valor (R$)" value={movement} onChange={event => setMovement(event.target.value)}
              inputMode="decimal" />
            <TextField label="Motivo" value={movementReason} onChange={event => setMovementReason(event.target.value)}
              inputProps={{ maxLength: 255 }} sx={{ gridColumn: { sm: "1 / -1" } }} />
          </Box>
          <Button variant="outlined" onClick={() => void addMovement()} disabled={busy}
            startIcon={kind === "supply" ? <MoveUp /> : <MoveDown />} sx={{ minHeight: 48, alignSelf: "flex-start" }}>
            Registrar {kind === "supply" ? "suprimento" : "sangria"}
          </Button>
          <Divider />
          <Typography sx={{ fontWeight: 700 }}>Movimentos</Typography>
          {session.movements.length === 0 ? <Typography color="text.secondary">Nenhum movimento registrado.</Typography>
            : <Stack spacing={1}>
              {session.movements.map(item => <Stack key={item.id} direction="row" justifyContent="space-between" gap={1}>
                <Box>
                  <Typography>{item.kind === "supply" ? "Suprimento" : item.kind === "withdrawal" ? "Sangria"
                    : item.kind === "payment" ? "Recebimento" : "Troco"}
                    {item.order_number ? ` · comanda ${item.order_number}` : ""}</Typography>
                  <Typography variant="body2" color="text.secondary">{item.reason ?? item.method_description ?? ""}</Typography>
                </Box>
                <Typography sx={{ fontWeight: 700 }}>{formatCents(item.amount_cents)}</Typography>
              </Stack>)}
            </Stack>}
        </Stack>}
        {tab === "close" && <Stack spacing={2}>
          <Alert severity="info">Confira o valor contado por forma. O esperado é apenas referência; a diferença é gravada no fechamento.</Alert>
          <Box sx={{ display: "grid", gridTemplateColumns: { xs: "1fr", sm: "repeat(2,minmax(0,1fr))" },
            columnGap: 2, rowGap: 1 }}>
            {methods.map(method => {
              const total = session.totals.find(item => item.payment_method_id === method.id);
              return <Box key={method.id} sx={{ display: "grid",
                gridTemplateColumns: "minmax(0,1fr) minmax(112px,42%)", alignItems: "center", gap: 1, minWidth: 0 }}>
                <Box sx={{ minWidth: 0 }}>
                  <Typography sx={{ fontWeight: 700 }}>{method.description}</Typography>
                  <Typography variant="body2" color="text.secondary" noWrap>
                    Esperado {formatCents(total?.expected_cents ?? 0)}
                  </Typography>
                </Box>
                <TextField size="small" label="Contado (R$)" value={counted[method.id] ?? ""}
                  onChange={event => setCounted(current => ({ ...current, [method.id]: event.target.value }))}
                  inputMode="decimal" fullWidth />
              </Box>;
            })}
          </Box>
          <TextField size="small" label="Observação do fechamento" value={closingNote}
            onChange={event => setClosingNote(event.target.value)} inputProps={{ maxLength: 140 }} />
          {confirmingClose
            ? <Alert severity="warning" action={<Stack direction="row" gap={1}>
              <Button color="inherit" size="small" onClick={() => setConfirmingClose(false)} disabled={busy}>Voltar</Button>
              <Button color="inherit" size="small" onClick={() => void closeCash()} disabled={busy}>
                Confirmar fechamento
              </Button>
            </Stack>}>
              Confirme o fechamento do caixa. A diferença entre contado e esperado será gravada.
            </Alert>
            : <Button variant="contained" color="warning" onClick={() => setConfirmingClose(true)} disabled={busy}
              sx={{ minHeight: 48 }}>Fechar caixa</Button>}
        </Stack>}
      </>}
    </DialogContent>
  </Dialog>;
}
