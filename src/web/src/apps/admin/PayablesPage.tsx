import { useState } from "react";
import {
  Alert, Box, Button, Dialog, DialogActions, DialogContent, DialogTitle, Stack, TextField,
  Typography,
} from "@mui/material";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import {
  newIdempotencyKey, type Payable, type PayableFields, type PayableFilter, type PayablePayment,
} from "../../shared/api/admin";
import { ApiError, formatCents } from "../../shared/api/client";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import { ErrorState, LoadingState, PageHeader, StatusBadge } from "../../shared/components/admin/primitives";
import { formatCentsInput, formatDate, parseCents } from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";

const errorTexts: Record<string, string> = {
  cash_not_open: "Pagamento em dinheiro sai do caixa: abra o seu caixa nesta filial.",
  amount_exceeds_balance: "O pagamento passa do saldo da conta.",
  "invalid_field:amount_cents": "Confira os valores informados.",
  "invalid_field:paid_on": "A data do pagamento não pode ser futura.",
  "invalid_field:count": "Informe de 2 a 120 parcelas ou meses.",
  "invalid_reference:category_id": "Categoria inválida.",
  "required_field:reason": "Informe o motivo (3 letras ou mais).",
  payable_has_payments: "A conta já tem pagamento: estorne antes de alterar ou cancelar.",
  payable_cancelled: "Esta conta foi cancelada.",
  payment_method_inactive: "Forma de pagamento inativa.",
  version_conflict: "Outra pessoa alterou esta conta. Feche e abra de novo.",
  forbidden: "Seu perfil não permite esta operação.",
  offline: "Sem conexão com o servidor. Tente novamente.",
};

const errorText = (error: unknown) => error instanceof ApiError
  ? errorTexts[error.message] ?? `Não foi possível concluir (${error.message}).`
  : "Não foi possível concluir.";

/** Data local (AAAA-MM-DD): hoje e o último dia do mês corrente. */
const isoDate = (date: Date) =>
  `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, "0")}-${String(date.getDate()).padStart(2, "0")}`;
const today = () => isoDate(new Date());
const endOfMonth = () => {
  const now = new Date();
  return isoDate(new Date(now.getFullYear(), now.getMonth() + 1, 0));
};

const statusBadges: Record<Payable["status"], [string, "warning" | "success" | "neutral" | "danger"]> = {
  open: ["Em aberto", "warning"], overdue: ["Vencida", "danger"], paid: ["Paga", "success"],
  cancelled: ["Cancelada", "neutral"],
};

const statusBadge = (status: Payable["status"]) =>
  <StatusBadge label={statusBadges[status][0]} tone={statusBadges[status][1]} />;

const describe = (row: Payable) =>
  row.installments > 1 ? `${row.description} (${row.installment}/${row.installments})` : row.description;

const columns: Column<Payable>[] = [
  { key: "due", header: "Vencimento", width: 120, value: row => row.due_date,
    render: row => formatDate(row.due_date) },
  { key: "description", header: "Descrição", minWidth: 220, value: row => row.description,
    render: row => describe(row) },
  { key: "supplier", header: "Fornecedor", width: 180, value: row => row.supplier_name ?? "",
    render: row => row.supplier_name || "—" },
  { key: "category", header: "Categoria", width: 160, value: row => row.category_name,
    render: row => row.category_name },
  { key: "amount", header: "Valor", align: "right", width: 120, value: row => row.amount_cents,
    render: row => formatCents(row.amount_cents) },
  { key: "open", header: "Falta pagar", align: "right", width: 120, value: row => row.open_cents,
    render: row => <strong>{formatCents(row.open_cents)}</strong> },
  { key: "status", header: "Situação", width: 120, value: row => row.status,
    render: row => statusBadge(row.status) },
];

type Option = { id: string; label: string };

