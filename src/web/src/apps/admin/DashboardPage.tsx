import { useMemo } from "react";
import { Box, Button, Stack, Tooltip, Typography } from "@mui/material";
import { alpha } from "@mui/material/styles";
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
import { useQueries, useQuery } from "@tanstack/react-query";
import { Link as RouterLink } from "react-router-dom";
import { apiBaseUrl, formatCents } from "../../shared/api/client";
import { createOrdersApi } from "../../features/orders/api";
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

function shiftDays(date: Date, days: number): Date {
  const copy = new Date(date);
  copy.setDate(copy.getDate() + days);
  return copy;
}

const weekDay = new Intl.DateTimeFormat("pt-BR", { weekday: "short" });
const dayMonth = new Intl.DateTimeFormat("pt-BR", { day: "2-digit", month: "2-digit" });

/** Gráfico de barras compacto para a evolução diária de vendas. */
function DailyBars({ data }: { data: Array<{ date: string; cents: number }> }) {
  const max = Math.max(1, ...data.map(item => item.cents));
  return <Box sx={{ display: "flex", alignItems: "flex-end", gap: 1, px: 2.5, pb: 1.5,
    pt: 2, height: 168 }}>
    {data.map(item => {
      const height = Math.max(4, Math.round((item.cents / max) * 112));
      const date = new Date(`${item.date}T12:00:00`);
      return <Tooltip key={item.date} arrow
        title={`${dayMonth.format(date)} · ${formatCents(item.cents)}`}>
        <Stack alignItems="center" spacing={0.5} sx={{ flex: 1, minWidth: 0, height: "100%",
          justifyContent: "flex-end", cursor: "default" }}>
          <Box sx={{ width: "100%", maxWidth: 34, height, borderRadius: "4px 4px 0 0",
            backgroundColor: theme => alpha(theme.palette.primary.main, 0.78),
            transition: "height .2s ease",
            "&:hover": { backgroundColor: "primary.main" } }} />
          <Typography sx={{ fontSize: 10.5, color: "text.secondary", textTransform: "capitalize",
            lineHeight: 1.2 }} noWrap>{weekDay.format(date).replace(".", "")}</Typography>
        </Stack>
      </Tooltip>;
    })}
  </Box>;
}

function MiniRow({ title, detail, right }: {
  title: string; detail: string; right?: React.ReactNode;
}) {
  return <Stack direction="row" justifyContent="space-between" alignItems="center" spacing={1.5}
    sx={{ px: 2.25, py: 1.15, minHeight: 48 }}>
    <Box sx={{ minWidth: 0 }}>
      <Typography sx={{ fontWeight: 600, fontSize: 13 }} noWrap>{title}</Typography>
      <Typography sx={{ fontSize: 11.5, color: "text.secondary" }} noWrap>{detail}</Typography>
    </Box>
    <Box sx={{ flex: "none", display: "flex", alignItems: "center", gap: 1 }}>{right}</Box>
  </Stack>;
}

