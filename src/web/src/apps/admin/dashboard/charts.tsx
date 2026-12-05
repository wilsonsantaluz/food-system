// Gráficos do painel administrativo (Recharts). Cores, tooltips, eixos e animações ficam num
// único módulo para que todos os gráficos leiam como um sistema. Nenhum dado fictício: o que não
// veio da API aparece como zero, como lacuna declarada ou como estado vazio.
import { useEffect, useMemo, useState } from "react";
import { Box, Stack, ToggleButton, ToggleButtonGroup, Typography } from "@mui/material";
import { alpha, useTheme } from "@mui/material/styles";
import {
  Bar, BarChart, CartesianGrid, Cell, LabelList, Pie, PieChart,
  ResponsiveContainer, Tooltip, XAxis, YAxis,
} from "recharts";
import type { SalesCategoryTotal, SalesPaymentTotal, SalesProductTotal } from
  "../../../shared/api/admin";
import { formatCents } from "../../../shared/api/client";
import { chartPalettes } from "../../../shared/theme/tokens";
import { useReducedMotion } from "../../../shared/components/admin/MetricCard";
import { formatMilli } from "../../../shared/components/admin/format";
import { axisDate, shortDate, type DailyPoint } from "./period";

const currencyCompact = new Intl.NumberFormat("pt-BR", {
  style: "currency", currency: "BRL", notation: "compact", maximumFractionDigits: 1,
});
const number = new Intl.NumberFormat("pt-BR");

/** Cor categórica na ordem fixa da paleta; o 7º item em diante deve ser dobrado em "Outras". */
export function seriesColor(theme: { palette: { mode: "light" | "dark" } }, index: number): string {
  const palette = chartPalettes[theme.palette.mode];
  return palette[Math.min(index, palette.length - 1)];
}

/**
 * Anima somente a entrada do período atual. Atualizações periódicas dos mesmos dados não
 * reiniciam o movimento; trocar o período é uma nova leitura e anima de novo.
 */
export function useChartEntrance(key: string): boolean {
  const reduced = useReducedMotion();
  const [active, setActive] = useState(true);
  useEffect(() => {
    setActive(true);
    const timer = window.setTimeout(() => setActive(false), 1400);
    return () => window.clearTimeout(timer);
  }, [key]);
  return active && !reduced;
}

type TooltipRow = { label: string; value: string; color?: string };

export function ChartTooltipCard({ title, rows }: { title: string; rows: TooltipRow[] }) {
  return <Box sx={{ px: 1.25, py: 1, borderRadius: 1.25, minWidth: 148,
    backgroundColor: "background.paper", border: 1, borderColor: "divider",
    boxShadow: "0 8px 22px -12px rgba(0, 0, 0, .45)" }}>
    <Typography sx={{ fontSize: 11, fontWeight: 600, color: "text.secondary", mb: 0.5 }}>
      {title}
    </Typography>
    {rows.map(row => <Stack key={row.label} direction="row" alignItems="center" spacing={0.75}
      sx={{ py: 0.15 }}>
      {row.color && <Box sx={{ width: 8, height: 8, borderRadius: "50%", flex: "none",
        backgroundColor: row.color }} />}
      <Typography sx={{ fontSize: 12, color: "text.secondary", flex: 1, whiteSpace: "nowrap" }}>
        {row.label}
      </Typography>
      <Typography sx={{ fontSize: 12, fontWeight: 600, whiteSpace: "nowrap",
        fontVariantNumeric: "tabular-nums" }}>{row.value}</Typography>
    </Stack>)}
  </Box>;
}

// ---------------------------------------------------------------------------
// Evolução de vendas
// ---------------------------------------------------------------------------

type EvolutionPayload = { date?: string; cents?: number; orders?: number };

function EvolutionTooltip({ active, payload }: {
  active?: boolean; payload?: Array<{ payload?: EvolutionPayload }>;
}) {
  const point = payload?.[0]?.payload;
  if (!active || !point?.date) return null;
  return <ChartTooltipCard title={shortDate(point.date)} rows={[
    { label: "Receita", value: formatCents(point.cents ?? 0) },
    { label: "Pedidos", value: number.format(point.orders ?? 0) },
  ]} />;
}

