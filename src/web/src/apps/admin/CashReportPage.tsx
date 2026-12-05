import { useState } from "react";
import type { ReactNode } from "react";
import {
  Box, Dialog, DialogContent, DialogTitle, IconButton, Stack, TextField, Typography,
} from "@mui/material";
import Grid from "@mui/material/Grid";
import CloseRounded from "@mui/icons-material/CloseRounded";
import { useQuery } from "@tanstack/react-query";
import type { CashSession, CashSessionMovement, CashSessionTotal } from "../../shared/api/admin";
import { formatCents } from "../../shared/api/client";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import {
  EmptyState, ErrorState, LoadingState, PageHeader, StatusBadge, type Tone,
} from "../../shared/components/admin/primitives";
import { formatDate, formatDateTime, formatSignedCents } from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";

const movementLabels: Record<string, { label: string; tone: Tone }> = {
  supply: { label: "Suprimento", tone: "success" },
  withdrawal: { label: "Sangria", tone: "danger" },
  payment: { label: "Recebimento", tone: "info" },
  change: { label: "Troco", tone: "warning" },
};

const movementLabel = (kind: string) => movementLabels[kind] ?? { label: kind, tone: "neutral" as Tone };

function todayIso(): string {
  const now = new Date();
  const month = String(now.getMonth() + 1).padStart(2, "0");
  const day = String(now.getDate()).padStart(2, "0");
  return `${now.getFullYear()}-${month}-${day}`;
}

function statusBadge(status: string) {
  return status === "open"
    ? <StatusBadge label="Aberto" tone="success" />
    : <StatusBadge label="Fechado" tone="neutral" />;
}

const sessionColumns: Column<CashSession>[] = [
  { key: "operator", header: "Operador", render: row => row.operator_name ?? "—" },
  { key: "date", header: "Data", width: 120, render: row => formatDate(row.business_date) },
  { key: "status", header: "Status", width: 120, render: row => statusBadge(row.status) },
  { key: "opening", header: "Abertura", align: "right", width: 130, render: row => money(row.opening_cents) },
  { key: "expected", header: "Esperado", align: "right", width: 130, render: row => money(row.expected_cents) },
  { key: "counted", header: "Contado", align: "right", width: 130,
    render: row => row.counted_cents === null ? "—" : money(row.counted_cents) },
  { key: "difference", header: "Diferença", align: "right", width: 140, render: row =>
    difference(row.difference_cents) },
];

const totalColumns: Column<CashSessionTotal>[] = [
  { key: "method", header: "Forma de pagamento", render: row => row.method_description },
  { key: "expected", header: "Esperado", align: "right", width: 150, render: row => money(row.expected_cents) },
  { key: "counted", header: "Contado", align: "right", width: 150,
    render: row => row.counted_cents === null ? "—" : money(row.counted_cents) },
  { key: "difference", header: "Diferença", align: "right", width: 150,
    render: row => difference(row.difference_cents) },
];

const movementColumns: Column<CashSessionMovement>[] = [
  { key: "when", header: "Momento", width: 160, render: row => formatDateTime(row.created_at) },
  { key: "kind", header: "Tipo", width: 140, render: row =>
    <StatusBadge label={movementLabel(row.kind).label} tone={movementLabel(row.kind).tone} /> },
  { key: "method", header: "Forma", render: row => row.method_description },
  { key: "origin", header: "Origem", width: 130, render: row =>
    row.order_number ? `Comanda #${row.order_number}`
      : row.table_identification ? `Mesa ${row.table_identification}` : "—" },
  { key: "detail", header: "Detalhe", render: row =>
    <Typography sx={{ fontSize: 13.5, color: "text.secondary" }} noWrap>
      {row.reason ?? row.created_by}</Typography> },
  { key: "amount", header: "Valor", align: "right", width: 130, render: row =>
    <Box component="span" sx={{ fontFamily: "monospace", fontWeight: 600 }}>
      {formatSignedCents(row.amount_cents)}</Box> },
];

function money(cents: number) {
  return <Box component="span" sx={{ fontFamily: "monospace", fontWeight: 600 }}>
    {formatCents(cents)}</Box>;
}

function difference(cents: number | null) {
  return <Box component="span" sx={{ fontFamily: "monospace", fontWeight: 600,
    color: cents !== null && cents < 0 ? "error.main" : "text.primary" }}>
    {formatSignedCents(cents)}</Box>;
}