function useLookups() {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const companyId = auth.selected?.company.id ?? "";
  const enabled = Boolean(token && companyId);
  const categories = useQuery({
    queryKey: ["admin-payable-categories", companyId], enabled, staleTime: 0,
    queryFn: () => adminApi.expenseCategories(token, companyId),
  });
  const suppliers = useQuery({
    queryKey: ["admin-payable-suppliers", companyId], enabled, staleTime: 0,
    queryFn: () => adminApi.supplierOptions(token, companyId),
  });
  const rows = categories.data ?? [];
  const names = new Map(rows.map(row => [row.id, row.name]));
  return {
    categories: rows.map(row => ({
      id: row.id, label: row.parent_id ? `${names.get(row.parent_id) ?? ""} › ${row.name}` : row.name,
    })).sort((a, b) => a.label.localeCompare(b.label, "pt-BR")),
    suppliers: (suppliers.data ?? []).map(row => ({ id: row.id, label: row.name })),
  };
}

function Select({ label, value, onChange, options, empty, width }: {
  label: string; value: string; onChange: (value: string) => void; options: Option[];
  empty?: string; width?: number;
}) {
  return <TextField select size="small" label={label} value={value} sx={{ flex: 1, minWidth: width }}
    slotProps={{ select: { native: true }, inputLabel: { shrink: true } }}
    onChange={event => onChange(event.target.value)}>
    {empty !== undefined && <option value="">{empty}</option>}
    {options.map(option => <option key={option.id} value={option.id}>{option.label}</option>)}
  </TextField>;
}

function DateField({ label, value, onChange }: {
  label: string; value: string; onChange: (value: string) => void;
}) {
  return <TextField size="small" type="date" label={label} value={value}
    slotProps={{ inputLabel: { shrink: true } }} onChange={event => onChange(event.target.value)} />;
}

function Total({ label, cents }: { label: string; cents: number | undefined }) {
  return <Box sx={{ textAlign: "right" }}>
    <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>{label}</Typography>
    <Typography sx={{ fontSize: 20, fontWeight: 600 }}>
      {cents === undefined ? "—" : formatCents(cents)}</Typography>
  </Box>;
}

/** Contas a pagar da filial: filtros, totais, lançamento, pagamento e estorno. */
export function PayablesPage() {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const establishmentId = auth.establishmentId;
  const canWrite = (auth.contexts?.permissions ?? []).includes("payables.write");
  const lookups = useLookups();
  // Sem data inicial, as vencidas de meses anteriores continuam à vista.
  const [filter, setFilter] = useState<PayableFilter>(() => ({
    status: "open", due_from: "", due_until: endOfMonth(), category_id: "", supplier_id: "", q: "",
  }));
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [creating, setCreating] = useState(false);
  const set = (field: keyof PayableFilter) => (value: string) =>
    setFilter(current => ({ ...current, [field]: value }));

  const list = useQuery({
    queryKey: ["admin-payables", establishmentId, filter],
    queryFn: () => adminApi.payables(token, establishmentId, filter),
    enabled: Boolean(token && establishmentId),
  });

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, gap: 1.5 }}>
    <PageHeader title="Contas a pagar" description="Contas da filial por vencimento."
      actions={<Stack direction="row" spacing={3} alignItems="center">
        <Total label="Falta pagar" cents={list.data?.open_cents} />
        <Total label="Vencido" cents={list.data?.overdue_cents} />
        <Total label="Pago" cents={list.data?.paid_cents} />
        {canWrite && <Button variant="contained" onClick={() => setCreating(true)}>Nova conta</Button>}
      </Stack>} />
    <Stack direction={{ xs: "column", md: "row" }} spacing={1.5}>
      <Select label="Situação" value={filter.status} onChange={set("status")} empty="Todas" width={140}
        options={[{ id: "open", label: "Em aberto" }, { id: "overdue", label: "Vencidas" },
          { id: "paid", label: "Pagas" }, { id: "cancelled", label: "Canceladas" }]} />
      <DateField label="Vence de" value={filter.due_from} onChange={set("due_from")} />
      <DateField label="Vence até" value={filter.due_until} onChange={set("due_until")} />
      <Select label="Categoria" value={filter.category_id} onChange={set("category_id")} empty="Todas"
        options={lookups.categories} />
      <Select label="Fornecedor" value={filter.supplier_id} onChange={set("supplier_id")} empty="Todos"
        options={lookups.suppliers} />
      <TextField size="small" label="Buscar" value={filter.q} sx={{ flex: 1 }}
        onChange={event => set("q")(event.target.value)} />
    </Stack>
    {list.data?.truncated && <Alert severity="info">
      Mostrando as primeiras 1000 contas; os totais somam só elas. Refine os filtros.</Alert>}
    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 2, backgroundColor: "background.paper", overflow: "hidden" }}>
      <DataGrid columns={columns} rows={list.data?.data ?? []} getKey={row => row.id} minHeight={320}
        loading={list.isLoading} error={list.error ? errorText(list.error) : null}
        onRetry={() => void list.refetch()} onRowClick={row => setSelectedId(row.id)}
        emptyTitle="Nenhuma conta neste filtro"
        emptyDescription="Lance uma nova conta ou mude a situação e o período." />
    </Box>
    {creating && <CreateDialog onClose={() => setCreating(false)} />}
    {selectedId && <DetailDialog key={selectedId} id={selectedId} canWrite={canWrite}
      onClose={() => setSelectedId(null)} />}
  </Box>;
}

