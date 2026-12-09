import { useState } from "react";
import {
  Alert, Box, Button, Dialog, DialogActions, DialogContent, DialogTitle, Stack, TextField,
  Typography,
} from "@mui/material";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { newIdempotencyKey, type Receivable, type ReceivableFilter } from "../../shared/api/admin";
import { ApiError, formatCents } from "../../shared/api/client";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import { PageHeader, StatusBadge } from "../../shared/components/admin/primitives";
import { formatCentsInput, formatDate, parseCents } from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";

const errorTexts: Record<string, string> = {
  "invalid_field:received_on": "A data do recebimento não pode ser futura.",
  "required_field:reason": "Informe o motivo (3 letras ou mais).",
  "invalid_reference:category_id": "Escolha uma categoria de receita.",
  receivable_from_sale: "Recebível de venda só é cancelado estornando o pagamento da venda.",
  receivable_received: "Desfaça o recebimento antes de cancelar.",
  receivable_cancelled: "Este lançamento foi cancelado.",
  forbidden: "Seu perfil não permite esta operação.",
  offline: "Sem conexão com o servidor. Tente novamente.",
};

const errorText = (error: unknown) => error instanceof ApiError
  ? errorTexts[error.message] ?? `Não foi possível concluir (${error.message}).`
  : "Não foi possível concluir.";

const isoDate = (date: Date) =>
  `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, "0")}-${String(date.getDate()).padStart(2, "0")}`;
const today = () => isoDate(new Date());

const badges: Record<Receivable["status"], [string, "warning" | "success" | "neutral" | "danger"]> = {
  pending: ["A receber", "warning"], late: ["Atrasado", "danger"], received: ["Recebido", "success"],
  cancelled: ["Cancelado", "neutral"],
};

const describe = (row: Receivable) =>
  row.installments > 1 ? `${row.description} (${row.installment}/${row.installments})` : row.description;

const columns: Column<Receivable>[] = [
  { key: "expected", header: "Previsto", width: 110, value: row => row.expected_date,
    render: row => formatDate(row.expected_date) },
  { key: "description", header: "Descrição", minWidth: 180, value: row => row.description,
    render: row => describe(row) },
  { key: "method", header: "Forma", width: 180,
    value: row => row.method_description ?? row.category_name ?? "",
    render: row => [row.method_description ?? row.category_name, row.brand].filter(Boolean).join(" · ") },
  { key: "gross", header: "Bruto", align: "right", width: 110, value: row => row.gross_cents,
    render: row => formatCents(row.gross_cents) },
  { key: "fee", header: "Taxa", align: "right", width: 110, value: row => row.fee_cents,
    render: row => row.has_rule ? formatCents(row.fee_cents) : "sem regra" },
  { key: "net", header: "Líquido", align: "right", width: 120, value: row => row.net_cents,
    render: row => <strong>{formatCents(row.net_cents)}</strong> },
  { key: "status", header: "Situação", width: 120, value: row => row.status,
    render: row => <StatusBadge label={badges[row.status][0]} tone={badges[row.status][1]} /> },
];

function Total({ label, cents }: { label: string; cents: number | undefined }) {
  return <Box sx={{ textAlign: "right" }}>
    <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>{label}</Typography>
    <Typography sx={{ fontSize: 20, fontWeight: 600 }}>
      {cents === undefined ? "—" : formatCents(cents)}</Typography>
  </Box>;
}

function DateField({ label, value, onChange }: {
  label: string; value: string; onChange: (value: string) => void;
}) {
  return <TextField size="small" type="date" label={label} value={value}
    slotProps={{ inputLabel: { shrink: true } }} onChange={event => onChange(event.target.value)} />;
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
      await queryClient.invalidateQueries({ queryKey: ["admin-receivables"] });
      done?.();
    } catch (failure) {
      setError(errorText(failure));
    } finally {
      setSaving(false);
    }
  }
  return { saving, error, run };
}

