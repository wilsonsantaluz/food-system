// Cartão de indicador do painel administrativo. Compartilhado pela primeira linha (KPIs
// financeiros) e pela faixa compacta de administração. A cor é semântica (domínio do indicador),
// o gradiente é suave e o movimento fica desligado em prefers-reduced-motion.
import type { ReactNode } from "react";
import { useEffect, useRef, useState } from "react";
import { Box, Skeleton, Stack, Tooltip, Typography, useMediaQuery } from "@mui/material";
import { alpha, useTheme } from "@mui/material/styles";
import type { Theme } from "@mui/material/styles";
import TrendingDownRounded from "@mui/icons-material/TrendingDownRounded";
import TrendingFlatRounded from "@mui/icons-material/TrendingFlatRounded";
import TrendingUpRounded from "@mui/icons-material/TrendingUpRounded";
import { Line, LineChart, ResponsiveContainer } from "recharts";
import { Link as RouterLink } from "react-router-dom";
import { formatCents } from "../../api/client";
import { dashboardPalettes, type DashboardTone } from "../../theme/tokens";

export function useReducedMotion(): boolean {
  return useMediaQuery("(prefers-reduced-motion: reduce)");
}

/**
 * Contagem crescente até o valor real. Parte do valor já exibido (não de zero), então uma
 * atualização periódica com o mesmo valor não reinicia nada, e a última quadra é exatamente o
 * valor da API. Em prefers-reduced-motion o valor aparece de imediato.
 */
export function useCountUp(target: number | null, duration = 760): number {
  const reduced = useReducedMotion();
  const [value, setValue] = useState(target ?? 0);
  const shownRef = useRef(target ?? 0);

  useEffect(() => {
    if (target === null) {
      shownRef.current = 0;
      setValue(0);
      return;
    }
    const from = shownRef.current;
    if (reduced || from === target) {
      shownRef.current = target;
      setValue(target);
      return;
    }
    let frame = 0;
    const started = performance.now();
    const tick = (now: number) => {
      const progress = Math.min(1, (now - started) / duration);
      const eased = 1 - (1 - progress) ** 3;
      setValue(Math.round(from + (target - from) * eased));
      if (progress < 1) frame = requestAnimationFrame(tick);
      else shownRef.current = target;
    };
    frame = requestAnimationFrame(tick);
    return () => {
      cancelAnimationFrame(frame);
      shownRef.current = target;
    };
  }, [target, duration, reduced]);

  return value;
}

/** Valor monetário animado; termina exatamente no valor consultado da API. */
export function CountUpCents({ cents }: { cents: number | null }) {
  const value = useCountUp(cents);
  return <>{cents === null ? "—" : formatCents(value)}</>;
}

/** Contagem animada para totais de cadastro; termina exatamente no valor da API. */
export function CountUpNumber({ value }: { value: number | null }) {
  const shown = useCountUp(value);
  return <>{value === null ? "—" : shown.toLocaleString("pt-BR")}</>;
}

export type MetricTrend = {
  /** Variação percentual em relação ao período anterior; null quando não há base. */
  percent: number | null;
  label: string;
  /** Para indicadores em que crescer é ruim (valores em aberto): a cor acompanha o sentido. */
  invert?: boolean;
};

export type MetricCardProps = {
  title: string;
  value: ReactNode;
  tone: DashboardTone;
  icon: ReactNode;
  description?: ReactNode;
  tooltip?: string;
  trend?: MetricTrend;
  sparkline?: number[];
  loading?: boolean;
  compact?: boolean;
  to?: string;
  /** Rótulo curto exibido acima do valor, por exemplo "Tempo real". */
  badge?: string;
};

function trendIcon(percent: number) {
  if (percent > 0.5) return <TrendingUpRounded sx={{ fontSize: 15 }} />;
  if (percent < -0.5) return <TrendingDownRounded sx={{ fontSize: 15 }} />;
  return <TrendingFlatRounded sx={{ fontSize: 15 }} />;
}

function TrendChip({ trend, tone, mode }: { trend: MetricTrend; tone: DashboardTone;
  mode: "light" | "dark" }) {
  const { percent } = trend;
  const palette = dashboardPalettes[mode][tone];
  // O sentido do indicador vira cor; o sinal e o tooltip continuam explicando o número.
  const favorable = percent === null || ((percent > 0) !== Boolean(trend.invert));
  const color = favorable ? palette.accent : dashboardPalettes[mode].alert.accent;
  const text = percent === null ? "sem base" : `${percent > 0 ? "+" : ""}${percent}%`;
  return <Tooltip title={trend.label}>
    <Box component="span" sx={{ display: "inline-flex", alignItems: "center", gap: 0.4,
      px: 0.8, height: 20, borderRadius: 99, fontSize: 11.5, fontWeight: 600, color,
      backgroundColor: alpha(color, mode === "light" ? 0.1 : 0.16),
      "& svg": { fontSize: 14 } }}>
      {percent !== null && trendIcon(percent)}
      {text}
    </Box>
  </Tooltip>;
}