type Draft = {
  category_id: string; supplier_id: string; description: string; document: string;
  due_date: string; amount: string;
};

/** Corpo da API: texto vazio não é enviado. */
function fields(draft: Draft, amount: number): PayableFields {
  return {
    category_id: draft.category_id, supplier_id: draft.supplier_id || undefined,
    description: draft.description.trim(), document: draft.document.trim() || undefined,
    due_date: draft.due_date, amount_cents: amount,
  };
}

const complete = (draft: Draft) => Boolean(draft.category_id && draft.description.trim() &&
  draft.due_date && (parseCents(draft.amount) ?? 0) > 0);

function DraftFields({ draft, onChange }: {
  draft: Draft; onChange: (field: keyof Draft, value: string) => void;
}) {
  const lookups = useLookups();
  return <>
    <TextField size="small" label="Descrição" value={draft.description} required
      slotProps={{ htmlInput: { maxLength: 120 } }}
      onChange={event => onChange("description", event.target.value)} />
    <Stack direction={{ xs: "column", sm: "row" }} spacing={1.5}>
      <Select label="Categoria da conta" value={draft.category_id} empty="Selecione"
        onChange={value => onChange("category_id", value)} options={lookups.categories} />
      <Select label="Fornecedor da conta" value={draft.supplier_id} empty="Sem fornecedor"
        onChange={value => onChange("supplier_id", value)} options={lookups.suppliers} />
    </Stack>
    <Stack direction={{ xs: "column", sm: "row" }} spacing={1.5}>
      <TextField size="small" label="Valor" value={draft.amount} required
        slotProps={{ htmlInput: { inputMode: "decimal" } }}
        onChange={event => onChange("amount", event.target.value)} />
      <DateField label="Vencimento" value={draft.due_date}
        onChange={value => onChange("due_date", value)} />
      <TextField size="small" label="Documento" value={draft.document} sx={{ flex: 1 }}
        slotProps={{ htmlInput: { maxLength: 30 } }}
        onChange={event => onChange("document", event.target.value)} />
    </Stack>
  </>;
}