export function EvolutionChart({ points, entranceKey }: {
  points: DailyPoint[]; entranceKey: string;
}) {
  const theme = useTheme();
  const animate = useChartEntrance(entranceKey);
  const color = seriesColor(theme, 0);
  const single = points.length === 1;
  const grid = theme.palette.divider;
  const axis = theme.palette.text.secondary;

  // O Recharts lê os filhos diretos do gráfico e ignora fragmentos: eixos e grid precisam vir
  // como elementos (ou lista de elementos) no primeiro nível, senão simplesmente não renderizam.
  const common = [
    <CartesianGrid key="grid" vertical={false} stroke={grid} strokeDasharray="3 3" />,
    <XAxis key="x" dataKey="date" tickFormatter={axisDate} minTickGap={18}
      interval="preserveStartEnd" tick={{ fontSize: 11, fill: axis }} tickLine={false}
      axisLine={false} stroke={axis} />,
    <YAxis key="y" tickFormatter={value => currencyCompact.format(value / 100)} width={62}
      tick={{ fontSize: 11, fill: axis }} tickLine={false} axisLine={false} stroke={axis} />,
    <Tooltip key="tooltip" content={<EvolutionTooltip />}
      cursor={{ stroke: alpha(color, 0.35) }} />,
  ];

  return <Box sx={{ width: "100%", height: 224 }} role="img"
    aria-label={single ? "Receita do dia" : "Receita diária do período"}>
    <ResponsiveContainer width="100%" height="100%">
      <BarChart data={points} margin={{ top: 12, right: 12, bottom: 4, left: 0 }}>
        {common}
        <Bar dataKey="cents" fill={color} radius={[4, 4, 0, 0]} maxBarSize={56}
          isAnimationActive={animate} animationDuration={800}>
          {/* O valor sobre cada barra só cabe quando há um único dia; no período o tooltip informa. */}
          {single && <LabelList dataKey="cents" position="top"
            formatter={(value: number) => formatCents(value)}
            style={{ fontSize: 11.5, fontWeight: 600, fill: theme.palette.text.secondary }} />}
        </Bar>
      </BarChart>
    </ResponsiveContainer>
  </Box>;
}

// ---------------------------------------------------------------------------
// Ocupação do salão (tempo real)
// ---------------------------------------------------------------------------

export function OccupancyDonut({ occupied, free, rate }: {
  occupied: number; free: number; rate: number;
}) {
  const theme = useTheme();
  const animate = useChartEntrance("occupancy");
  const data = useMemo(() => [
    { name: "Ocupadas", value: occupied, color: seriesColor(theme, 0) },
    { name: "Livres", value: free, color: seriesColor(theme, 2) },
  ], [occupied, free, theme]);
  const total = occupied + free;

  return <Box sx={{ position: "relative", width: "100%", height: 178 }} role="img"
    aria-label={`${rate}% das mesas ocupadas; ${occupied} ocupadas e ${free} livres`}>
    <ResponsiveContainer width="100%" height="100%">
      <PieChart>
        <Pie data={data} dataKey="value" nameKey="name" innerRadius={58} outerRadius={78}
          startAngle={90} endAngle={-270} stroke={theme.palette.background.paper} strokeWidth={3}
          cornerRadius={4} isAnimationActive={animate} animationDuration={850}>
          {data.map(item => <Cell key={item.name} fill={item.color} />)}
        </Pie>
        <Tooltip content={({ active, payload }) => {
          const item = payload?.[0]?.payload as { name?: string; value?: number } | undefined;
          if (!active || !item) return null;
          return <ChartTooltipCard title={item.name ?? ""} rows={[
            { label: "Mesas", value: number.format(item.value ?? 0) },
            { label: "Participação", value: total === 0 ? "—"
              : `${Math.round(((item.value ?? 0) / total) * 100)}%` },
          ]} />;
        }} />
      </PieChart>
    </ResponsiveContainer>
    <Stack sx={{ position: "absolute", inset: 0, alignItems: "center", justifyContent: "center",
      pointerEvents: "none" }} spacing={0}>
      <Typography sx={{ fontSize: 27, fontWeight: 650, lineHeight: 1.1,
        letterSpacing: "-0.02em" }}>{rate}%</Typography>
      <Typography sx={{ fontSize: 11, color: "text.secondary" }}>ocupação</Typography>
    </Stack>
  </Box>;
}

// ---------------------------------------------------------------------------
// Faturamento por categoria
// ---------------------------------------------------------------------------

export type CategorySlice = { name: string; cents: number };

/** Top 5 categorias + "Outras"; nunca gera cor para a 7ª categoria. */
export function foldCategories(categories: SalesCategoryTotal[], limit = 5): CategorySlice[] {
  const ordered = [...categories].sort((a, b) => b.total_cents - a.total_cents);
  const head = ordered.slice(0, limit).map(item => ({
    name: item.category_name, cents: item.total_cents,
  }));
  const tail = ordered.slice(limit).reduce((sum, item) => sum + item.total_cents, 0);
  return tail > 0 ? [...head, { name: "Outras", cents: tail }] : head;
}

