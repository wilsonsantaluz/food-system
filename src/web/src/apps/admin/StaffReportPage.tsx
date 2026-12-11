import { useState } from "react";
import { Box, Button, Stack, TextField, Typography } from "@mui/material";
import Grid from "@mui/material/Grid";
import ReceiptLongRounded from "@mui/icons-material/ReceiptLongRounded";
import PaidRounded from "@mui/icons-material/PaidRounded";
import PercentRounded from "@mui/icons-material/PercentRounded";
import { useQuery } from "@tanstack/react-query";
import type { StaffOrderLine, StaffPersonTotal } from "../../shared/api/admin";
import { formatCents } from "../../shared/api/client";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import {
  DashboardCard, EmptyState, PageHeader, SectionCard,
} from "../../shared/components/admin/primitives";
import { formatDate } from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";

type Period = { from: string; to: string };

const money = (cents: number) => <Box component="span" sx={{ fontFamily: "monospace", fontWeight: 600 }}>
  {formatCents(cents)}</Box>;

/** Atendimento por pessoa e comissão por função (pedidos pagos; base = consumo sem a taxa de serviço). */
export function StaffReportPage() {
  const auth = useOperationsAuth();
  const token = auth.token;
  const establishmentId = auth.establishmentId;
  const canRead = (auth.contexts?.permissions ?? []).includes("financial_reports.read");
  const [draft, setDraft] = useState<Period>({ from: "", to: "" });
  const [period, setPeriod] = useState<Period>({ from: "", to: "" });

  const report = useQuery({
    queryKey: ["admin-staff-report", establishmentId, period.from, period.to],
    queryFn: () => adminApi.staffReport(token!, establishmentId, {
      from: period.from || undefined, to: period.to || undefined,
    }),
    enabled: canRead && Boolean(token) && Boolean(establishmentId),
  });

  if (!canRead) {
    return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
      <PageHeader title="Equipe e comissão"
        description="Pedidos atendidos e comissão por pessoa no período." />
      <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2, backgroundColor: "background.paper" }}>
        <EmptyState title="Acesso restrito"
          description="Seu perfil não possui a permissão de relatórios financeiros." />
      </Box>
    </Box>;
  }

  const data = report.data;
  const periodLabel = period.from || period.to
    ? `${period.from ? formatDate(period.from) : "início"} a ${period.to ? formatDate(period.to) : "hoje"}`
    : "Últimos 30 dias";

  const people: Column<StaffPersonTotal>[] = [
    { key: "name", header: "Pessoa", render: row =>
      <Box component="span" sx={{ fontWeight: 600 }}>{row.user_name || "Sem responsável"}</Box> },
    { key: "role", header: "Função", width: 160, render: row => row.staff_role_name || "—" },
    { key: "orders", header: "Pedidos", align: "right", width: 90, render: row => row.orders },
    { key: "base", header: "Consumo", align: "right", width: 130, render: row => money(row.base_cents) },
    { key: "bps", header: "%", align: "right", width: 70, render: row =>
      row.commission_bps ? (row.commission_bps / 100).toLocaleString("pt-BR") : "—" },
    { key: "commission", header: "Comissão", align: "right", width: 130, render: row =>
      money(row.commission_cents) },
  ];
  const orders: Column<StaffOrderLine>[] = [
    { key: "date", header: "Data", width: 110, render: row => formatDate(row.business_date) },
    { key: "number", header: "Pedido", width: 90, render: row => `#${row.order_number}` },
    { key: "table", header: "Mesa", width: 90, render: row => row.table_name || "—" },
    { key: "who", header: "Atendido por", render: row => row.user_name || "Sem responsável" },
    { key: "base", header: "Consumo", align: "right", width: 130, render: row => money(row.base_cents) },
    { key: "commission", header: "Comissão", align: "right", width: 130, render: row =>
      money(row.commission_cents) },
  ];

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Equipe e comissão"
      description="Quem atendeu cada pedido pago e a comissão da função. A base é o consumo sem a taxa de serviço."
      actions={<Stack direction={{ xs: "column", sm: "row" }} spacing={1} useFlexGap>
        <TextField type="date" size="small" label="De" value={draft.from} sx={{ width: 170 }}
          slotProps={{ inputLabel: { shrink: true } }}
          onChange={event => setDraft(current => ({ ...current, from: event.target.value }))} />
        <TextField type="date" size="small" label="Até" value={draft.to} sx={{ width: 170 }}
          slotProps={{ inputLabel: { shrink: true } }}
          onChange={event => setDraft(current => ({ ...current, to: event.target.value }))} />
        <Button variant="contained" disabled={report.isFetching}
          onClick={() => setPeriod({ from: draft.from, to: draft.to })}>Aplicar</Button>
      </Stack>} />

    <Grid container spacing={2} sx={{ mb: 3 }}>
      <Grid size={{ xs: 12, sm: 4 }}>
        <DashboardCard label="Pedidos atendidos" icon={<ReceiptLongRounded fontSize="small" />}
          value={data ? data.orders_count : report.isLoading ? "…" : "—"} tone="info" hint={periodLabel} />
      </Grid>
      <Grid size={{ xs: 12, sm: 4 }}>
        <DashboardCard label="Consumo" icon={<PaidRounded fontSize="small" />}
          value={data ? formatCents(data.base_cents) : report.isLoading ? "…" : "—"} tone="success"
          hint="Subtotal menos desconto, sem taxa de serviço." />
      </Grid>
      <Grid size={{ xs: 12, sm: 4 }}>
        <DashboardCard label="Comissão total" icon={<PercentRounded fontSize="small" />}
          value={data ? formatCents(data.commission_cents) : report.isLoading ? "…" : "—"} tone="warning"
          hint="Só funções marcadas como comissionadas." />
      </Grid>
    </Grid>

    {report.error && <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2,
      backgroundColor: "background.paper", mb: 2 }}>
      <EmptyState title="Falha ao consultar o relatório"
        description={report.error instanceof Error ? report.error.message : "Tente novamente."}
        action={<Button onClick={() => void report.refetch()}>Tentar novamente</Button>} />
    </Box>}

    <Stack spacing={2}>
      <SectionCard title="Por pessoa" description="Pedidos e comissão agrupados por quem atendeu.">
        <DataGrid columns={people} rows={data?.people ?? []} getKey={row => row.user_id || "none"}
          loading={report.isLoading} minHeight={180} emptyTitle="Sem atendimentos no período"
          emptyDescription="Vincule as pessoas às funções em Administração → Equipe." />
      </SectionCard>
      <SectionCard title="Histórico de atendimento" description="Pedidos pagos mais recentes (até 500).">
        <DataGrid columns={orders} rows={data?.orders ?? []}
          getKey={row => `${row.business_date}-${row.order_number}`} loading={report.isLoading}
          minHeight={220} emptyTitle="Sem pedidos pagos no período" />
      </SectionCard>
    </Stack>
    <Typography sx={{ fontSize: 12.5, color: "text.secondary", mt: 1.5 }}>
      O responsável é quem iniciou o atendimento no tablet; sem tablet, quem abriu o pedido.
    </Typography>
  </Box>;
}
