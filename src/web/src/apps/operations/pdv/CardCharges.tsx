// Cobrança na maquininha dentro do recebimento. Fechar a janela não cancela nada: a cobrança
// continua no servidor e reaparece aqui.
import { CreditScore } from "@mui/icons-material";
import { Alert, Box, Button, MenuItem, Stack, TextField, Typography } from "@mui/material";
import { useEffect, useRef, useState } from "react";
import { ApiError, formatCents, friendlyError } from "../../../shared/api/client";
import { cardApi, cardStatusLabel, cardWorking } from "../../../features/payments/api";
import type { CardPayment, CardSettings } from "../../../features/payments/api";

export function useCardPayments({ open, token, establishmentId, orderId, onRecorded }: {
  open: boolean; token: string; establishmentId: string; orderId: string; onRecorded: () => void;
}) {
  const [options, setOptions] = useState<CardSettings | null>(null);
  const [charges, setCharges] = useState<CardPayment[]>([]);
  const recorded = useRef(new Set<string>());
  const notify = useRef(onRecorded);
  notify.current = onRecorded;

  useEffect(() => {
    if (!open) return;
    let alive = true;
    // Sem integração (ou sem acesso a ela) a tela continua como recebimento manual.
    cardApi.options(token, establishmentId).then(value => { if (alive) setOptions(value); })
      .catch(() => { if (alive) setOptions(null); });
    cardApi.list(token, establishmentId, orderId).then(value => {
      if (!alive) return;
      recorded.current = new Set(value.filter(item => item.status === "recorded").map(item => item.id));
      setCharges(value);
    }).catch(() => { if (alive) setCharges([]); });
    return () => { alive = false; };
  }, [open, token, establishmentId, orderId]);

  function put(charge: CardPayment) {
    setCharges(current => current.some(item => item.id === charge.id)
      ? current.map(item => item.id === charge.id ? charge : item) : [charge, ...current]);
    if (charge.status === "recorded" && !recorded.current.has(charge.id)) {
      recorded.current.add(charge.id);
      notify.current();
    }
    if (charge.status === "refunded" && recorded.current.delete(charge.id)) notify.current();
  }

  const working = charges.filter(item => cardWorking(item.status)).map(item => item.id).join(",");
  useEffect(() => {
    if (!open || !working) return;
    const timer = window.setInterval(() => {
      for (const id of working.split(","))
        cardApi.command(token, establishmentId, id, "sync").then(put).catch(() => { /* próxima passada */ });
    }, 2500);
    return () => window.clearInterval(timer);
  }, [open, working, token, establishmentId]);

  const integrated = (methodId: string) => options?.enabled
    ? options.methods?.find(item => item.payment_method_id === methodId) : undefined;
  return { options, charges, put, integrated };
}