export function DashboardPage() {
  const auth = useOperationsAuth();
  const token = auth.token;
  const companyId = auth.selected?.company.id ?? "";
  const establishmentId = auth.establishmentId;
  const permissions = auth.contexts?.permissions ?? [];
  const enabled = Boolean(token) && Boolean(companyId) && Boolean(establishmentId);
  const can = (permission: string) => permissions.includes(`${permission}.read`);

  const baseUrl = apiBaseUrl(import.meta.env.VITE_BASE_API_URL);
  const ordersApi = useMemo(() => createOrdersApi(window.fetch.bind(window),
    apiBaseUrl(import.meta.env.VITE_API_BASE_URL ?? baseUrl)), [baseUrl]);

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
  const board = useQuery({
    queryKey: ["admin-dash", "salon-board", establishmentId],
    queryFn: () => ordersApi.salonBoard(token!, establishmentId),
    enabled: enabled && can("floor"),
    refetchInterval: 60_000,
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

  const days = useMemo(() => {
    const base = new Date();
    return Array.from({ length: 7 }, (_, index) => shiftDays(base, index - 6));
  }, []);
  const dailyQueries = useQueries({
    queries: days.map(date => {
      const key = isoDate(date);
      return {
        queryKey: ["admin-dash", "sales-day", establishmentId, key],
        queryFn: () => adminApi.salesReport(token!, establishmentId, { from: key, to: key }),
        enabled: enabled && canOrders,
        staleTime: 120_000,
      };
    }),
  });
  const daily = days.map((date, index) => ({
    date: isoDate(date),
    cents: dailyQueries[index]?.data?.gross_cents ?? 0,
  }));

  const productTotal = products.data?.meta.total;
  const customerTotal = customers.data?.meta.total;
  const tableTotal = tables.data?.meta.total;
  const low = lowStock.data ?? [];

  const summary = board.data?.summary;
  const occupancyTotal = (summary?.free ?? 0) + (summary?.occupied ?? 0);
  const occupancyRate = occupancyTotal === 0 ? 0
    : Math.round(((summary?.occupied ?? 0) / occupancyTotal) * 100);
  const yesterdayCents = dailyQueries[5]?.data?.gross_cents ?? 0;
  const todayCents = salesToday.data?.gross_cents ?? 0;
  const growth = yesterdayCents > 0
    ? Math.round(((todayCents - yesterdayCents) / yesterdayCents) * 100) : null;

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0,
    gap: 1.75, overflowY: "auto" }}>
    <PageHeader title={`Olá, ${auth.contexts?.display_name ?? auth.contexts?.login}`}
      description={`Resumo operacional de ${auth.selected?.company.name} · ${auth.selected?.unit.name}.`}
      actions={<Button component={RouterLink} to="/admin/estoque/saldos" size="small"
        endIcon={<ArrowForwardRounded fontSize="small" />}>Ver saldos</Button>} />

    <Grid container spacing={1.5}>
      {canOrders && <>
        <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
          <DashboardCard label="Vendas hoje" icon={<TodayRounded />} tone="success"
            value={salesToday.data ? formatCents(todayCents) : "—"}
            hint={<>{salesToday.data?.orders_count ?? 0} pedidos hoje{growth !== null
              ? ` · ${growth >= 0 ? "+" : ""}${growth}% vs. ontem` : ""}</>} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
          <DashboardCard label="Vendas no mês" icon={<CalendarMonthRounded />} tone="success"
            value={salesMonth.data ? formatCents(salesMonth.data.gross_cents) : "—"}
            hint={`${salesMonth.data?.orders_count ?? 0} pedidos no mês.`} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
          <DashboardCard label="Ticket médio (mês)" icon={<ConfirmationNumberRounded />}
            tone="info"
            value={salesMonth.data ? formatCents(salesMonth.data.average_ticket_cents) : "—"}
            hint="Média por pedido no mês corrente." />
        </Grid>
        <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
          <DashboardCard label="Em aberto (mês)" icon={<HourglassBottomRounded />}
            tone={(salesMonth.data?.open_cents ?? 0) > 0 ? "warning" : "neutral"}
            value={salesMonth.data ? formatCents(salesMonth.data.open_cents) : "—"}
            hint="Saldo ainda não recebido no mês." />
        </Grid>
      </>}
      <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
        <DashboardCard label="Produtos ativos" icon={<RestaurantMenuRounded />} tone="info"
          value={productTotal ?? "—"} hint="Itens disponíveis no catálogo da empresa." />
      </Grid>
      <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
        <DashboardCard label="Clientes" icon={<HandshakeRounded />} tone="success"
          value={customerTotal ?? "—"} hint="Cadastros ativos usados no salão e na entrega." />
      </Grid>
      <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
        <DashboardCard label="Mesas ativas" icon={<TableRestaurantRounded />}
          value={tableTotal ?? "—"} hint="Mesas disponíveis nesta filial." />
      </Grid>
      <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
        <DashboardCard label="Abaixo do mínimo" icon={<WarningAmberRounded />}
          value={lowStock.isLoading ? "…" : low.length}
          tone={low.length > 0 ? "warning" : "success"}
          hint={low.length > 0 ? "Produtos que precisam de reposição."
            : "Nenhum produto abaixo do estoque mínimo."} />
      </Grid>
    </Grid>

    <Grid container spacing={1.5}>
      {canOrders && <Grid size={{ xs: 12, lg: 8 }}>
        <SectionCard title="Evolução de vendas" description="Receita bruta dos últimos 7 dias."
          actions={<Button component={RouterLink} to="/admin/gestao/vendas" size="small"
            endIcon={<ArrowForwardRounded fontSize="small" />}>Relatório</Button>}>
          {dailyQueries.some(query => query.isLoading) ? <LoadingState rows={3} />
            : dailyQueries.some(query => query.error) ? <ErrorState
              message="Não foi possível consultar a evolução de vendas."
              onRetry={() => dailyQueries.forEach(query => void query.refetch())} />
              : <DailyBars data={daily} />}
        </SectionCard>
      </Grid>}

      <Grid size={{ xs: 12, lg: canOrders ? 4 : 12 }}>
        <SectionCard title="Ocupação do salão"
          description="Situação atual das mesas desta filial."
          actions={<Button component={RouterLink} to="/admin/salao/mapa" size="small"
            endIcon={<ArrowForwardRounded fontSize="small" />}>Mapa</Button>}>
          {!can("floor") ? <EmptyState title="Salão indisponível"
            description="Seu perfil não tem acesso ao mapa de mesas." />
            : board.isLoading ? <LoadingState rows={2} />
              : board.error ? <ErrorState message="Não foi possível consultar o salão."
                onRetry={() => void board.refetch()} />
                : <Box sx={{ px: 2.25, py: 1.75 }}>
                  <Stack direction="row" alignItems="baseline" spacing={1}>
                    <Typography sx={{ fontSize: 26, fontWeight: 600, lineHeight: 1.1 }}>
                      {occupancyRate}%
                    </Typography>
                    <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>
                      {summary?.occupied ?? 0} de {occupancyTotal} mesas ocupadas
                    </Typography>
                  </Stack>
                  <Box sx={{ mt: 1, height: 8, borderRadius: 99, overflow: "hidden",
                    backgroundColor: "action.hover" }}>
                    <Box sx={{ width: `${occupancyRate}%`, height: "100%",
                      backgroundColor: "primary.main", transition: "width .3s ease" }} />
                  </Box>
                  <Stack direction="row" spacing={2} sx={{ mt: 1.5, flexWrap: "wrap", gap: 1 }}>
                    <StatusBadge tone="success" label={`${summary?.free ?? 0} livres`} />
                    <StatusBadge tone="info" label={`${summary?.ready ?? 0} prontos`} />
                    <StatusBadge tone={(summary?.calls ?? 0) > 0 ? "warning" : "neutral"}
                      label={`${summary?.calls ?? 0} chamadas`} />
                    <StatusBadge tone={(summary?.bill_requests ?? 0) > 0 ? "warning" : "neutral"}
                      label={`${summary?.bill_requests ?? 0} pedidos de conta`} />
                  </Stack>
                </Box>}
        </SectionCard>
      </Grid>
    </Grid>

    <Grid container spacing={1.5}>
      <Grid size={{ xs: 12, md: 6, xl: 4 }} sx={{ display: "flex" }}>
        <SectionCard title="Reposição recomendada"
          description="Saldos abaixo do mínimo definido na política do produto."
          actions={<Button component={RouterLink} to="/admin/estoque/saldos" size="small"
            endIcon={<ArrowForwardRounded fontSize="small" />}>Saldos</Button>}>
          {lowStock.isLoading ? <LoadingState rows={4} />
            : lowStock.error ? <ErrorState
              message={lowStock.error instanceof Error ? lowStock.error.message
                : "Falha ao consultar."}
              onRetry={() => void lowStock.refetch()} />
              : low.length === 0 ? <EmptyState title="Estoque em dia"
                description="Nenhum produto atingiu o mínimo configurado." />
                : <Box>
                  {low.slice(0, 6).map(item => <MiniRow
                    key={`${item.warehouse_id}:${item.product_id}`}
                    title={item.product_description}
                    detail={`${item.product_code} · ${item.warehouse_name}`}
                    right={<StatusBadge tone="warning"
                      label={`${formatMilli(item.available_milli)} / ${formatMilli(item.minimum_milli)}`} />} />)}
                </Box>}
        </SectionCard>
      </Grid>

      <Grid size={{ xs: 12, md: 6, xl: 4 }} sx={{ display: "flex" }}>
        <SectionCard title="Top produtos do mês"
          description="Produtos com maior receita no mês corrente."
          actions={<Button component={RouterLink} to="/admin/gestao/vendas" size="small"
            endIcon={<ArrowForwardRounded fontSize="small" />}>Vendas</Button>}>
          {!canOrders ? null
            : salesMonth.isLoading ? <LoadingState rows={4} />
              : salesMonth.error ? <ErrorState
                message={salesMonth.error instanceof Error ? salesMonth.error.message
                  : "Falha ao consultar."}
                onRetry={() => void salesMonth.refetch()} />
                : (salesMonth.data?.top_products ?? []).length === 0
                  ? <EmptyState title="Sem vendas no mês"
                    description="Os produtos mais vendidos aparecerão aqui." />
                  : <Box>
                    {(salesMonth.data?.top_products ?? []).slice(0, 6).map(item => <MiniRow
                      key={item.product_id} title={item.product_description}
                      detail={`${item.product_code} · ${formatMilli(item.quantity_milli)} un.`}
                      right={<Typography sx={{ fontSize: 13, fontWeight: 600 }}>
                        {formatCents(item.total_cents)}</Typography>} />)}
                  </Box>}
        </SectionCard>
      </Grid>

      <Grid size={{ xs: 12, xl: 4 }} sx={{ display: "flex" }}>
        <SectionCard title="Últimas movimentações"
          description="Entradas, saídas e transferências registradas na filial."
          actions={<Button component={RouterLink} to="/admin/estoque/movimentacoes" size="small"
            endIcon={<ArrowForwardRounded fontSize="small" />}>Histórico</Button>}>
          {!can("stock") ? null
            : movements.isLoading ? <LoadingState rows={4} />
              : movements.error ? <ErrorState
                message={movements.error instanceof Error ? movements.error.message
                  : "Falha ao consultar."}
                onRetry={() => void movements.refetch()} />
                : (movements.data ?? []).length === 0 ? <EmptyState title="Sem movimentações"
                  description="As entradas e saídas de estoque aparecerão aqui." />
                  : <Box>
                    {(movements.data ?? []).slice(0, 6).map(movement => <MiniRow
                      key={movement.id}
                      title={movement.product_description ?? movement.product_code
                        ?? movement.product_id}
                      detail={`${movement.warehouse_name ?? "Depósito"} · ${formatDateTime(movement.occurred_at)}`}
                      right={<>
                        <StatusBadge label={movementKindLabel(movement.kind)}
                          tone={movementTone(movement.kind)} />
                        <Typography sx={{ fontFamily: "monospace", fontSize: 12.5 }}>
                          {formatMilli(movement.quantity_milli)}
                        </Typography>
                      </>} />)}
                  </Box>}
        </SectionCard>
      </Grid>
    </Grid>
  </Box>;
}