function SliceLegend({ items, total }: { items: Array<{ name: string; cents: number; color: string }>;
  total: number }) {
  return <Stack spacing={0.75} sx={{ minWidth: 0, flex: 1, alignSelf: "center" }}>
    {items.map(item => <Stack key={item.name} direction="row" alignItems="center" spacing={0.9}
      sx={{ minWidth: 0 }}>
      <Box sx={{ width: 9, height: 9, borderRadius: 0.5, flex: "none",
        backgroundColor: item.color }} />
      <Typography sx={{ fontSize: 12, flex: 1, minWidth: 0 }} noWrap>{item.name}</Typography>
      <Typography sx={{ fontSize: 11.5, color: "text.secondary", fontVariantNumeric:
        "tabular-nums", flex: "none" }}>
        {total > 0 ? `${Math.round((item.cents / total) * 100)}%` : "0%"}
      </Typography>
      <Typography sx={{ fontSize: 11.5, fontWeight: 600, fontVariantNumeric: "tabular-nums",
        flex: "none", minWidth: 70, textAlign: "right" }}>{formatCents(item.cents)}</Typography>
    </Stack>)}
  </Stack>;
}

export function CategoryDonut({ categories }: { categories: SalesCategoryTotal[] }) {
  const theme = useTheme();
  const animate = useChartEntrance("categories");
  const slices = useMemo(() => foldCategories(categories), [categories]);
  const total = slices.reduce((sum, item) => sum + item.cents, 0);
  const data = slices.map((item, index) => ({ ...item, color: seriesColor(theme, index) }));

  return <Stack direction={{ xs: "column", sm: "row" }} spacing={2} sx={{ alignItems: "center",
    px: 0.5, py: 0.5 }}>
    <Box sx={{ position: "relative", width: 168, height: 168, flex: "none" }} role="img"
      aria-label={`Faturamento por categoria, total ${formatCents(total)}`}>
      <ResponsiveContainer width="100%" height="100%">
        <PieChart>
          <Pie data={data} dataKey="cents" nameKey="name" innerRadius={52} outerRadius={74}
            startAngle={90} endAngle={-270} stroke={theme.palette.background.paper}
            strokeWidth={3} cornerRadius={3} isAnimationActive={animate}
            animationDuration={850}>
            {data.map(item => <Cell key={item.name} fill={item.color} />)}
          </Pie>
          <Tooltip content={({ active, payload }) => {
            const item = payload?.[0]?.payload as { name?: string; cents?: number } | undefined;
            if (!active || !item) return null;
            return <ChartTooltipCard title={item.name ?? ""} rows={[
              { label: "Faturamento", value: formatCents(item.cents ?? 0) },
              { label: "Participação", value: total > 0
                ? `${Math.round(((item.cents ?? 0) / total) * 100)}%` : "—" },
            ]} />;
          }} />
        </PieChart>
      </ResponsiveContainer>
      <Stack sx={{ position: "absolute", inset: 0, alignItems: "center", justifyContent: "center",
        pointerEvents: "none" }} spacing={0}>
        <Typography sx={{ fontSize: 10.5, color: "text.secondary" }}>Total</Typography>
        <Typography sx={{ fontSize: 15, fontWeight: 650, letterSpacing: "-0.01em" }}>
          {formatCents(total)}
        </Typography>
      </Stack>
    </Box>
    <SliceLegend items={data} total={total} />
  </Stack>;
}

// ---------------------------------------------------------------------------
// Top produtos

export type ProductMetric = "cents" | "quantity";