export function CashReportPage() {
  const auth = useOperationsAuth();
  const token = auth.token;
  const establishmentId = auth.establishmentId;
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("cash.manage");

  const [date, setDate] = useState(todayIso);
  const [selectedId, setSelectedId] = useState<string | null>(null);

  const sessions = useQuery({
    queryKey: ["admin-cash-sessions", establishmentId, date],
    queryFn: () => adminApi.cashSessions(token!, establishmentId, { date }),
    enabled: canRead && Boolean(token) && Boolean(establishmentId),
  });

  const detail = useQuery({
    queryKey: ["admin-cash-session", establishmentId, selectedId],
    queryFn: () => adminApi.cashSession(token!, establishmentId, selectedId!),
    enabled: canRead && Boolean(token) && Boolean(establishmentId) && selectedId !== null,
  });

  if (!canRead) {
    return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
      <PageHeader title="Fechamento de caixa"
        description="Sessões de caixa, esperado, contado e diferenças por forma de pagamento." />
      <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2,
        backgroundColor: "background.paper" }}>
        <EmptyState title="Acesso restrito ao caixa"
          description="Seu perfil não possui a permissão cash.manage. Peça ao administrador para liberar o módulo de caixa." />
      </Box>
    </Box>;
  }

  const rows = sessions.data ?? [];
  const open = rows.filter(session => session.status === "open").length;

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Fechamento de caixa"
      description="Sessões do dia com valores esperados, contados e diferenças. Toque em uma sessão para ver o detalhe."
      actions={<TextField type="date" size="small" label="Data" value={date} sx={{ width: 180 }}
        slotProps={{ inputLabel: { shrink: true } }}
        onChange={event => { setDate(event.target.value || todayIso()); setSelectedId(null); }} />} />

    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 2, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <DataGrid columns={sessionColumns} rows={rows} getKey={row => row.id} minHeight={320}
        loading={sessions.isLoading}
        error={sessions.error instanceof Error ? sessions.error.message : null}
        onRetry={() => void sessions.refetch()}
        onRowClick={row => setSelectedId(row.id)}
        emptyTitle="Nenhuma sessão de caixa"
        emptyDescription={`Não há caixa aberto ou fechado em ${formatDate(date)}.`}
        footer={<Stack direction={{ xs: "column", sm: "row" }} spacing={2}
          justifyContent="space-between">
          <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
            {rows.length} {rows.length === 1 ? "sessão" : "sessões"} em {formatDate(date)}
          </Typography>
          <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
            {open} {open === 1 ? "aberta" : "abertas"} · somente leitura
          </Typography>
        </Stack>} />
    </Box>

    <Dialog open={selectedId !== null} onClose={() => setSelectedId(null)}
      fullWidth maxWidth="lg">
      <DialogTitle sx={{ display: "flex", alignItems: "center", justifyContent: "space-between",
        gap: 2, pr: 1 }}>
        <Box>
          <Typography component="span" sx={{
            fontFamily: theme => theme.typography.h1.fontFamily, fontWeight: 400, fontSize: 24 }}>
            Detalhe da sessão
          </Typography>
          {detail.data && <Typography sx={{ fontSize: 13.5, color: "text.secondary" }}>
            {detail.data.operator_name ?? "Operador"} · {formatDate(detail.data.business_date)}
            {detail.data.closed_at ? ` · fechada em ${formatDateTime(detail.data.closed_at)}` : ""}
          </Typography>}
        </Box>
        <IconButton aria-label="Fechar" onClick={() => setSelectedId(null)}>
          <CloseRounded />
        </IconButton>
      </DialogTitle>
      <DialogContent dividers>
        {detail.isLoading ? <LoadingState rows={4} />
          : detail.error ? <ErrorState
            message={detail.error instanceof Error ? detail.error.message : "Falha ao consultar."}
            onRetry={() => void detail.refetch()} />
            : detail.data ? <SessionDetail session={detail.data} />
              : null}
      </DialogContent>
    </Dialog>
  </Box>;
}

function SessionDetail({ session }: { session: CashSession }) {
  return <Grid container spacing={2.5}>
    <Grid size={{ xs: 12, md: 4 }}>
      <Stack spacing={1} sx={{ p: 2, border: 1, borderColor: "divider", borderRadius: 2 }}>
        <DetailLine label="Status" value={statusBadge(session.status)} />
        <DetailLine label="Abertura" value={money(session.opening_cents)} />
        <DetailLine label="Esperado" value={money(session.expected_cents)} />
        <DetailLine label="Contado"
          value={session.counted_cents === null ? "—" : money(session.counted_cents)} />
        <DetailLine label="Diferença" value={difference(session.difference_cents)} />
        {session.opening_note && <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
          {session.opening_note}</Typography>}
        {session.closing_note && <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
          {session.closing_note}</Typography>}
      </Stack>
    </Grid>
    <Grid size={{ xs: 12, md: 8 }}>
      <Typography sx={{ fontWeight: 600, fontSize: 15, mb: 1 }}>
        Totais por forma de pagamento
      </Typography>
      <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2, overflow: "hidden" }}>
        <DataGrid columns={totalColumns} rows={session.totals} getKey={row => row.payment_method_id}
          minHeight={140} emptyTitle="Sem formas de pagamento"
          emptyDescription="Nenhum recebimento nesta sessão." />
      </Box>
    </Grid>
    <Grid size={{ xs: 12 }}>
      <Typography sx={{ fontWeight: 600, fontSize: 15, mb: 1 }}>Movimentações</Typography>
      <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2, overflow: "hidden" }}>
        <DataGrid columns={movementColumns} rows={session.movements} getKey={row => row.id}
          minHeight={180} emptyTitle="Sem movimentações"
          emptyDescription="A sessão ainda não registrou suprimentos, sangrias ou recebimentos." />
      </Box>
    </Grid>
  </Grid>;
}

function DetailLine({ label, value }: { label: string; value: ReactNode }) {
  return <Stack direction="row" justifyContent="space-between" alignItems="center" spacing={2}>
    <Typography sx={{ fontSize: 13, color: "text.secondary" }}>{label}</Typography>
    <Box sx={{ fontSize: 14, fontWeight: 600 }}>{value}</Box>
  </Stack>;
}
