import { useState } from "react";
import {
  Alert, Box, Button, Dialog, DialogActions, DialogContent, DialogTitle, Stack, TextField,
  Typography,
} from "@mui/material";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import {
  newIdempotencyKey, type CustomerAccount, type CustomerBalance, type LedgerEntry,
} from "../../shared/api/admin";
import { ApiError, formatCents } from "../../shared/api/client";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import {
  ErrorState, LoadingState, PageHeader, StatusBadge,
} from "../../shared/components/admin/primitives";
import { formatCentsInput, formatDateTime, parseCents } from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";

const errorTexts: Record<string, string> = {
  cash_not_open: "Abra o seu caixa nesta filial antes de receber.",
  amount_exceeds_balance: "O valor é maior que a dívida.",
  "required_field:reference": "Esta forma de pagamento exige a referência.",
  payment_method_inactive: "Forma de pagamento inativa.",
  forbidden: "Seu perfil não permite esta operação.",
  offline: "Sem conexão com o servidor. Tente novamente.",
};

const errorText = (error: unknown) => error instanceof ApiError
  ? errorTexts[error.message] ?? `Não foi possível concluir (${error.message}).`
  : "Não foi possível concluir.";

/** Percentual do limite já usado; sem limite não há percentual. */
export function usedPercent(balanceCents: number, limitCents: number): string {
  return limitCents > 0 ? `${Math.round(balanceCents * 100 / limitCents)}%` : "—";
}

const balanceColumns: Column<CustomerBalance>[] = [
  { key: "name", header: "Cliente", minWidth: 200, value: row => row.name,
    render: row => <Stack direction="row" spacing={1} alignItems="center">
      <span>{row.name}</span>
      {!row.active && <StatusBadge label="Inativo" tone="neutral" />}
    </Stack> },
  { key: "phone", header: "Telefone", width: 150, value: row => row.phone ?? "",
    render: row => row.phone || "—" },
  { key: "balance", header: "Deve", align: "right", width: 140, value: row => row.balance_cents,
    render: row => <strong>{formatCents(row.balance_cents)}</strong> },
  { key: "limit", header: "Limite", align: "right", width: 140, value: row => row.credit_limit_cents,
    render: row => formatCents(row.credit_limit_cents) },
  { key: "used", header: "Usado", align: "right", width: 100,
    render: row => usedPercent(row.balance_cents, row.credit_limit_cents) },
];

const entryColumns: Column<LedgerEntry>[] = [
  { key: "when", header: "Momento", width: 160, render: row => formatDateTime(row.created_at) },
  { key: "kind", header: "Histórico", width: 150, render: row => row.kind === "debit"
    ? <StatusBadge label="Fiado" tone="warning" />
    : <StatusBadge label="Pagamento" tone="success" /> },
  { key: "note", header: "Detalhe", render: row =>
    [row.method_code, row.note].filter(Boolean).join(" · ") || "—" },
  { key: "amount", header: "Valor", align: "right", width: 130,
    render: row => formatCents(row.amount_cents) },
  { key: "balance", header: "Saldo", align: "right", width: 130,
    render: row => formatCents(row.balance_cents) },
];

/** Fiado: devedores, extrato e recebimento no caixa de quem está logado. */
export function CustomerAccountsPage() {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const companyId = auth.selected?.company.id ?? "";
  const [selectedId, setSelectedId] = useState<string | null>(null);

  const balances = useQuery({
    queryKey: ["admin-customer-balances", companyId],
    queryFn: () => adminApi.customerBalances(token, companyId),
    enabled: Boolean(token && companyId),
  });

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Fiado"
      description="Clientes com limite ou dívida. Toque em um cliente para ver o extrato e receber."
      actions={<Box sx={{ textAlign: "right" }}>
        <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>Total a receber</Typography>
        <Typography sx={{ fontSize: 22, fontWeight: 600 }}>
          {balances.data ? formatCents(balances.data.total_balance_cents) : "—"}</Typography>
      </Box>} />
    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 2, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <DataGrid columns={balanceColumns} rows={balances.data?.data ?? []}
        getKey={row => row.customer_id} minHeight={320} loading={balances.isLoading}
        error={balances.error ? errorText(balances.error) : null}
        onRetry={() => void balances.refetch()}
        onRowClick={row => setSelectedId(row.customer_id)}
        emptyTitle="Nenhum cliente no fiado"
        emptyDescription="Defina um limite de crédito no cadastro do cliente para vender fiado." />
    </Box>
    {selectedId && <AccountDialog key={selectedId} customerId={selectedId}
      onClose={() => setSelectedId(null)} />}
  </Box>;
}