/** Executa uma gravação, mostrando o erro e bloqueando o envio repetido. */
function useSubmit() {
  const queryClient = useQueryClient();
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");
  async function run(action: () => Promise<unknown>, done?: () => void) {
    setSaving(true);
    setError("");
    try {
      await action();
      await queryClient.invalidateQueries({ queryKey: ["admin-payables"] });
      await queryClient.invalidateQueries({ queryKey: ["admin-payable"] });
      done?.();
    } catch (failure) {
      setError(errorText(failure));
    } finally {
      setSaving(false);
    }
  }
  return { saving, error, run };
}

function CreateDialog({ onClose }: { onClose: () => void }) {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const submit = useSubmit();
  const [form, setForm] = useState(() => ({
    category_id: "", supplier_id: "", description: "", document: "", due_date: today(), amount: "",
    repetition: "single", count: "12",
    // A mesma chave vale para reenvios; mudar qualquer campo é um novo lançamento.
    key: newIdempotencyKey(),
  }));
  const change = (field: keyof Draft | "repetition" | "count", value: string) =>
    setForm(current => ({ ...current, [field]: value, key: newIdempotencyKey() }));
  const repeats = form.repetition !== "single";
  const count = Number(form.count);
  const valid = complete(form) && (!repeats || (Number.isInteger(count) && count >= 2 && count <= 120));

  function save() {
    const amount = parseCents(form.amount);
    if (!valid || amount === null) return;
    void submit.run(() => adminApi.createPayable(token, auth.establishmentId, {
      ...fields(form, amount), repetition: form.repetition, count: repeats ? count : undefined,
      idempotency_key: form.key,
    }), onClose);
  }

  return <Dialog open onClose={onClose} fullWidth maxWidth="md">
    <DialogTitle>Nova conta a pagar</DialogTitle>
    <Box component="form" onSubmit={event => { event.preventDefault(); save(); }}>
      <DialogContent dividers>
        <Stack spacing={1.5}>
          <DraftFields draft={form} onChange={change} />
          <Stack direction={{ xs: "column", sm: "row" }} spacing={1.5}>
            <Select label="Lançamento" value={form.repetition}
              onChange={value => change("repetition", value)}
              options={[{ id: "single", label: "Uma conta só" },
                { id: "installments", label: "Parcelada (divide o valor)" },
                { id: "repeat", label: "Repetir todo mês (mesmo valor)" }]} />
            {repeats && <TextField size="small" label="Quantidade" value={form.count}
              slotProps={{ htmlInput: { inputMode: "numeric" } }}
              onChange={event => change("count", event.target.value)} />}
          </Stack>
          {submit.error && <Alert severity="error">{submit.error}</Alert>}
        </Stack>
      </DialogContent>
      <DialogActions>
        <Button onClick={onClose}>Fechar</Button>
        <Button type="submit" variant="contained" disabled={!valid || submit.saving}>Salvar</Button>
      </DialogActions>
    </Box>
  </Dialog>;
}

function DetailDialog({ id, canWrite, onClose }: { id: string; canWrite: boolean; onClose: () => void }) {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const payable = useQuery({
    queryKey: ["admin-payable", auth.establishmentId, id],
    queryFn: () => adminApi.payable(token, auth.establishmentId, id),
  });
  const data = payable.data;
  return <Dialog open onClose={onClose} fullWidth maxWidth="md">
    <DialogTitle>{data ? describe(data) : "Conta a pagar"}</DialogTitle>
    <DialogContent dividers>
      {payable.isLoading ? <LoadingState rows={4} />
        : !data ? <ErrorState message={errorText(payable.error)} onRetry={() => void payable.refetch()} />
          : <Detail key={data.version + ":" + (data.payments?.length ?? 0)} data={data} canWrite={canWrite} />}
    </DialogContent>
    <DialogActions><Button onClick={onClose}>Fechar</Button></DialogActions>
  </Dialog>;
}