/** Contas a receber: recebíveis das vendas (com taxa e prazo) e outras receitas. */
export function ReceivablesPage() {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const companyId = auth.selected?.company.id ?? "";
  const establishmentId = auth.establishmentId;
  const canWrite = (auth.contexts?.permissions ?? []).includes("receivables.write");
  const [filter, setFilter] = useState<ReceivableFilter>({
    status: "pending", from: "", until: "", payment_method_id: "", q: "",
  });
  const [selected, setSelected] = useState<Receivable | null>(null);
  const [creating, setCreating] = useState(false);
  const submit = useSubmit();
  const set = (field: keyof ReceivableFilter) => (value: string) =>
    setFilter(current => ({ ...current, [field]: value }));

  const list = useQuery({
    queryKey: ["admin-receivables", establishmentId, filter],
    queryFn: () => adminApi.receivables(token, establishmentId, filter),
    enabled: Boolean(token && establishmentId),
  });
  const methods = useQuery({
    queryKey: ["admin-receipt-methods", companyId],
    queryFn: () => adminApi.receiptMethods(token, companyId),
    enabled: Boolean(token && companyId),
  });
  // Receber em lote: o que a lista mostra e já deveria ter sido depositado.
  const due = (list.data?.data ?? []).filter(row =>
    (row.status === "pending" || row.status === "late") && row.expected_date <= today()).slice(0, 200);

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, gap: 1.5 }}>
    <PageHeader title="Contas a receber" description="Cartão, Pix e vales das vendas, e outras receitas."
      actions={<Stack direction="row" spacing={3} alignItems="center" flexWrap="wrap" useFlexGap>
        <Total label="A receber" cents={list.data?.pending_cents} />
        <Total label="Atrasado" cents={list.data?.late_cents} />
        <Total label="Taxas" cents={list.data?.fee_cents} />
        <Total label="Recebido" cents={list.data?.received_cents} />
        {canWrite && <Button variant="contained" onClick={() => setCreating(true)}>Nova receita</Button>}
      </Stack>} />
    <Stack direction={{ xs: "column", md: "row" }} spacing={1.5} alignItems={{ md: "center" }}>
      <TextField select size="small" label="Situação" value={filter.status} sx={{ minWidth: 140 }}
        slotProps={{ select: { native: true }, inputLabel: { shrink: true } }}
        onChange={event => set("status")(event.target.value)}>
        <option value="">Todas</option>
        <option value="pending">A receber</option>
        <option value="late">Atrasadas</option>
        <option value="received">Recebidas</option>
        <option value="cancelled">Canceladas</option>
      </TextField>
      <DateField label="Previsto de" value={filter.from} onChange={set("from")} />
      <DateField label="Previsto até" value={filter.until} onChange={set("until")} />
      <TextField select size="small" label="Forma" value={filter.payment_method_id} sx={{ minWidth: 180 }}
        slotProps={{ select: { native: true }, inputLabel: { shrink: true } }}
        onChange={event => set("payment_method_id")(event.target.value)}>
        <option value="">Todas</option>
        {(methods.data ?? []).map(item => <option key={item.id} value={item.id}>{item.description}</option>)}
      </TextField>
      <TextField size="small" label="Buscar" value={filter.q} sx={{ flex: 1 }}
        onChange={event => set("q")(event.target.value)} />
      {canWrite && due.length > 1 && <Button variant="outlined" disabled={submit.saving}
        onClick={() => {
          if (window.confirm(`Marcar ${due.length} lançamentos como recebidos hoje, pelo líquido?`)) {
            void submit.run(() => adminApi.receiveReceivables(
              token, establishmentId, due.map(row => row.id), today()));
          }
        }}>Receber {due.length} vencidos</Button>}
    </Stack>
    {submit.error && <Alert severity="error">{submit.error}</Alert>}
    {list.data?.truncated && <Alert severity="info">
      Mostrando os primeiros 1000 lançamentos; os totais somam só eles. Refine os filtros.</Alert>}
    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 2, backgroundColor: "background.paper", overflow: "hidden" }}>
      <DataGrid columns={columns} rows={list.data?.data ?? []} getKey={row => row.id} minHeight={320}
        loading={list.isLoading} error={list.error ? errorText(list.error) : null}
        onRetry={() => void list.refetch()} onRowClick={row => setSelected(row)}
        emptyTitle="Nada neste filtro"
        emptyDescription="As vendas em cartão, Pix e vales aparecem aqui sozinhas." />
    </Box>
    {creating && <CreateDialog onClose={() => setCreating(false)} />}
    {selected && <DetailDialog key={selected.id} row={selected} canWrite={canWrite}
      onClose={() => setSelected(null)} />}
  </Box>;
}

