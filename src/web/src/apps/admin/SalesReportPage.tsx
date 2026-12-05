import { useState } from "react";
import { Box, Button, Stack, TextField, Typography } from "@mui/material";
import Grid from "@mui/material/Grid";
import ReceiptLongRounded from "@mui/icons-material/ReceiptLongRounded";
import PaidRounded from "@mui/icons-material/PaidRounded";
import AccountBalanceWalletRounded from "@mui/icons-material/AccountBalanceWalletRounded";
import HourglassBottomRounded from "@mui/icons-material/HourglassBottomRounded";
import ConfirmationNumberRounded from "@mui/icons-material/ConfirmationNumberRounded";
import { useQuery } from "@tanstack/react-query";
import type {
  SalesChannelTotal, SalesPaymentTotal, SalesProductTotal,
} from "../../shared/api/admin";
import { formatCents } from "../../shared/api/client";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import {
  DashboardCard, EmptyState, PageHeader, SectionCard,
} from "../../shared/components/admin/primitives";
import { formatDate, formatMilli } from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";

const channelLabels: Record<string, string> = {
  salon: "Salão", counter: "Balcão", pickup: "Retirada", delivery: "Delivery",
};

const channelLabel = (channel: string) => channelLabels[channel] ?? channel;

type Period = { from: string; to: string };

export function SalesReportPage() {
  const auth = useOperationsAuth();
  const token = auth.token;
  const establishmentId = auth.establishmentId;
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("orders.read");

  const [draft, setDraft] = useState<Period>({ from: "", to: "" });
  const [period, setPeriod] = useState<Period>({ from: "", to: "" });

  const report = useQuery({
    queryKey: ["admin-sales-report", establishmentId, period.from, period.to],
    queryFn: () => adminApi.salesReport(token!, establishmentId, {
      from: period.from || undefined, to: period.to || undefined,
    }),
    enabled: canRead && Boolean(token) && Boolean(establishmentId),
  });

  if (!canRead) {
    return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
      <PageHeader title="Relatório de vendas"
        description="Totais de pedidos, recebimentos e produtos mais vendidos no período." />
      <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2,
        backgroundColor: "background.paper" }}>
        <EmptyState title="Acesso restrito ao relatório de vendas"
          description="Seu perfil não possui a permissão orders.read. Peça ao administrador para liberar o módulo de pedidos." />
      </Box>
    </Box>;
  }

  const data = report.data;
  const periodLabel = period.from || period.to
    ? `${period.from ? formatDate(period.from) : "início"} a ${period.to ? formatDate(period.to) : "hoje"}`
    : "Últimos 30 dias";

  const apply = () => setPeriod({ from: draft.from, to: draft.to });

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Relatório de vendas"
      description="Pedidos, recebimentos e produtos mais vendidos na filial. Somente leitura."
      actions={<Stack direction={{ xs: "column", sm: "row" }} spacing={1} useFlexGap>
        <TextField type="date" size="small" label="De" value={draft.from} sx={{ width: 170 }}
          slotProps={{ inputLabel: { shrink: true } }}
          onChange={event => setDraft(current => ({ ...current, from: event.target.value }))} />
        <TextField type="date" size="small" label="Até" value={draft.to} sx={{ width: 170 }}
          slotProps={{ inputLabel: { shrink: true } }}
          onChange={event => setDraft(current => ({ ...current, to: event.target.value }))} />
        <Button variant="contained" onClick={apply}
          disabled={report.isFetching}>Aplicar</Button>
      </Stack>} />

    <Grid container spacing={2} sx={{ mb: 3 }}>
      <Grid size={{ xs: 12, sm: 6, lg: 4 }}>
        <DashboardCard label="Pedidos" icon={<ReceiptLongRounded fontSize="small" />}
          value={data ? data.orders_count : report.isLoading ? "…" : "—"} tone="info"
          hint={`${periodLabel} · ${data ? data.items_count : "—"} itens vendidos.`} />
      </Grid>
      <Grid size={{ xs: 12, sm: 6, lg: 4 }}>
        <DashboardCard label="Vendas brutas" icon={<PaidRounded fontSize="small" />}
          value={data ? formatCents(data.gross_cents) : report.isLoading ? "…" : "—"}
          tone="success" hint="Soma dos pedidos considerados no período." />
      </Grid>
      <Grid size={{ xs: 12, sm: 6, lg: 4 }}>
        <DashboardCard label="Recebido" icon={<AccountBalanceWalletRounded fontSize="small" />}
          value={data ? formatCents(data.paid_cents) : report.isLoading ? "…" : "—"}
          tone="success" hint="Valores já liquidados pelos clientes." />
      </Grid>
      <Grid size={{ xs: 12, sm: 6, lg: 4 }}>
        <DashboardCard label="Em aberto" icon={<HourglassBottomRounded fontSize="small" />}
          value={data ? formatCents(data.open_cents) : report.isLoading ? "…" : "—"}
          tone={(data?.open_cents ?? 0) > 0 ? "warning" : "neutral"}
          hint="Saldo ainda não recebido no período." />
      </Grid>
      <Grid size={{ xs: 12, sm: 6, lg: 4 }}>
        <DashboardCard label="Ticket médio" icon={<ConfirmationNumberRounded fontSize="small" />}
          value={data ? formatCents(data.average_ticket_cents) : report.isLoading ? "…" : "—"}
          tone="neutral" hint="Média por pedido no período." />
      </Grid>
    </Grid>

    {report.error && <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2,
      backgroundColor: "background.paper", mb: 2 }}>
      <EmptyState title="Falha ao consultar o relatório"
        description={report.error instanceof Error ? report.error.message : "Tente novamente."}
        action={<Button onClick={() => void report.refetch()}>Tentar novamente</Button>} />
    </Box>}

    <Grid container spacing={2} sx={{ flex: 1, minHeight: 0, alignItems: "flex-start" }}>
      <Grid size={{ xs: 12, lg: 4 }}>
        <SectionCard title="Vendas por canal"
          description="Pedidos e total por canal de atendimento.">
          <ChannelGrid rows={data?.by_channel ?? []} loading={report.isLoading} />
        </SectionCard>
      </Grid>
      <Grid size={{ xs: 12, lg: 4 }}>
        <SectionCard title="Formas de pagamento"
          description="Recebimentos agrupados por forma.">
          <PaymentGrid rows={data?.by_payment ?? []} loading={report.isLoading} />
        </SectionCard>
      </Grid>
      <Grid size={{ xs: 12, lg: 4 }}>
        <SectionCard title="Produtos mais vendidos"
          description="Quantidade e receita no período.">
          <ProductGrid rows={data?.top_products ?? []} loading={report.isLoading} />
        </SectionCard>
      </Grid>
    </Grid>
  </Box>;
}