export function TopProductsChart({ products }: { products: SalesProductTotal[] }) {
  const theme = useTheme();
  const [metric, setMetric] = useState<ProductMetric>("cents");
  const animate = useChartEntrance(`top-products-${metric}`);
  const data = useMemo(() => {
    const rows = products.slice(0, 6).map(item => ({
      name: item.product_description, code: item.product_code,
      cents: item.total_cents, quantity: Math.round(item.quantity_milli / 1000),
      quantity_milli: item.quantity_milli,
    }));
    const max = Math.max(1, ...rows.map(row => metric === "cents" ? row.cents : row.quantity));
    return rows.map(row => ({ ...row,
      share: Math.round(((metric === "cents" ? row.cents : row.quantity) / max) * 100) }));
  }, [products, metric]);
  const color = seriesColor(theme, 1);

  return <Stack spacing={1.25} sx={{ flex: 1, minWidth: 0 }}>
    <ToggleButtonGroup size="small" exclusive value={metric}
      onChange={(_, value: ProductMetric | null) => { if (value) setMetric(value); }}
      aria-label="Métrica dos produtos" sx={{ alignSelf: "flex-end", height: 28,
        "& .MuiToggleButton-root": { px: 1.25, py: 0.25, fontSize: 11.5, textTransform: "none" } }}>
      <ToggleButton value="cents">Receita</ToggleButton>
      <ToggleButton value="quantity">Quantidade</ToggleButton>
    </ToggleButtonGroup>
    <Box sx={{ width: "100%", height: Math.max(196, data.length * 38) }} role="img"
      aria-label="Produtos com maior participação no período">
      <ResponsiveContainer width="100%" height="100%">
        <BarChart data={data} layout="vertical" margin={{ top: 0, right: 84, bottom: 0, left: 4 }}>
          <CartesianGrid horizontal={false} stroke={theme.palette.divider} strokeDasharray="3 3" />
          <XAxis type="number" hide />
          <YAxis type="category" dataKey="name" width={132}
            tick={{ fontSize: 11.5, fill: theme.palette.text.secondary }}
            tickLine={false} axisLine={false}
            tickFormatter={(value: string) => value.length > 20 ? `${value.slice(0, 19)}…` : value} />
          <Tooltip cursor={{ fill: alpha(theme.palette.primary.main, 0.06) }}
            content={({ active, payload }) => {
              const row = payload?.[0]?.payload as typeof data[number] | undefined;
              if (!active || !row) return null;
              return <ChartTooltipCard title={row.name} rows={[
                { label: "Receita", value: formatCents(row.cents) },
                { label: "Quantidade", value: formatMilli(row.quantity_milli) },
                { label: "Participação", value: `${row.share}%` },
              ]} />;
            }} />
          <Bar dataKey={metric} fill={color} radius={[0, 4, 4, 0]} barSize={16}
            isAnimationActive={animate} animationDuration={800}>
            <LabelList dataKey={metric} position="right"
              formatter={(value: number) => metric === "cents" ? formatCents(value)
                : number.format(value)}
              style={{ fontSize: 11, fontWeight: 600, fill: theme.palette.text.secondary }} />
          </Bar>
        </BarChart>
      </ResponsiveContainer>
    </Box>
  </Stack>;
}

// ---------------------------------------------------------------------------
// Formas de pagamento

export function PaymentDonut({ payments }: { payments: SalesPaymentTotal[] }) {
  const theme = useTheme();
  const animate = useChartEntrance("payments");
  const total = payments.reduce((sum, item) => sum + item.total_cents, 0);
  const data = payments.slice(0, 6).map((item, index) => ({
    name: item.name, cents: item.total_cents, count: item.count,
    color: seriesColor(theme, index),
  }));

  return <Stack direction={{ xs: "column", sm: "row" }} spacing={2} sx={{ alignItems: "center",
    px: 0.5, py: 0.5 }}>
    <Box sx={{ position: "relative", width: 168, height: 168, flex: "none" }} role="img"
      aria-label={`Recebimentos por forma de pagamento, total ${formatCents(total)}`}>
      <ResponsiveContainer width="100%" height="100%">
        <PieChart>
          <Pie data={data} dataKey="cents" nameKey="name" innerRadius={52} outerRadius={74}
            startAngle={90} endAngle={-270} stroke={theme.palette.background.paper}
            strokeWidth={3} cornerRadius={3} isAnimationActive={animate}
            animationDuration={850}>
            {data.map(item => <Cell key={item.name} fill={item.color} />)}
          </Pie>
          <Tooltip content={({ active, payload }) => {
            const item = payload?.[0]?.payload as typeof data[number] | undefined;
            if (!active || !item) return null;
            return <ChartTooltipCard title={item.name} rows={[
              { label: "Recebido", value: formatCents(item.cents) },
              { label: "Pagamentos", value: number.format(item.count) },
            ]} />;
          }} />
        </PieChart>
      </ResponsiveContainer>
      <Stack sx={{ position: "absolute", inset: 0, alignItems: "center", justifyContent: "center",
        pointerEvents: "none" }} spacing={0}>
        <Typography sx={{ fontSize: 10.5, color: "text.secondary" }}>Recebido</Typography>
        <Typography sx={{ fontSize: 15, fontWeight: 650 }}>{formatCents(total)}</Typography>
      </Stack>
    </Box>
    <SliceLegend items={data} total={total} />
  </Stack>;
}
