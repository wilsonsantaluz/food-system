import { Box, Button, Stack, Typography } from "@mui/material";
import Grid from "@mui/material/Grid";
import RestaurantMenuRounded from "@mui/icons-material/RestaurantMenuRounded";
import HandshakeRounded from "@mui/icons-material/HandshakeRounded";
import TableRestaurantRounded from "@mui/icons-material/TableRestaurantRounded";
import WarningAmberRounded from "@mui/icons-material/WarningAmberRounded";
import ArrowForwardRounded from "@mui/icons-material/ArrowForwardRounded";
import TodayRounded from "@mui/icons-material/TodayRounded";
import CalendarMonthRounded from "@mui/icons-material/CalendarMonthRounded";
import ConfirmationNumberRounded from "@mui/icons-material/ConfirmationNumberRounded";
import HourglassBottomRounded from "@mui/icons-material/HourglassBottomRounded";
import { useQuery } from "@tanstack/react-query";
import { Link as RouterLink } from "react-router-dom";
import { formatCents } from "../../shared/api/client";
import { adminApi } from "./adminApi";
import {
  DashboardCard, EmptyState, ErrorState, LoadingState, PageHeader, SectionCard, StatusBadge,
} from "../../shared/components/admin/primitives";
import {
  formatDateTime, formatMilli, movementKindLabel, movementTone,
} from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";

/** Data comercial local no formato AAAA-MM-DD, sem deslocamento de fuso. */
function isoDate(date: Date): string {
  const month = String(date.getMonth() + 1).padStart(2, "0");
  const day = String(date.getDate()).padStart(2, "0");
  return `${date.getFullYear()}-${month}-${day}`;
}

