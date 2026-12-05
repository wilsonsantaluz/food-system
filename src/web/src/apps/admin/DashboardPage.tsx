// Painel administrativo: leitura analítica da operação. A primeira linha é financeira e segue o
// período escolhido; a faixa compacta mostra o cadastro; os gráficos usam apenas dados da API.
import { useMemo, useState } from "react";
import {
  Box, Button, IconButton, MenuItem, Select, Skeleton, Stack, TextField, Tooltip, Typography,
} from "@mui/material";
import Grid from "@mui/material/Grid";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { Link as RouterLink } from "react-router-dom";
import ArrowForwardRounded from "@mui/icons-material/ArrowForwardRounded";
import CategoryRounded from "@mui/icons-material/CategoryRounded";
import ConfirmationNumberRounded from "@mui/icons-material/ConfirmationNumberRounded";
import HandshakeRounded from "@mui/icons-material/HandshakeRounded";
import HourglassBottomRounded from "@mui/icons-material/HourglassBottomRounded";
import Inventory2Rounded from "@mui/icons-material/Inventory2Rounded";
import PaymentsRounded from "@mui/icons-material/PaymentsRounded";
import QueryStatsRounded from "@mui/icons-material/QueryStatsRounded";
import RefreshRounded from "@mui/icons-material/RefreshRounded";
import RestaurantMenuRounded from "@mui/icons-material/RestaurantMenuRounded";
import ShowChartRounded from "@mui/icons-material/ShowChartRounded";
import TableRestaurantRounded from "@mui/icons-material/TableRestaurantRounded";
import TodayRounded from "@mui/icons-material/TodayRounded";
import WarningAmberRounded from "@mui/icons-material/WarningAmberRounded";
import { apiBaseUrl, formatCents } from "../../shared/api/client";
import { createOrdersApi } from "../../features/orders/api";
import { adminApi } from "./adminApi";
import {
  EmptyState, ErrorState, PageHeader, SectionCard, StatusBadge,
} from "../../shared/components/admin/primitives";
import {
  CountUpCents, CountUpNumber, MetricCard, type MetricTrend,
} from "../../shared/components/admin/MetricCard";
import {
  formatDateTime, formatMilli, movementKindLabel, movementTone,
} from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";
import {
  CategoryDonut, EvolutionChart, OccupancyDonut, PaymentDonut, TopProductsChart,
} from "./dashboard/charts";
import {
  fillDaily, percentChange, periodOptions, previousRange, rangeLabel, resolvePeriod,
  shiftDays, isoDate, type DateRange, type PeriodKey,
} from "./dashboard/period";

const stamp = new Intl.DateTimeFormat("pt-BR", { hour: "2-digit", minute: "2-digit" });

function ChartSkeleton({ height = 224 }: { height?: number }) {
  return <Stack spacing={1} sx={{ p: 2.25 }} aria-busy="true" aria-label="Carregando gráfico">
    <Skeleton variant="rounded" height={height - 40} />
    <Stack direction="row" spacing={1}>
      {[0, 1, 2, 3].map(index => <Skeleton key={index} variant="text" sx={{ flex: 1 }} />)}
    </Stack>
  </Stack>;
}

