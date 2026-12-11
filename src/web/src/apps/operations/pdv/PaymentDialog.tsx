import { Close, CreditCard, PersonSearch, PointOfSale } from "@mui/icons-material";
import { Alert, Box, Button, Chip, Dialog, DialogActions, DialogContent, DialogTitle, Divider, IconButton,
  Stack, Switch, TextField, Typography, useMediaQuery } from "@mui/material";
import { useTheme } from "@mui/material/styles";
import { useQuery } from "@tanstack/react-query";
import { useEffect, useMemo, useRef, useState } from "react";
import { ApiError, formatCents } from "../../../shared/api/client";
import type { OrdersApi, CustomerOption, Order, PaymentMethod } from "../../../features/orders/api";
import { centsInput, inputCents } from "./money";
import { CardChargeForm, CardChargeList, useCardPayments } from "./CardCharges";

const fiscalLabel: Record<string, string> = {
  authorized: "Autorizada", pending: "Pendente", contingency: "Em contingência", rejected: "Rejeitada",
  denied: "Denegada", cancelled: "Cancelada", open: "Aberta",
};

function newKey(): string {
  return `pdv-${crypto.randomUUID()}`;
}

export function PaymentDialog({ open, order, methods, cashOpen, canReadCustomers, api, token, establishmentId,
  companyId, canRefund = false, onClose, onUpdate, onOpenCash }: {
  canRefund?: boolean;
  open: boolean; order: Order; methods: PaymentMethod[]; cashOpen: boolean; canReadCustomers: boolean;
  api: OrdersApi; token: string; establishmentId: string; companyId: string;
  onClose: () => void; onUpdate: (order: Order) => void; onOpenCash: () => void;
}) {
  const theme = useTheme();
  const fullScreen = useMediaQuery(theme.breakpoints.down("sm"));
  const [methodId, setMethodId] = useState("");
  const [amount, setAmount] = useState("");
  const [reference, setReference] = useState("");
  const [note, setNote] = useState("");
  const [customer, setCustomer] = useState<CustomerOption | null>(null);
  const [customerSearch, setCustomerSearch] = useState("");
  const [serviceFee, setServiceFee] = useState(order.service_fee_bps > 0);
  const [discount, setDiscount] = useState("");
  const [discountReason, setDiscountReason] = useState("");
  const [busy, setBusy] = useState(false);
  const submitting = useRef(false);
  const [error, setError] = useState("");
  const [pendingKey, setPendingKey] = useState("");
  const [message, setMessage] = useState("");

  const method = methods.find(item => item.id === methodId) ?? null;
  const cards = useCardPayments({ open, token, establishmentId, orderId: order.id,
    onRecorded: () => void api.read(token, establishmentId, order.id).then(onUpdate).catch(() => undefined) });
  const integrated = method !== null && cards.integrated(method.id) !== undefined;
  const manual = !integrated || !cards.options?.block_manual;
  const amountCents = inputCents(amount);
  const discountCents = discount.trim() === "" ? 0 : inputCents(discount);
  const isOpen = order.status === "open";
  const canPay = order.status === "closing" && method !== null && amountCents !== null && amountCents > 0 &&
    (method.allows_change || amountCents <= order.balance_cents) && (!method.requires_reference || reference.trim() !== "") &&
    (!method.on_account || customer !== null) && cashOpen && !busy;
  const changePreview = method?.allows_change && amountCents !== null && amountCents > order.balance_cents
    ? amountCents - order.balance_cents : 0;

  useEffect(() => {
    setMethodId("");
    setReference("");
    setCustomer(null);
    setError("");
    setMessage("");
    setPendingKey("");
  }, [order.id]);

  useEffect(() => {
    setAmount(order.balance_cents > 0 ? centsInput(order.balance_cents) : "");
  }, [order.balance_cents]);

  const customers = useQuery({
    queryKey: ["pdv-customers", companyId, customerSearch],
    queryFn: () => api.customers(token, companyId, customerSearch),
    enabled: open && method?.on_account === true && canReadCustomers && customerSearch.trim().length >= 2,
  });
  const availableMethods = useMemo(() => methods.filter(item => item.active), [methods]);

  async function closeOrder() {
    if (submitting.current) return;
    if (discountCents === null) { setError("Informe um desconto válido."); return; }
    if (discountCents > 0 && discountReason.trim().length < 3) {
      setError("Informe o motivo do desconto (mínimo 3 caracteres).");
      return;
    }
    submitting.current = true;
    setBusy(true); setError(""); setMessage("");
    try {
      const updated = await api.close(token, establishmentId, order.id,
        { service_fee: serviceFee, discount_cents: discountCents, discount_reason: discountReason.trim() }, order.version);
      onUpdate(updated);
      setMessage("Comanda em fechamento. Confirme o recebimento.");
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : "Não foi possível fechar a comanda.");
    } finally { submitting.current = false; setBusy(false); }
  }

  async function receive() {
    if (submitting.current || !method || amountCents === null) return;
    submitting.current = true;
    setBusy(true); setError(""); setMessage("");
    const key = pendingKey || newKey();
    try {
      let updated: Order;
      try {
        updated = await api.pay(token, establishmentId, order.id, {
          payment_method_id: method.id, amount_cents: amountCents, reference: reference.trim(),
          note: note.trim(), customer_id: method.on_account ? customer?.id : undefined, idempotency_key: key,
        });
      } catch (failure) {
        if (failure instanceof ApiError && failure.status === 0) {
          // Timeout de rede em operação financeira: confirma o estado real antes de reenviar.
          const current = await api.read(token, establishmentId, order.id);
          const registered = current.paid_cents > order.paid_cents ||
            current.payments.length > order.payments.length;
          if (!registered) {
            setPendingKey(key);
            throw new ApiError(0, "payment_unconfirmed");
          }
          updated = current;
        } else {
          throw failure;
        }
      }
      setPendingKey("");
      onUpdate(updated);
      setAmount(updated.balance_cents > 0 ? centsInput(updated.balance_cents) : "");
      setReference(""); setNote(""); setCustomer(null);
      setMessage(updated.balance_cents <= 0 ? "Recebimento concluído." : "Pagamento registrado. Ainda há saldo.");
    } catch (failure) {
      setError(failure instanceof ApiError
        ? (failure.status === 0 ? "Não foi possível confirmar o pagamento. Use a mesma tentativa ao tentar de novo."
          : failure.message)
        : "Não foi possível registrar o pagamento.");
    } finally { submitting.current = false; setBusy(false); }
  }

  return <Dialog open={open} onClose={busy ? undefined : onClose} fullWidth maxWidth="sm" fullScreen={fullScreen}
    aria-labelledby="payment-title">
    <DialogTitle id="payment-title" sx={{ pr: 6, py: 1.5, fontSize: 18, fontWeight: 700 }}>
      Recebimento · comanda {order.number}
      <IconButton aria-label="Fechar" onClick={onClose} disabled={busy} sx={{ position: "absolute", right: 8, top: 8 }}>
        <Close />
      </IconButton>
    </DialogTitle>
    <DialogContent dividers sx={{ py: 1.5 }}>
      <Stack spacing={1.5}>
        <Box sx={{ display: "grid", gridTemplateColumns: "repeat(3,1fr)", gap: 1 }}>
          <Summary label="Total" cents={order.total_cents} />
          <Summary label="Já recebido" cents={order.paid_cents} />
          <Summary label="Saldo" cents={order.balance_cents} emphasis />
        </Box>
        {order.fiscal && <Alert severity={order.fiscal.status === "authorized" ? "success" : "warning"}>
          NFC-e {fiscalLabel[order.fiscal.status] ?? order.fiscal.status}.
          {order.fiscal.status !== "authorized" ? " O pagamento comercial permanece registrado." : ""}
        </Alert>}
        {order.status === "paid" && <Alert severity="success">
          Comanda paga.{order.fiscal ? ` NFC-e ${fiscalLabel[order.fiscal.status] ?? order.fiscal.status}.`
            : " Nenhum documento fiscal retornado; verifique a configuração fiscal da filial."}
        </Alert>}
        {!cashOpen && <Alert severity="warning" action={<Button color="inherit" onClick={onOpenCash}>Abrir caixa</Button>}>
          O caixa está fechado. Abra o caixa do operador antes de receber.
        </Alert>}
        {error && <Alert severity="error" role="alert">{error}</Alert>}
        {message && <Alert severity="success">{message}</Alert>}

        {isOpen && <Box component="section" sx={{ border: 1, borderColor: "divider", borderRadius: 2, p: 2 }}>
          <Typography component="h3" sx={{ fontWeight: 800, mb: 1 }}>Fechar comanda</Typography>
          <Typography variant="body2" color="text.secondary" sx={{ mb: 2 }}>
            A cobrança só é liberada depois do fechamento. O servidor recalcula o total.
          </Typography>
          <Stack spacing={2}>
            {order.service_fee_bps > 0 && <Stack direction="row" alignItems="center" gap={1}>
              <Switch checked={serviceFee} onChange={event => setServiceFee(event.target.checked)}
                inputProps={{ "aria-label": "Aplicar taxa de serviço" }} />
              <Typography>Taxa de serviço ({order.service_fee_bps / 100}%)</Typography>
            </Stack>}
            <Stack direction={{ xs: "column", sm: "row" }} gap={1}>
              <TextField size="small" label="Desconto (R$)" value={discount} onChange={event => setDiscount(event.target.value)}
                inputMode="decimal" sx={{ flex: 1 }} />
              <TextField size="small" label="Motivo do desconto" value={discountReason}
                onChange={event => setDiscountReason(event.target.value)} inputProps={{ maxLength: 140 }} sx={{ flex: 2 }} />
            </Stack>
            <Button variant="contained" onClick={() => void closeOrder()} disabled={busy} sx={{ minHeight: 44 }}>
              Fechar comanda
            </Button>
          </Stack>
        </Box>}

        {order.status === "closing" && <Box component="section">
          <Typography component="h3" sx={{ fontWeight: 700, fontSize: 14, mb: 0.75 }}>Forma de pagamento</Typography>
          <Box sx={{ display: "grid", gridTemplateColumns: { xs: "repeat(2,1fr)", sm: "repeat(3,1fr)" }, gap: 0.75, mb: 1.5 }}>
            {availableMethods.map(item => <Button key={item.id} variant={methodId === item.id ? "contained" : "outlined"}
              onClick={() => { setMethodId(item.id); setCustomer(null); setReference(""); setPendingKey(""); }}
              startIcon={item.on_account ? <PersonSearch /> : item.allows_change ? <PointOfSale /> : <CreditCard />}
              sx={{ minHeight: 44, justifyContent: "flex-start", px: 1.5, fontSize: 14 }}>
              {item.description}
            </Button>)}
          </Box>
          {availableMethods.length === 0 && <Alert severity="warning">
            Nenhuma forma de pagamento ativa. Cadastre ou ative uma forma no administrativo.
          </Alert>}
          {method && <Stack spacing={1.5}>
            {method.on_account && <Box>
              {!canReadCustomers ? <Alert severity="warning">Seu perfil não pode consultar clientes para fiado.</Alert>
                : customer ? <Stack direction="row" alignItems="center" gap={1}>
                  <Chip label={`${customer.name}${customer.document ? ` · ${customer.document}` : ""}`}
                    onDelete={() => setCustomer(null)} />
                </Stack>
                : <Stack spacing={1}>
                  <TextField size="small" label="Buscar cliente para fiado" value={customerSearch}
                    onChange={event => setCustomerSearch(event.target.value)} placeholder="Nome, telefone ou documento" />
                  {customers.isFetching && <Typography variant="body2" color="text.secondary">Buscando...</Typography>}
                  {customers.data?.map(item => <Button key={item.id} variant="outlined"
                    onClick={() => setCustomer(item)} sx={{ justifyContent: "flex-start", minHeight: 48 }}>
                    {item.name}{item.document ? ` · ${item.document}` : ""}
                  </Button>)}
                </Stack>}
            </Box>}
            {!integrated && ["PIX", "DEB", "CRE", "TRF"].includes(method.code) && <Alert severity="info">
              O PDV registra a forma de pagamento. Confirme a transação no meio de pagamento; esta forma não está
              ligada à maquininha.
            </Alert>}
            <Stack direction={{ xs: "column", sm: "row" }} gap={1}>
              <TextField size="small" label="Valor informado (R$)" value={amount} onChange={event => { setAmount(event.target.value); setPendingKey(""); }}
                inputMode="decimal" sx={{ flex: 1 }} error={amountCents === null} />
              {manual && method.requires_reference && <TextField size="small" label="Referência" value={reference}
                onChange={event => setReference(event.target.value)} inputProps={{ maxLength: 60 }} sx={{ flex: 1 }} required />}
            </Stack>
            <TextField size="small" label="Observação do pagamento" value={note} onChange={event => setNote(event.target.value)}
              inputProps={{ maxLength: 140 }} />
            {changePreview > 0 && <Alert severity="info">Troco estimado: {formatCents(changePreview)}. O valor final é o do servidor.</Alert>}
            {amountCents !== null && !method.allows_change && amountCents > order.balance_cents &&
              <Alert severity="warning">Esta forma não permite valor acima do saldo.</Alert>}
            {integrated && <CardChargeForm cards={cards} token={token} establishmentId={establishmentId} orderId={order.id}
                  methodId={method.id} amountCents={amountCents} balanceCents={order.balance_cents} note={note}
                  disabled={!cashOpen || busy} />}
            {manual && <Button variant={integrated ? "outlined" : "contained"} size="large" disabled={!canPay}
              onClick={() => void receive()} sx={{ minHeight: 44 }}>
              {busy ? "Registrando..." : integrated ? "Registrar sem a maquininha" : "Confirmar recebimento"}
            </Button>}
          </Stack>}
        </Box>}

        <CardChargeList cards={cards} token={token} establishmentId={establishmentId} canRefund={canRefund} />

        {order.payments.length > 0 && <Box>
          <Divider sx={{ mb: 1 }} />
          <Typography sx={{ fontWeight: 700, mb: 1 }}>Pagamentos registrados</Typography>
          <Stack spacing={0.5}>
            {order.payments.map(payment => <Stack key={payment.id} direction="row" justifyContent="space-between" gap={1}>
              <Typography>{payment.method_description}{payment.reference ? ` · ${payment.reference}` : ""}</Typography>
              <Typography>{formatCents(payment.amount_cents)}</Typography>
            </Stack>)}
          </Stack>
        </Box>}
      </Stack>
    </DialogContent>
    <DialogActions sx={{ px: 2, py: 1 }}>
      <Button onClick={onClose} disabled={busy}>Fechar</Button>
    </DialogActions>
  </Dialog>;
}

function Summary({ label, cents, emphasis }: { label: string; cents: number; emphasis?: boolean }) {
  return <Box sx={{ bgcolor: "background.default", borderRadius: 2, px: 1.5, py: 1 }}>
    <Typography variant="body2" color="text.secondary" sx={{ fontSize: 13 }}>{label}</Typography>
    <Typography sx={{ fontWeight: 800, fontSize: emphasis ? 20 : 16 }}>{formatCents(cents)}</Typography>
  </Box>;
}