export function MetricCard(props: MetricCardProps) {
  const {
    title, value, tone, icon, description, tooltip, trend, sparkline, loading, compact, to,
    badge,
  } = props;
  const theme = useTheme();
  const mode = theme.palette.mode;
  const palette = dashboardPalettes[mode][tone];
  const reduced = useReducedMotion();
  const surface = theme.palette.background.paper;
  const interactive = Boolean(to);

  const body = <>
    {loading ? <>
      <Stack direction="row" justifyContent="space-between" sx={{ mb: 1 }}>
        <Skeleton variant="rounded" width={34} height={34} />
        <Skeleton variant="rounded" width={52} height={20} />
      </Stack>
      <Skeleton variant="text" width="55%" height={16} />
      <Skeleton variant="text" width="70%" height={compact ? 24 : 32} />
      {!compact && <Skeleton variant="text" width="85%" height={14} sx={{ mt: 0.5 }} />}
    </> : <>
      <Stack direction="row" alignItems="flex-start" justifyContent="space-between" spacing={1}
        sx={{ mb: 0.75 }}>
        <Box aria-hidden="true" sx={{ width: compact ? 28 : 34, height: compact ? 28 : 34,
          borderRadius: 1.25, flex: "none", display: "grid", placeItems: "center",
          color: palette.accent, backgroundColor: alpha(palette.accent, mode === "light" ? 0.13 : 0.18),
          "& svg": { fontSize: compact ? 17 : 20 } }}>{icon}</Box>
        <Stack direction="row" spacing={0.6} alignItems="center" sx={{ minWidth: 0 }}>
          {badge && <Box component="span" sx={{ fontSize: 10.5, fontWeight: 600,
            letterSpacing: "0.02em", color: "text.secondary", whiteSpace: "nowrap" }}>
            {badge}
          </Box>}
          {trend && trend.percent !== null
            && <TrendChip trend={trend} tone={tone} mode={mode} />}
        </Stack>
      </Stack>
      <Typography sx={{ fontSize: compact ? 11.5 : 12, fontWeight: 600,
        letterSpacing: "0.015em", color: "text.secondary", lineHeight: 1.3 }} noWrap>
        {title}
      </Typography>
      <Stack direction="row" alignItems="flex-end" justifyContent="space-between" spacing={1}
        sx={{ minWidth: 0 }}>
        <Typography component="p" sx={{ fontSize: compact ? 19 : 25, fontWeight: 650,
          lineHeight: 1.25, letterSpacing: "-0.015em", color: "text.primary",
          fontVariantNumeric: "tabular-nums", whiteSpace: "nowrap", minWidth: 0 }}>
          {value}
        </Typography>
        {sparkline && sparkline.length > 1 && !compact && <Box sx={{ width: 74, height: 30,
          flex: "none", mt: 0.5 }} aria-hidden="true">
          <ResponsiveContainer width="100%" height="100%">
            <LineChart data={sparkline.map((cents, index) => ({ index, cents }))}>
              <Line type="monotone" dataKey="cents" stroke={palette.accent} strokeWidth={2}
                dot={false} isAnimationActive={!reduced} animationDuration={700} />
            </LineChart>
          </ResponsiveContainer>
        </Box>}
      </Stack>
      {!compact && description && <Typography sx={{ mt: 0.25, fontSize: 11.5,
        color: "text.secondary", lineHeight: 1.4, overflow: "hidden",
        textOverflow: "ellipsis", display: "-webkit-box", WebkitLineClamp: 2 }}>
        {description}
      </Typography>}
    </>}
  </>;

  const sx = {
    display: "flex", flexDirection: "column", height: "100%", minWidth: 0,
    px: compact ? 1.25 : 1.75, py: compact ? 1 : 1.5,
    minHeight: compact ? 74 : 124, borderRadius: 1.75, border: 1, borderColor: "divider",
    background: `linear-gradient(135deg, ${palette.tint} 0%, ${surface} 92%)`,
    transition: "transform .2s ease, box-shadow .2s ease, border-color .2s ease",
    "&:hover": { transform: "translateY(-3px)", borderColor: alpha(palette.accent, 0.42),
      boxShadow: mode === "light"
        ? "0 10px 24px -12px rgba(37, 49, 43, 0.28)"
        : "0 12px 26px -14px rgba(0, 0, 0, 0.75)" },
    "@media (prefers-reduced-motion: reduce)": { transition: "none",
      "&:hover": { transform: "none" } },
  } as const;

  const content = <Box component={interactive ? RouterLink : "div"} to={to}
    sx={{ ...sx, textDecoration: "none", color: "inherit",
      "&:focus-visible": { outline: `2px solid ${palette.accent}`, outlineOffset: 2 } }}>
    {body}
  </Box>;

  if (!tooltip) return content;
  return <Tooltip title={tooltip} placement="top"><Box sx={{ height: "100%" }}>{content}</Box></Tooltip>;
}

/** Cor de acento do domínio, para uso em cabeçalhos e pílulas dos gráficos. */
export function toneAccent(theme: Theme, tone: DashboardTone): string {
  return dashboardPalettes[theme.palette.mode][tone].accent;
}