export function CardChargeForm({ cards, token, establishmentId, orderId, methodId, amountCents, balanceCents, note,
  disabled }: {
  cards: ReturnType<typeof useCardPayments>; token: string; establishmentId: string; orderId: string;
  methodId: string; amountCents: number | null; balanceCents: number; note: string; disabled: boolean;
}) {
  const terminals = (cards.options?.terminals ?? []).filter(item => item.active);
  const [terminalId, setTerminalId] = useState("");
  const [installments, setInstallments] = useState(1);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  // A mesma chave é reusada até o servidor responder: repetir não cobra duas vezes.
  const key = useRef("");
  const terminal = terminalId || terminals[0]?.id || "";
  const credit = cards.integrated(methodId)?.kind === "CREDIT";
  useEffect(() => { key.current = ""; }, [methodId, amountCents, terminal, installments]);

  async function charge() {
    if (amountCents === null || busy) return;
    setBusy(true); setError("");
    key.current ||= `card-${crypto.randomUUID()}`;
    try {
      cards.put(await cardApi.start(token, establishmentId, orderId, {
        payment_method_id: methodId, terminal_id: terminal, amount_cents: amountCents,
        installments: credit ? installments : 1, idempotency_key: key.current,
        ...(note.trim() ? { note: note.trim() } : {}),
      }));
      key.current = "";
    } catch (failure) {
      setError(failure instanceof ApiError
        ? (failure.status === 0 ? "Sem resposta do servidor. Tente de novo: a cobrança não será duplicada." : failure.message)
        : "Não foi possível cobrar.");
    } finally { setBusy(false); }
  }

  return <Stack spacing={2}>
    {cards.options?.environment === "simulation" &&
      <Alert severity="warning">SIMULAÇÃO — SEM VALIDADE FINANCEIRA.</Alert>}
    <Stack direction={{ xs: "column", sm: "row" }} gap={1}>
      <TextField select label="Maquininha" value={terminal} onChange={event => setTerminalId(event.target.value)}
        sx={{ flex: 2 }}>
        {terminals.map(item => <MenuItem key={item.id} value={item.id}>{item.name}</MenuItem>)}
      </TextField>
      {credit && <TextField select label="Parcelas" value={installments}
        onChange={event => setInstallments(Number(event.target.value))} sx={{ flex: 1 }}>
        {Array.from({ length: 12 }, (_, index) => <MenuItem key={index} value={index + 1}>{index + 1}x</MenuItem>)}
      </TextField>}
    </Stack>
    {error && <Alert severity="error" role="alert">{error}</Alert>}
    <Button variant="contained" size="large" startIcon={<CreditScore />} sx={{ minHeight: 52 }}
      disabled={disabled || busy || !terminal || amountCents === null || amountCents <= 0 || amountCents > balanceCents}
      onClick={() => void charge()}>
      {busy ? "Enviando..." : "Cobrar na maquininha"}
    </Button>
  </Stack>;
}

export function CardChargeList({ cards, token, establishmentId, canRefund }: {
  cards: ReturnType<typeof useCardPayments>; token: string; establishmentId: string; canRefund: boolean;
}) {
  const [error, setError] = useState("");
  if (cards.charges.length === 0) return null;

  async function run(id: string, verb: "sync" | "cancel" | "record" | "refund") {
    if (verb === "refund" && !window.confirm("Estornar na maquininha? O recebimento é desfeito e a NFC-e, se houver, é cancelada.")) return;
    setError("");
    try {
      cards.put(await cardApi.command(token, establishmentId, id, verb));
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : "Não foi possível concluir.");
    }
  }

  return <Box component="section" aria-label="Cobranças na maquininha">
    <Typography sx={{ fontWeight: 700, mb: 1 }}>Cobranças na maquininha</Typography>
    {error && <Alert severity="error" role="alert" sx={{ mb: 1 }}>{error}</Alert>}
    <Stack spacing={1}>
      {cards.charges.map(item => <Box key={item.id} sx={{ border: 1, borderColor: "divider", borderRadius: 2, p: 1.5 }}>
        <Stack direction="row" justifyContent="space-between" gap={1}>
          <Typography sx={{ fontWeight: 700 }}>{item.method_description} · {item.terminal_name}</Typography>
          <Typography>{formatCents(item.amount_cents)}</Typography>
        </Stack>
        <Typography variant="body2" role="status">
          {cardStatusLabel[item.status]}{item.reason ? ` — ${friendlyError(409, item.reason)}` : ""}
        </Typography>
        <Stack direction="row" gap={1} flexWrap="wrap">
          {(cardWorking(item.status) || (item.status === "refunded" && item.reason)) && <Button onClick={() => void run(item.id, "sync")}>Consultar</Button>}
          {item.status === "pending" && <Button color="error" onClick={() => void run(item.id, "cancel")}>Cancelar cobrança</Button>}
          {item.status === "approved" && <Button variant="contained" onClick={() => void run(item.id, "record")}>Lançar no meu caixa</Button>}
          {canRefund && (item.status === "approved" || item.status === "recorded") &&
            <Button color="error" onClick={() => void run(item.id, "refund")}>Estornar</Button>}
        </Stack>
      </Box>)}
    </Stack>
  </Box>;
}