export function DashboardPage() {
  const auth = useOperationsAuth();
  const token = auth.token;
  const companyId = auth.selected?.company.id ?? "";
  const establishmentId = auth.establishmentId;
  const permissions = auth.contexts?.permissions ?? [];
  const enabled = Boolean(token) && Boolean(companyId) && Boolean(establishmentId);
  const can = (permission: string) => permissions.includes(`${permission}.read`);

  const products = useQuery({
    queryKey: ["admin-dash", "products", companyId],
    queryFn: () => adminApi.list(token!, "company", companyId, "products",
      { pageSize: 1, active: true }),
    enabled: enabled && can("catalog"),
  });
  const customers = useQuery({
    queryKey: ["admin-dash", "customers", companyId],
    queryFn: () => adminApi.list(token!, "company", companyId, "customers",
      { pageSize: 1, active: true }),
    enabled: enabled && can("customers"),
  });
  const tables = useQuery({
    queryKey: ["admin-dash", "tables", establishmentId],
    queryFn: () => adminApi.list(token!, "establishment", establishmentId, "tables",
      { pageSize: 1, active: true }),
    enabled: enabled && can("floor"),
  });
  const lowStock = useQuery({
    queryKey: ["admin-dash", "low-stock", establishmentId],
    queryFn: () => adminApi.balances(token!, establishmentId, { belowMinimum: true, limit: 50 }),
    enabled: enabled && can("stock"),
  });
  const movements = useQuery({
    queryKey: ["admin-dash", "movements", establishmentId],
    queryFn: () => adminApi.movements(token!, establishmentId, { limit: 8 }),
    enabled: enabled && can("stock"),
  });

  const today = isoDate(new Date());
  const monthStart = `${today.slice(0, 7)}-01`;
  const canOrders = can("orders");
  const salesToday = useQuery({
    queryKey: ["admin-dash", "sales-today", establishmentId, today],
    queryFn: () => adminApi.salesReport(token!, establishmentId, { from: today, to: today }),
    enabled: enabled && canOrders,
  });
  const salesMonth = useQuery({
    queryKey: ["admin-dash", "sales-month", establishmentId, monthStart, today],
    queryFn: () => adminApi.salesReport(token!, establishmentId,
      { from: monthStart, to: today }),
    enabled: enabled && canOrders,
  });

  const productTotal = products.data?.meta.total;
  const customerTotal = customers.data?.meta.total;
  const tableTotal = tables.data?.meta.total;
  const low = lowStock.data ?? [];

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title={`Olá, ${auth.contexts?.display_name ?? auth.contexts?.login}`}
      description={`Resumo operacional de ${auth.selected?.company.name} · ${auth.selected?.unit.name}.`}
      actions={<Button component={RouterLink} to="/admin/estoque/saldos"
        endIcon={<ArrowForwardRounded />}>Ver saldos</Button>} />

    <Grid container spacing={2} sx={{ mb: 3 }}>
      <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
        <DashboardCard label="Produtos ativos" icon={<RestaurantMenuRounded fontSize="small" />}
          value={productTotal ?? "—"} tone="info"
          hint="Itens disponíveis para venda ou insumo no catálogo da empresa." />
      </Grid>
      <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
        <DashboardCard label="Clientes" icon={<HandshakeRounded fontSize="small" />}
          value={customerTotal ?? "—"} tone="success"
          hint="Cadastros ativos usados no salão e na entrega." />
      </Grid>
      <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
        <DashboardCard label="Mesas ativas" icon={<TableRestaurantRounded fontSize="small" />}
          value={tableTotal ?? "—"} tone="neutral" hint="Mesas disponíveis nesta filial." />
      </Grid>
      <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
        <DashboardCard label="Abaixo do mínimo" icon={<WarningAmberRounded fontSize="small" />}
          value={lowStock.isLoading ? "…" : low.length}
          tone={low.length > 0 ? "warning" : "success"}
          hint={low.length > 0 ? "Produtos que precisam de reposição."
            : "Nenhum produto abaixo do estoque mínimo."} />
      </Grid>
      {canOrders && <>
        <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
          <DashboardCard label="Vendas hoje" icon={<TodayRounded fontSize="small" />}
            value={salesToday.data ? formatCents(salesToday.data.gross_cents) : "—"}
            tone="success" hint={`${salesToday.data?.orders_count ?? 0} pedidos hoje.`} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
          <DashboardCard label="Vendas no mês" icon={<CalendarMonthRounded fontSize="small" />}
            value={salesMonth.data ? formatCents(salesMonth.data.gross_cents) : "—"}
            tone="success" hint={`${salesMonth.data?.orders_count ?? 0} pedidos no mês.`} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
          <DashboardCard label="Ticket médio (mês)"
            icon={<ConfirmationNumberRounded fontSize="small" />}
            value={salesMonth.data ? formatCents(salesMonth.data.average_ticket_cents) : "—"}
            tone="info" hint="Média por pedido no mês corrente." />
        </Grid>
        <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
          <DashboardCard label="Em aberto (mês)"
            icon={<HourglassBottomRounded fontSize="small" />}
            value={salesMonth.data ? formatCents(salesMonth.data.open_cents) : "—"}
            tone={(salesMonth.data?.open_cents ?? 0) > 0 ? "warning" : "neutral"}
            hint="Saldo ainda não recebido no mês." />
        </Grid>
      </>}
    </Grid>

    <Grid container spacing={2} sx={{ flex: 1, minHeight: 0 }}>
      <Grid size={{ xs: 12, lg: 4 }} sx={{ display: "flex" }}>
        <SectionCard title="Reposição recomendada"
          description="Saldos abaixo do mínimo definido na política do produto."
          actions={<Button component={RouterLink} to="/admin/estoque/saldos" size="small"
            endIcon={<ArrowForwardRounded fontSize="small" />}>Saldos</Button>}
        >
          {lowStock.isLoading ? <LoadingState rows={4} />
            : lowStock.error ? <ErrorState
              message={lowStock.error instanceof Error ? lowStock.error.message : "Falha ao consultar."}
              onRetry={() => void lowStock.refetch()} />
              : low.length === 0 ? <EmptyState title="Estoque em dia"
                description="Nenhum produto atingiu o mínimo configurado." />
                : <Stack divider={<Box sx={{ borderTop: 1, borderColor: "divider" }} />}>
                  {low.slice(0, 6).map(item => <Stack key={`${item.warehouse_id}:${item.product_id}`}
                    direction="row" justifyContent="space-between" alignItems="center"
                    spacing={2} sx={{ px: 2.5, py: 1.5 }}>
                    <Box sx={{ minWidth: 0 }}>
                      <Typography sx={{ fontWeight: 600, fontSize: 14 }} noWrap>
                        {item.product_description}
                      </Typography>
                      <Typography sx={{ fontSize: 12.5, color: "text.secondary" }} noWrap>
                        {item.product_code} · {item.warehouse_name}
                      </Typography>
                    </Box>
                    <Stack alignItems="flex-end" spacing={0.5}>
                      <StatusBadge tone="warning"
                        label={`${formatMilli(item.available_milli)} / ${formatMilli(item.minimum_milli)}`} />
                      <Typography sx={{ fontSize: 12, color: "text.secondary" }}>
                        disponível / mínimo
                      </Typography>
                    </Stack>
                  </Stack>)}
                </Stack>}
        </SectionCard>
      </Grid>

      <Grid size={{ xs: 12, lg: 4 }} sx={{ display: "flex" }}>
        <SectionCard title="Últimas movimentações"
          description="Entradas, saídas e transferências registradas na filial."
          actions={<Button component={RouterLink} to="/admin/estoque/movimentacoes" size="small"
            endIcon={<ArrowForwardRounded fontSize="small" />}>Histórico</Button>}
        >
          {movements.isLoading ? <LoadingState rows={4} />
            : movements.error ? <ErrorState
              message={movements.error instanceof Error ? movements.error.message : "Falha ao consultar."}
              onRetry={() => void movements.refetch()} />
              : (movements.data ?? []).length === 0 ? <EmptyState title="Sem movimentações"
                description="As entradas e saídas de estoque aparecerão aqui." />
                : <Stack divider={<Box sx={{ borderTop: 1, borderColor: "divider" }} />}>
                  {(movements.data ?? []).slice(0, 6).map(movement =>
                    <Stack key={movement.id} direction="row" justifyContent="space-between"
                      alignItems="center" spacing={2} sx={{ px: 2.5, py: 1.4 }}>
                      <Box sx={{ minWidth: 0 }}>
                        <Typography sx={{ fontWeight: 600, fontSize: 14 }} noWrap>
                          {movement.product_description ?? movement.product_code ?? movement.product_id}
                        </Typography>
                        <Typography sx={{ fontSize: 12.5, color: "text.secondary" }} noWrap>
                          {movement.warehouse_name ?? "Depósito"} · {formatDateTime(movement.occurred_at)}
                        </Typography>
                      </Box>
                      <Stack direction="row" spacing={1.5} alignItems="center" sx={{ flex: "none" }}>
                        <StatusBadge label={movementKindLabel(movement.kind)}
                          tone={movementTone(movement.kind)} />
                        <Typography sx={{ fontFamily: "monospace", fontSize: 13.5 }}>
                          {formatMilli(movement.quantity_milli)}
                        </Typography>
                      </Stack>
                    </Stack>)}
                </Stack>}
        </SectionCard>
      </Grid>

      {canOrders && <Grid size={{ xs: 12, lg: 4 }} sx={{ display: "flex" }}>
        <SectionCard title="Top produtos do mês"
          description="Produtos com maior receita no mês corrente."
          actions={<Button component={RouterLink} to="/admin/gestao/vendas" size="small"
            endIcon={<ArrowForwardRounded fontSize="small" />}>Relatório</Button>}
        >
          {salesMonth.isLoading ? <LoadingState rows={4} />
            : salesMonth.error ? <ErrorState
              message={salesMonth.error instanceof Error ? salesMonth.error.message
                : "Falha ao consultar."}
              onRetry={() => void salesMonth.refetch()} />
              : (salesMonth.data?.top_products ?? []).length === 0
                ? <EmptyState title="Sem vendas no mês"
                  description="Os produtos mais vendidos aparecerão aqui." />
                : <Stack divider={<Box sx={{ borderTop: 1, borderColor: "divider" }} />}>
                  {(salesMonth.data?.top_products ?? []).slice(0, 6).map(item =>
                    <Stack key={item.product_id} direction="row" justifyContent="space-between"
                      alignItems="center" spacing={2} sx={{ px: 2.5, py: 1.4 }}>
                      <Box sx={{ minWidth: 0 }}>
                        <Typography sx={{ fontWeight: 600, fontSize: 14 }} noWrap>
                          {item.product_description}
                        </Typography>
                        <Typography sx={{ fontSize: 12.5, color: "text.secondary" }} noWrap>
                          {item.product_code} · {formatMilli(item.quantity_milli)} un.
                        </Typography>
                      </Box>
                      <Typography sx={{ fontFamily: "monospace", fontSize: 13.5, flex: "none" }}>
                        {formatCents(item.total_cents)}
                      </Typography>
                    </Stack>)}
                </Stack>}
        </SectionCard>
      </Grid>}
    </Grid>
  </Box>;
}