function DetailDialog({ row, canWrite, onClose }: { row: Receivable; canWrite: boolean; onClose: () => void }) {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const submit = useSubmit();
  const [receivedOn, setReceivedOn] = useState(today);
  const [amount, setAmount] = useState(() => formatCentsInput(row.net_cents));
  const [reason, setReason] = useState("");
  const open = row.status === "pending" || row.status === "late";
  const cents = parseCents(amount);

  return <Dialog open onClose={onClose} fullWidth maxWidth="sm">
    <DialogTitle>{describe(row)}</DialogTitle>
    <DialogContent dividers>
      <Stack spacing={2}>
        <Stack direction="row" spacing={1.5} alignItems="center">
          <StatusBadge label={badges[row.status][0]} tone={badges[row.status][1]} />
          <Typography>
            Bruto {formatCents(row.gross_cents)} · taxa {formatCents(row.fee_cents)}
            {" · "}líquido <strong>{formatCents(row.net_cents)}</strong>
          </Typography>
        </Stack>
        <Typography sx={{ color: "text.secondary" }}>
          {row.manual ? "Lançamento manual" : `Venda de ${formatDate(row.sale_date)}`}
          {" · "}previsto para {formatDate(row.expected_date)}
          {row.received_on ? ` · recebido ${formatCents(row.received_cents)} em ${formatDate(row.received_on)}` : ""}
          {row.cancel_reason ? ` · cancelado: ${row.cancel_reason}` : ""}
        </Typography>
        {canWrite && open && <Stack component="form" direction={{ xs: "column", sm: "row" }} spacing={1.5}
          onSubmit={event => {
            event.preventDefault();
            if (cents !== null && cents > 0) {
              void submit.run(() => adminApi.receiveReceivables(
                token, auth.establishmentId, [row.id], receivedOn, cents), onClose);
            }
          }}>
          <TextField size="small" label="Valor depositado" value={amount} sx={{ flex: 1 }}
            slotProps={{ htmlInput: { inputMode: "decimal" } }}
            onChange={event => setAmount(event.target.value)} />
          <DateField label="Recebido em" value={receivedOn} onChange={setReceivedOn} />
          <Button type="submit" variant="contained" disabled={submit.saving || !cents || cents < 0}>
            Receber</Button>
        </Stack>}
        {canWrite && (row.status === "received" || (open && row.manual)) &&
          <Stack direction={{ xs: "column", sm: "row" }} spacing={1.5}>
            <TextField size="small" label="Motivo" value={reason} sx={{ flex: 1 }}
              slotProps={{ htmlInput: { maxLength: 140 } }}
              onChange={event => setReason(event.target.value)} />
            <Button color="error" disabled={reason.trim().length < 3 || submit.saving}
              onClick={() => void submit.run(() => adminApi.changeReceivable(token, auth.establishmentId,
                row.id, row.status === "received" ? "reopen" : "cancel", reason.trim()), onClose)}>
              {row.status === "received" ? "Desfazer recebimento" : "Cancelar lançamento"}
            </Button>
          </Stack>}
        {submit.error && <Alert severity="error">{submit.error}</Alert>}
      </Stack>
    </DialogContent>
    <DialogActions><Button onClick={onClose}>Fechar</Button></DialogActions>
  </Dialog>;
}

function CreateDialog({ onClose }: { onClose: () => void }) {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const companyId = auth.selected?.company.id ?? "";
  const submit = useSubmit();
  const categories = useQuery({
    queryKey: ["admin-income-categories", companyId], staleTime: 0,
    queryFn: () => adminApi.incomeCategories(token, companyId),
  });
  const [form, setForm] = useState(() => ({
    description: "", categoryId: "", amount: "", expected: today(), key: newIdempotencyKey(),
  }));
  const change = (field: "description" | "categoryId" | "amount" | "expected", value: string) =>
    setForm(current => ({ ...current, [field]: value, key: newIdempotencyKey() }));
  const cents = parseCents(form.amount);
  const valid = Boolean(form.description.trim() && form.categoryId && form.expected && cents && cents > 0);

  return <Dialog open onClose={onClose} fullWidth maxWidth="sm">
    <DialogTitle>Nova receita</DialogTitle>
    <Box component="form" onSubmit={event => {
      event.preventDefault();
      if (!valid || !cents) return;
      void submit.run(() => adminApi.createReceivable(token, auth.establishmentId, {
        category_id: form.categoryId, description: form.description.trim(),
        expected_date: form.expected, amount_cents: cents, idempotency_key: form.key,
      }), onClose);
    }}>
      <DialogContent dividers>
        <Stack spacing={1.5}>
          <TextField size="small" label="Descrição" value={form.description} required
            slotProps={{ htmlInput: { maxLength: 120 } }}
            onChange={event => change("description", event.target.value)} />
          <TextField select size="small" label="Categoria" value={form.categoryId}
            slotProps={{ select: { native: true }, inputLabel: { shrink: true } }}
            onChange={event => change("categoryId", event.target.value)}>
            <option value="">Selecione</option>
            {(categories.data ?? []).map(item => <option key={item.id} value={item.id}>{item.name}</option>)}
          </TextField>
          <Stack direction={{ xs: "column", sm: "row" }} spacing={1.5}>
            <TextField size="small" label="Valor" value={form.amount} sx={{ flex: 1 }}
              slotProps={{ htmlInput: { inputMode: "decimal" } }}
              onChange={event => change("amount", event.target.value)} />
            <DateField label="Previsto para" value={form.expected}
              onChange={value => change("expected", value)} />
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