/** Cartão de seção que ocupa a altura disponível na linha do grid. */
function ChartCard(props: Parameters<typeof SectionCard>[0]) {
  return <Box sx={{ width: "100%", height: "100%", "& > section": { height: "100%" } }}>
    <SectionCard {...props} />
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
  const canOrders = can("orders");
  const queryClient = useQueryClient();

  const [periodKey, setPeriodKey] = useState<PeriodKey>("7");
  const today = isoDate(new Date());
  const [custom, setCustom] = useState<DateRange>({ from: isoDate(shiftDays(new Date(), -6)),
    to: today });

  const range = useMemo(() => resolvePeriod(periodKey, new Date(), custom), [periodKey, custom]);
  const previous = useMemo(() => previousRange(range), [range]);
  const rangeKey = `${range.from}:${range.to}`;
  const yesterday = isoDate(shiftDays(new Date(), -1));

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
  const stock = useQuery({
    queryKey: ["admin-dash", "stock-indicators", establishmentId],
    queryFn: () => adminApi.indicators(token!, establishmentId),
    enabled: enabled && can("stock"),
    staleTime: 60_000,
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

  const sales = useQuery({
    queryKey: ["admin-dash", "sales", establishmentId, rangeKey],
    queryFn: () => adminApi.salesReport(token!, establishmentId, range),
    enabled: enabled && canOrders,
    refetchInterval: 120_000,
  });
  const salesPrevious = useQuery({
    queryKey: ["admin-dash", "sales-previous", establishmentId, previous.from, previous.to],
    queryFn: () => adminApi.salesReport(token!, establishmentId, previous),
    enabled: enabled && canOrders,
    staleTime: 300_000,
  });
  const salesToday = useQuery({
    queryKey: ["admin-dash", "sales-today", establishmentId, today],
    queryFn: () => adminApi.salesReport(token!, establishmentId, { from: today, to: today }),
    enabled: enabled && canOrders,
    refetchInterval: 120_000,
  });
  const salesYesterday = useQuery({
    queryKey: ["admin-dash", "sales-yesterday", establishmentId, yesterday],
    queryFn: () => adminApi.salesReport(token!, establishmentId, { from: yesterday, to: yesterday }),
    enabled: enabled && canOrders,
    staleTime: 300_000,
  });

  const daily = useMemo(
    () => fillDaily(sales.data?.daily ?? [], range), [sales.data, range]);
  const dailyCents = useMemo(() => daily.map(point => point.cents), [daily]);

  const productTotal = products.data?.meta.total;
  const customerTotal = customers.data?.meta.total;
  const tableTotal = tables.data?.meta.total;
  const indicators = stock.data;
  const low = lowStock.data ?? [];
  const tracked = indicators?.products_tracked;
  const belowMinimum = indicators?.below_minimum ?? low.length;

  const summary = board.data?.summary;
  const occupancyTotal = (summary?.free ?? 0) + (summary?.occupied ?? 0);
  const occupancyRate = occupancyTotal === 0 ? 0
    : Math.round(((summary?.occupied ?? 0) / occupancyTotal) * 100);

  const report = sales.data;
  const previousReport = salesPrevious.data;
  const gross = report?.gross_cents ?? null;
  const open = report?.open_cents ?? null;
  const ticket = report?.average_ticket_cents ?? null;

  const todayCents = salesToday.data?.gross_cents ?? null;
  const yesterdayCents = salesYesterday.data?.gross_cents ?? null;
  const todayTrend: MetricTrend = {
    percent: percentChange(todayCents, yesterdayCents),
    label: `Comparado a ontem (${formatCents(yesterdayCents ?? 0)}).`,
  };
  const periodTrend: MetricTrend = {
    percent: percentChange(gross, previousReport?.gross_cents ?? null),
    label: `Comparado ao período anterior (${rangeLabel(previous)}).`,
  };
  const ticketTrend: MetricTrend = {
    percent: percentChange(ticket, previousReport?.average_ticket_cents ?? null),
    label: "Ticket médio do período anterior como base.",
  };
  const openTrend: MetricTrend = {
    percent: percentChange(open, previousReport?.open_cents ?? null),
    label: "Valores em aberto do período anterior como base.",
    invert: true,
  };

  const refresh = () => {
    void queryClient.invalidateQueries({ queryKey: ["admin-dash"] });
  };
  const fetching = sales.isFetching || board.isFetching || stock.isFetching;
  const updatedAt = sales.dataUpdatedAt ? stamp.format(new Date(sales.dataUpdatedAt)) : null;

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0,
    gap: 1.5, overflowY: "auto", pb: 1,
    "@keyframes dash-enter": {
      from: { opacity: 0, transform: "translateY(12px)" },
      to: { opacity: 1, transform: "translateY(0)" },
    },
    "& > *": { animation: "dash-enter 480ms cubic-bezier(.22,.61,.36,1) both" },
    "& > *:nth-of-type(2)": { animationDelay: "70ms" },
    "& > *:nth-of-type(3)": { animationDelay: "140ms" },
    "& > *:nth-of-type(4)": { animationDelay: "210ms" },
    "& > *:nth-of-type(5)": { animationDelay: "280ms" },
    "& > *:nth-of-type(n+6)": { animationDelay: "320ms" },
    "@media (prefers-reduced-motion: reduce)": { "& > *": { animation: "none" } } }}>

    <PageHeader title={`Olá, ${auth.contexts?.display_name ?? auth.contexts?.login}`}
      description={`${auth.selected?.company.name} · ${auth.selected?.unit.name}. Indicadores de tempo real estão identificados nos cartões.`}
      actions={<Stack direction="row" alignItems="center" spacing={1} sx={{ flexWrap: "wrap",
        rowGap: 1, justifyContent: "flex-end" }}>
        <Select size="small" value={periodKey} aria-label="Período do painel"
          onChange={event => setPeriodKey(event.target.value as PeriodKey)}
          sx={{ height: 34, minWidth: 176, fontSize: 13 }}>
          {periodOptions.map(option => <MenuItem key={option.key} value={option.key}
            sx={{ fontSize: 13 }}>{option.label}</MenuItem>)}
        </Select>
        {periodKey === "custom" && <>
          <TextField size="small" type="date" label="De" value={custom.from}
            onChange={event => setCustom(current => ({ ...current, from: event.target.value }))}
            sx={{ width: 148, "& input": { fontSize: 13, py: 0.7 } }} />
          <TextField size="small" type="date" label="Até" value={custom.to}
            onChange={event => setCustom(current => ({ ...current, to: event.target.value }))}
            sx={{ width: 148, "& input": { fontSize: 13, py: 0.7 } }} />
        </>}
        <Tooltip title={updatedAt ? `Atualizado às ${updatedAt}` : "Atualizar indicadores"}>
          <span><IconButton size="small" onClick={refresh} disabled={fetching}
            aria-label="Atualizar painel"
            sx={{ width: 34, height: 34, border: 1, borderColor: "divider",
              animation: fetching ? "none" : undefined }}>
            <RefreshRounded fontSize="small" sx={{ transition: "transform .25s ease",
              transform: fetching ? "rotate(180deg)" : "none" }} />
          </IconButton></span>
        </Tooltip>
      </Stack>} />

    {/* Linha 1 — indicadores financeiros do período. */}
    {canOrders && <Grid container spacing={1.5}>
      <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
        <MetricCard title="Vendas hoje" tone="finance" icon={<TodayRounded />}
          loading={salesToday.isLoading}
          value={<CountUpCents cents={todayCents} />}
          trend={salesToday.isLoading ? undefined : todayTrend}
          description={`${salesToday.data?.orders_count ?? 0} pedidos hoje.`}
          tooltip="Receita bruta dos pedidos não cancelados com data comercial de hoje."
          to="/admin/gestao/vendas" />
      </Grid>
      <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
        <MetricCard title="Vendas no período" tone="sales" icon={<ShowChartRounded />}
          loading={sales.isLoading}
          value={<CountUpCents cents={gross} />}
          trend={sales.isLoading ? undefined : periodTrend}
          sparkline={dailyCents}
          description={`${report?.orders_count ?? 0} pedidos · ${rangeLabel(range)}.`}
          tooltip="Receita bruta (total dos pedidos) do período selecionado."
          to="/admin/gestao/vendas" />
      </Grid>
      <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
        <MetricCard title="Ticket médio" tone="customers" icon={<ConfirmationNumberRounded />}
          loading={sales.isLoading}
          value={<CountUpCents cents={ticket} />}
          trend={sales.isLoading ? undefined : ticketTrend}
          description={`Recebido por pedido · ${rangeLabel(range)}.`}
          tooltip="Valor efetivamente recebido dividido pelo número de pedidos do período." />
      </Grid>
      <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
        <MetricCard title="Valores em aberto" tone="pending" icon={<HourglassBottomRounded />}
          loading={sales.isLoading}
          value={<CountUpCents cents={open} />}
          trend={sales.isLoading ? undefined : openTrend}
          description={`Saldo ainda não recebido · ${rangeLabel(range)}.`}
          tooltip="Total dos pedidos menos o valor efetivamente recebido (já descontado o troco)." />
      </Grid>
    </Grid>}

    {/* Faixa compacta — situação do cadastro e da posição atual. */}
    <Grid container spacing={1.5}>
      <Grid size={{ xs: 6, md: 3 }}>
        <MetricCard compact title="Produtos ativos" tone="stock" icon={<RestaurantMenuRounded />}
          loading={products.isLoading} value={<CountUpNumber value={productTotal ?? null} />}
          description="Disponíveis no catálogo" />
      </Grid>
      <Grid size={{ xs: 6, md: 3 }}>
        <MetricCard compact title="Clientes" tone="customers" icon={<HandshakeRounded />}
          loading={customers.isLoading} value={<CountUpNumber value={customerTotal ?? null} />}
          description="Cadastros ativos" />
      </Grid>
      <Grid size={{ xs: 6, md: 3 }}>
        <MetricCard compact title="Mesas ativas" tone="sales" icon={<TableRestaurantRounded />}
          loading={tables.isLoading} value={<CountUpNumber value={tableTotal ?? null} />}
          description="Nesta filial" badge="Cadastro" />
      </Grid>
      <Grid size={{ xs: 6, md: 3 }}>
        <MetricCard compact title="Abaixo do mínimo" tone={belowMinimum > 0 ? "alert" : "stock"}
          icon={<WarningAmberRounded />} loading={stock.isLoading}
          value={<CountUpNumber value={stock.isLoading ? null : belowMinimum} />}
          description={tracked === 0 ? "Nenhum produto controlado"
            : belowMinimum > 0 ? "Precisam de reposição" : "Nenhum alerta"}
          tooltip={tracked === null ? "Consultando a posição atual dos saldos."
            : tracked === 0 ? "Nenhum produto desta filial usa controle de estoque."
              : `${belowMinimum} de ${tracked} produtos controlados abaixo do mínimo.`}
          badge="Tempo real" to="/admin/estoque/saldos" />
      </Grid>
    </Grid>

    {/* Linha 2 — evolução do período e ocupação do salão em tempo real. */}
    <Grid container spacing={1.5}>
      {canOrders && <Grid size={{ xs: 12, lg: 8 }} sx={{ display: "flex" }}>
        <ChartCard title="Evolução de vendas"
          description={`Receita bruta por dia comercial · ${rangeLabel(range)}.`}
          actions={<Button component={RouterLink} to="/admin/gestao/vendas" size="small"
            endIcon={<ArrowForwardRounded fontSize="small" />}>Relatório</Button>}>
          {sales.isLoading ? <ChartSkeleton />
            : sales.error ? <ErrorState message="Não foi possível consultar a evolução de vendas."
              onRetry={() => void sales.refetch()} />
              : (report?.gross_cents ?? 0) === 0 ? <EmptyState icon={<ShowChartRounded />}
                title="Sem vendas no período"
                description={`Nenhum pedido não cancelado em ${rangeLabel(range)}. Dias sem venda aparecem como zero.`} />
                : <Box sx={{ px: 2, pt: 1.5, pb: 1 }}>
                  <EvolutionChart points={daily} entranceKey={rangeKey} />
                </Box>}
        </ChartCard>
      </Grid>}

      <Grid size={{ xs: 12, lg: canOrders ? 4 : 12 }} sx={{ display: "flex" }}>
        <ChartCard title="Ocupação do salão"
          description="Tempo real · atualiza a cada 60 s."
          actions={<Button component={RouterLink} to="/admin/salao/mapa" size="small"
            endIcon={<ArrowForwardRounded fontSize="small" />}>Mapa</Button>}>
          {!can("floor") ? <EmptyState icon={<TableRestaurantRounded />}
            title="Salão indisponível"
            description="Seu perfil não tem acesso ao mapa de mesas." />
            : board.isLoading ? <ChartSkeleton height={200} />
              : board.error ? <ErrorState message="Não foi possível consultar o salão."
                onRetry={() => void board.refetch()} />
                : occupancyTotal === 0 ? <EmptyState icon={<TableRestaurantRounded />}
                  title="Nenhuma mesa ativa" description="Cadastre mesas para acompanhar a ocupação." />
                  : <Box sx={{ px: 2, pt: 1, pb: 1.5 }}>
                    <OccupancyDonut occupied={summary?.occupied ?? 0} free={summary?.free ?? 0}
                      rate={occupancyRate} />
                    <Typography sx={{ textAlign: "center", fontSize: 12, color: "text.secondary",
                      mt: -0.5 }}>
                      {(summary?.occupied ?? 0)} de {occupancyTotal} mesas ocupadas
                    </Typography>
                    <Stack direction="row" spacing={1} justifyContent="center" sx={{ mt: 1.25,
                      flexWrap: "wrap", rowGap: 1 }}>
                      <StatusBadge tone="success" label={`${summary?.free ?? 0} livres`} />
                      <StatusBadge tone="info" label={`${summary?.ready ?? 0} prontos`} />
                      <StatusBadge tone={(summary?.calls ?? 0) > 0 ? "warning" : "neutral"}
                        label={`${summary?.calls ?? 0} chamadas`} />
                      <StatusBadge tone={(summary?.bill_requests ?? 0) > 0 ? "warning" : "neutral"}
                        label={`${summary?.bill_requests ?? 0} contas`} />
                    </Stack>
                  </Box>}
        </ChartCard>
      </Grid>
    </Grid>

    {/* Linha 3 — composição do faturamento. */}
    {canOrders && <Grid container spacing={1.5}>
      <Grid size={{ xs: 12, md: 6, xl: 4 }} sx={{ display: "flex" }}>
        <ChartCard title="Vendas por categoria"
          description={`Faturamento dos itens · ${rangeLabel(range)}.`}
          actions={<Tooltip title="Categoria atual do produto no catálogo; linhas canceladas ficam fora.">
            <Box component="span"><CategoryRounded fontSize="small"
              sx={{ color: "text.secondary" }} /></Box></Tooltip>}>
          {sales.isLoading ? <ChartSkeleton height={220} />
            : sales.error ? <ErrorState message="Falha ao consultar categorias."
              onRetry={() => void sales.refetch()} />
              : (report?.by_category ?? []).length === 0 ? <EmptyState icon={<CategoryRounded />}
                title="Sem categorias no período"
                description="Os produtos vendidos ainda não têm categoria ou não houve venda." />
                : <Box sx={{ px: 2.25, py: 2 }}>
                  <CategoryDonut categories={report?.by_category ?? []} />
                </Box>}
        </ChartCard>
      </Grid>

      <Grid size={{ xs: 12, md: 6, xl: 4 }} sx={{ display: "flex" }}>
        <ChartCard title="Produtos com maior participação"
          description={`Top 6 do período · ${rangeLabel(range)}.`}
          actions={<Button component={RouterLink} to="/admin/gestao/vendas" size="small"
            endIcon={<ArrowForwardRounded fontSize="small" />}>Vendas</Button>}>
          {sales.isLoading ? <ChartSkeleton height={220} />
            : sales.error ? <ErrorState message="Falha ao consultar produtos."
              onRetry={() => void sales.refetch()} />
              : (report?.top_products ?? []).length === 0 ? <EmptyState
                icon={<RestaurantMenuRounded />} title="Sem produtos vendidos no período"
                description="Os produtos mais vendidos aparecerão aqui." />
                : <Box sx={{ px: 2, py: 1.5, flex: 1 }}>
                  <TopProductsChart products={report?.top_products ?? []} />
                </Box>}
        </ChartCard>
      </Grid>

      {(!sales.isLoading && (report?.by_payment ?? []).length === 0) ? null
        : <Grid size={{ xs: 12, xl: 4 }} sx={{ display: "flex" }}>
          <ChartCard title="Formas de pagamento"
            description={`Recebimentos confirmados · ${rangeLabel(range)}.`}
            actions={<PaymentsRounded fontSize="small" sx={{ color: "text.secondary" }} />}>
            {sales.isLoading ? <ChartSkeleton height={220} />
              : sales.error ? <ErrorState message="Falha ao consultar pagamentos."
                onRetry={() => void sales.refetch()} />
                : (report?.by_payment ?? []).length === 0 ? <EmptyState icon={<PaymentsRounded />}
                  title="Sem recebimentos no período"
                  description="Nenhum pagamento confirmado para os pedidos do período." />
                  : <Box sx={{ px: 2.25, py: 2 }}>
                    <PaymentDonut payments={report?.by_payment ?? []} />
                  </Box>}
          </ChartCard>
        </Grid>}
    </Grid>}

    {/* Linha 4 — posição de estoque e movimentações recentes. */}
    <Grid container spacing={1.5}>
      <Grid size={{ xs: 12, lg: 7 }} sx={{ display: "flex" }}>
        <ChartCard title="Alertas de estoque"
          description="Posição atual dos saldos abaixo do mínimo definido no produto."
          actions={<Button component={RouterLink} to="/admin/estoque/saldos" size="small"
            endIcon={<ArrowForwardRounded fontSize="small" />}>Saldos</Button>}>
          {!can("stock") ? <EmptyState icon={<Inventory2Rounded />} title="Estoque indisponível"
            description="Seu perfil não tem acesso ao estoque." />
            : stock.isLoading || lowStock.isLoading ? <ChartSkeleton height={170} />
              : stock.error || lowStock.error ? <ErrorState
                message="Não foi possível consultar os alertas de estoque."
                onRetry={() => { void stock.refetch(); void lowStock.refetch(); }} />
                : tracked === 0 ? <EmptyState icon={<Inventory2Rounded />}
                  title="Nenhum produto controlado"
                  description="Nenhum produto desta filial usa controle de estoque, então não há posição de saldo a avaliar." />
                  : low.length === 0 ? <EmptyState icon={<Inventory2Rounded />}
                    title="Estoque em dia"
                    description={`Os ${tracked} produtos controlados estão no mínimo configurado ou acima dele.`} />
                    : <Box sx={{ py: 0.75 }}>
                      {low.slice(0, 6).map(item => <MiniRow
                        key={`${item.warehouse_id}:${item.product_id}`}
                        title={item.product_description}
                        detail={`${item.product_code} · ${item.warehouse_name}`}
                        right={<StatusBadge tone="warning"
                          label={`${formatMilli(item.available_milli)} / ${formatMilli(item.minimum_milli)}`} />} />)}
                      {belowMinimum > low.length && <Typography sx={{ px: 2.25, pt: 0.75,
                        fontSize: 11.5, color: "text.secondary" }}>
                        + {belowMinimum - low.length} outros produtos abaixo do mínimo.
                      </Typography>}
                    </Box>}
        </ChartCard>
      </Grid>

      <Grid size={{ xs: 12, lg: 5 }} sx={{ display: "flex" }}>
        <ChartCard title="Últimas movimentações"
          description="Entradas, saídas e transferências registradas na filial."
          actions={<Button component={RouterLink} to="/admin/estoque/movimentacoes" size="small"
            endIcon={<ArrowForwardRounded fontSize="small" />}>Histórico</Button>}>
          {!can("stock") ? <EmptyState icon={<Inventory2Rounded />} title="Estoque indisponível"
            description="Seu perfil não tem acesso ao estoque." />
            : movements.isLoading ? <ChartSkeleton height={170} />
              : movements.error ? <ErrorState
                message={movements.error instanceof Error ? movements.error.message
                  : "Falha ao consultar."}
                onRetry={() => void movements.refetch()} />
                : (movements.data ?? []).length === 0 ? <EmptyState icon={<QueryStatsRounded />}
                  title="Sem movimentações"
                  description="As entradas e saídas de estoque aparecerão aqui." />
                  : <Box sx={{ py: 0.75 }}>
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
        </ChartCard>
      </Grid>
    </Grid>
  </Box>;
}