function AccountDialog({ customerId, onClose }: { customerId: string; onClose: () => void }) {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const companyId = auth.selected?.company.id ?? "";
  const canReceive = (auth.contexts?.permissions ?? []).includes("payments.write");
  const queryClient = useQueryClient();
  const account = useQuery({
    queryKey: ["admin-customer-account", companyId, customerId],
    queryFn: () => adminApi.customerAccount(token, companyId, customerId),
  });

  function received(updated: CustomerAccount) {
    queryClient.setQueryData(["admin-customer-account", companyId, customerId], updated);
    void account.refetch();
    void queryClient.invalidateQueries({ queryKey: ["admin-customer-balances", companyId] });
  }

  const data = account.data;
  return <Dialog open onClose={onClose} fullWidth maxWidth="md">
    <DialogTitle>{data?.name ?? "Extrato"}</DialogTitle>
    <DialogContent dividers>
      {account.isLoading ? <LoadingState rows={4} />
        : !data ? <ErrorState message={errorText(account.error)}
          onRetry={() => void account.refetch()} />
          : <Stack spacing={2}>
            <Typography>
              Deve <strong>{formatCents(data.balance_cents)}</strong>
              {" · "}limite {formatCents(data.credit_limit_cents)}
              {" · "}disponível {formatCents(data.available_cents)}
            </Typography>
            {canReceive && data.balance_cents > 0 && <ReceiptForm key={data.balance_cents}
              account={data} onReceived={received} />}
            <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2, overflow: "hidden" }}>
              <DataGrid columns={entryColumns} rows={data.entries} getKey={row => row.id}
                minHeight={260} emptyTitle="Sem lançamentos"
                emptyDescription="Este cliente ainda não comprou fiado." />
            </Box>
          </Stack>}
    </DialogContent>
    <DialogActions><Button onClick={onClose}>Fechar</Button></DialogActions>
  </Dialog>;
}

function ReceiptForm({ account, onReceived }: {
  account: CustomerAccount; onReceived: (updated: CustomerAccount) => void;
}) {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const companyId = auth.selected?.company.id ?? "";
  const methods = useQuery({
    queryKey: ["admin-receipt-methods", companyId],
    queryFn: () => adminApi.receiptMethods(token, companyId),
  });
  const [form, setForm] = useState(() => ({
    amount: formatCentsInput(account.balance_cents), methodId: "", reference: "", note: "",
    // A mesma chave vale para reenvios; mudar qualquer campo é um novo recebimento.
    key: newIdempotencyKey(),
  }));
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");
  const change = (field: "amount" | "methodId" | "reference" | "note", value: string) =>
    setForm(current => ({ ...current, [field]: value, key: newIdempotencyKey() }));

  const method = methods.data?.find(item => item.id === form.methodId);
  const amount = parseCents(form.amount);
  const valid = Boolean(method) && amount !== null && amount > 0 && amount <= account.balance_cents &&
    (!method?.requires_reference || form.reference.trim() !== "");

  async function submit() {
    if (!valid || amount === null) return;
    setSaving(true);
    setError("");
    try {
      onReceived(await adminApi.receiveFromCustomer(token, auth.establishmentId, account.customer_id, {
        payment_method_id: form.methodId, amount_cents: amount, reference: form.reference.trim(),
        note: form.note.trim(), idempotency_key: form.key,
      }));
    } catch (failure) {
      setError(errorText(failure));
    } finally {
      setSaving(false);
    }
  }

  return <Stack component="form" spacing={1.5}
    onSubmit={event => { event.preventDefault(); void submit(); }}>
    <Stack direction={{ xs: "column", sm: "row" }} spacing={1.5}>
      <TextField size="small" label="Valor recebido" value={form.amount} sx={{ width: { sm: 170 } }}
        slotProps={{ htmlInput: { inputMode: "decimal" } }}
        onChange={event => change("amount", event.target.value)} />
      <TextField select size="small" label="Forma de pagamento" value={form.methodId}
        sx={{ flex: 1 }} slotProps={{ select: { native: true }, inputLabel: { shrink: true } }}
        onChange={event => change("methodId", event.target.value)}>
        <option value="">Selecione</option>
        {(methods.data ?? []).map(item =>
          <option key={item.id} value={item.id}>{item.description}</option>)}
      </TextField>
      {method?.requires_reference && <TextField size="small" label="Referência" value={form.reference}
        slotProps={{ htmlInput: { maxLength: 60 } }}
        onChange={event => change("reference", event.target.value)} />}
    </Stack>
    <Stack direction={{ xs: "column", sm: "row" }} spacing={1.5}>
      <TextField size="small" label="Observação" value={form.note} sx={{ flex: 1 }}
        slotProps={{ htmlInput: { maxLength: 140 } }}
        onChange={event => change("note", event.target.value)} />
      <Button type="submit" variant="contained" disabled={!valid || saving}>Receber</Button>
    </Stack>
    {methods.error && <Alert severity="error">{errorText(methods.error)}</Alert>}
    {error && <Alert severity="error">{error}</Alert>}
  </Stack>;
}