function ChannelGrid({ rows, loading }: { rows: SalesChannelTotal[]; loading: boolean }) {
  const columns: Column<SalesChannelTotal>[] = [
    { key: "channel", header: "Canal", render: row => channelLabel(row.channel) },
    { key: "orders", header: "Pedidos", align: "right", width: 90, render: row => row.orders },
    { key: "total", header: "Total", align: "right", width: 140, render: row =>
      <Box component="span" sx={{ fontFamily: "monospace", fontWeight: 600 }}>
        {formatCents(row.total_cents)}</Box> },
  ];
  return <DataGrid columns={columns} rows={rows} getKey={row => row.channel}
    loading={loading} minHeight={220} emptyTitle="Sem vendas por canal"
    emptyDescription="Nenhum pedido no período selecionado." />;
}

function PaymentGrid({ rows, loading }: { rows: SalesPaymentTotal[]; loading: boolean }) {
  const columns: Column<SalesPaymentTotal>[] = [
    { key: "method", header: "Forma", render: row => row.name },
    { key: "count", header: "Lançamentos", align: "right", width: 110, render: row => row.count },
    { key: "total", header: "Total", align: "right", width: 140, render: row =>
      <Box component="span" sx={{ fontFamily: "monospace", fontWeight: 600 }}>
        {formatCents(row.total_cents)}</Box> },
  ];
  return <DataGrid columns={columns} rows={rows} getKey={row => row.payment_method_id}
    loading={loading} minHeight={220} emptyTitle="Sem recebimentos"
    emptyDescription="Nenhum pagamento registrado no período." />;
}

function ProductGrid({ rows, loading }: { rows: SalesProductTotal[]; loading: boolean }) {
  const columns: Column<SalesProductTotal>[] = [
    { key: "product", header: "Produto", render: row => <Box sx={{ minWidth: 0 }}>
      <Typography sx={{ fontSize: 14, fontWeight: 600 }} noWrap>
        {row.product_description}</Typography>
      <Typography sx={{ fontSize: 12, color: "text.secondary" }} noWrap>
        {row.product_code}</Typography>
    </Box> },
    { key: "quantity", header: "Qtd.", align: "right", width: 90, render: row =>
      <Box component="span" sx={{ fontFamily: "monospace" }}>
        {formatMilli(row.quantity_milli)}</Box> },
    { key: "total", header: "Total", align: "right", width: 130, render: row =>
      <Box component="span" sx={{ fontFamily: "monospace", fontWeight: 600 }}>
        {formatCents(row.total_cents)}</Box> },
  ];
  return <DataGrid columns={columns} rows={rows} getKey={row => row.product_id}
    loading={loading} minHeight={220} emptyTitle="Sem produtos vendidos"
    emptyDescription="Nenhum item foi vendido no período." />;
}