function Detail({ data, canWrite }: { data: Payable; canWrite: boolean }) {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const submit = useSubmit();
  const [editing, setEditing] = useState(false);
  const [reason, setReason] = useState("");
  const [draft, setDraft] = useState<Draft>(() => ({
    category_id: data.category_id, supplier_id: data.supplier_id ?? "", description: data.description,
    document: data.document ?? "", due_date: data.due_date, amount: formatCentsInput(data.amount_cents),
  }));
  const payments = data.payments ?? [];
  const untouched = data.status !== "cancelled" && data.paid_cents === 0 && data.open_cents === data.amount_cents;
  const reversible = payments.filter(item => !item.reversed && !item.reversal_of);

  function save() {
    const amount = parseCents(draft.amount);
    if (!complete(draft) || amount === null) return;
    void submit.run(() => adminApi.updatePayable(token, auth.establishmentId, data.id, {
      ...fields(draft, amount),
      // A competência continua a lançada, mesmo mudando o vencimento.
      competence_date: data.competence_date,
    }, data.version), () => setEditing(false));
  }

  const paymentColumns: Column<PayablePayment>[] = [
    { key: "when", header: "Data", width: 110, render: row => formatDate(row.paid_on) },
    { key: "kind", header: "Histórico", width: 120, render: row => row.reversal_of
      ? <StatusBadge label="Estorno" tone="neutral" />
      : <StatusBadge label={row.reversed ? "Estornado" : "Pagamento"} tone={row.reversed ? "neutral" : "success"} /> },
    { key: "detail", header: "Detalhe", render: row => [row.method_description,
      row.discount_cents ? `desconto ${formatCents(row.discount_cents)}` : "",
      row.interest_cents ? `juros ${formatCents(row.interest_cents)}` : "",
      row.fine_cents ? `multa ${formatCents(row.fine_cents)}` : "",
      row.note].filter(Boolean).join(" · ") || "—" },
    { key: "amount", header: "Valor", align: "right", width: 120, render: row => formatCents(row.amount_cents) },
    { key: "action", header: "", width: 110, render: row =>
      canWrite && !row.reversed && !row.reversal_of
        ? <Button size="small" color="error" disabled={reason.trim().length < 3 || submit.saving}
          onClick={() => void submit.run(() => adminApi.reversePayablePayment(
            token, auth.establishmentId, data.id, row.id, reason.trim()))}>Estornar</Button>
        : null },
  ];

  return <Stack spacing={2}>
    <Stack direction="row" spacing={1.5} alignItems="center" flexWrap="wrap">
      {statusBadge(data.status)}
      <Typography>
        Vence em {formatDate(data.due_date)} · valor {formatCents(data.amount_cents)}
        {" · "}falta <strong>{formatCents(data.open_cents)}</strong>
      </Typography>
    </Stack>
    <Typography sx={{ color: "text.secondary" }}>
      {[data.category_name, data.supplier_name, data.document].filter(Boolean).join(" · ")}
      {data.cancel_reason ? ` · cancelada: ${data.cancel_reason}` : ""}
    </Typography>
    {editing
      ? <Stack component="form" spacing={1.5} onSubmit={event => { event.preventDefault(); save(); }}>
        <DraftFields draft={draft}
          onChange={(field, value) => setDraft(current => ({ ...current, [field]: value }))} />
        <Stack direction="row" spacing={1} justifyContent="flex-end">
          <Button onClick={() => setEditing(false)}>Desistir</Button>
          <Button type="submit" variant="contained" disabled={!complete(draft) || submit.saving}>
            Salvar alteração</Button>
        </Stack>
      </Stack>
      : <>
        {canWrite && data.open_cents > 0 && <PaymentForm data={data} />}
        {payments.length > 0 && <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2, overflow: "hidden" }}>
          <DataGrid columns={paymentColumns} rows={payments} getKey={row => row.id} minHeight={180}
            emptyTitle="Sem pagamentos" emptyDescription="" />
        </Box>}
        {canWrite && (untouched || reversible.length > 0) && <Stack direction={{ xs: "column", sm: "row" }}
          spacing={1.5}>
          <TextField size="small" label={untouched ? "Motivo do cancelamento" : "Motivo do estorno"}
            value={reason} sx={{ flex: 1 }} slotProps={{ htmlInput: { maxLength: 140 } }}
            onChange={event => setReason(event.target.value)} />
          {untouched && <>
            <Button color="error" disabled={reason.trim().length < 3 || submit.saving}
              onClick={() => void submit.run(() => adminApi.cancelPayable(
                token, auth.establishmentId, data.id, reason.trim()))}>Cancelar conta</Button>
            <Button variant="outlined" onClick={() => setEditing(true)}>Alterar</Button>
          </>}
        </Stack>}
      </>}
    {submit.error && <Alert severity="error">{submit.error}</Alert>}
  </Stack>;
}

function PaymentForm({ data }: { data: Payable }) {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const companyId = auth.selected?.company.id ?? "";
  const submit = useSubmit();
  const methods = useQuery({
    queryKey: ["admin-receipt-methods", companyId],
    queryFn: () => adminApi.receiptMethods(token, companyId),
  });
  const [form, setForm] = useState(() => ({
    amount: formatCentsInput(data.open_cents), methodId: "", paidOn: today(),
    discount: "", interest: "", fine: "", key: newIdempotencyKey(),
  }));
  const change = (field: Exclude<keyof typeof form, "key">, value: string) =>
    setForm(current => ({ ...current, [field]: value, key: newIdempotencyKey() }));

  const cents = (text: string) => text.trim() === "" ? 0 : parseCents(text);
  const amount = cents(form.amount);
  const discount = cents(form.discount);
  const interest = cents(form.interest);
  const fine = cents(form.fine);
  const parsed = amount !== null && discount !== null && interest !== null && fine !== null &&
    Math.min(amount, discount, interest, fine) >= 0;
  // Quanto do título esta baixa quita: juros e multa são pagos além dele.
  const settled = parsed ? amount + discount - interest - fine : 0;
  const valid = parsed && settled > 0 && settled <= data.open_cents && (amount === 0 || form.methodId !== "");

  function save() {
    if (!valid) return;
    void submit.run(() => adminApi.payPayable(token, auth.establishmentId, data.id, {
      paid_on: form.paidOn || undefined, payment_method_id: amount ? form.methodId : undefined,
      amount_cents: amount ?? 0, discount_cents: discount ?? 0, interest_cents: interest ?? 0,
      fine_cents: fine ?? 0, idempotency_key: form.key,
    }));
  }

  const money = (label: string, field: "amount" | "discount" | "interest" | "fine") =>
    <TextField size="small" label={label} value={form[field]} sx={{ flex: 1 }}
      slotProps={{ htmlInput: { inputMode: "decimal" } }}
      onChange={event => change(field, event.target.value)} />;

  return <Stack component="form" spacing={1.5} onSubmit={event => { event.preventDefault(); save(); }}>
    <Stack direction={{ xs: "column", sm: "row" }} spacing={1.5}>
      {money("Valor pago", "amount")}
      <Select label="Forma de pagamento" value={form.methodId} empty="Selecione"
        onChange={value => change("methodId", value)}
        options={(methods.data ?? []).map(item => ({ id: item.id, label: item.description }))} />
      <DateField label="Pago em" value={form.paidOn} onChange={value => change("paidOn", value)} />
    </Stack>
    <Stack direction={{ xs: "column", sm: "row" }} spacing={1.5}>
      {money("Desconto", "discount")}
      {money("Juros", "interest")}
      {money("Multa", "fine")}
      <Button type="submit" variant="contained" disabled={!valid || submit.saving}>Pagar</Button>
    </Stack>
    {methods.error && <Alert severity="error">{errorText(methods.error)}</Alert>}
    {submit.error && <Alert severity="error">{submit.error}</Alert>}
  </Stack>;
}
