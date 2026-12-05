// Períodos globais do painel. Toda data aqui é a data comercial local (AAAA-MM-DD), a mesma que
// o backend grava em orders.business_date; nenhuma conversão de fuso é aplicada.
import type { SalesDailyTotal } from "../../../shared/api/admin";

export type PeriodKey = "today" | "yesterday" | "7" | "15" | "30" | "month" | "custom";
export type DateRange = { from: string; to: string };

export const periodOptions: Array<{ key: PeriodKey; label: string }> = [
  { key: "today", label: "Hoje" },
  { key: "yesterday", label: "Ontem" },
  { key: "7", label: "Últimos 7 dias" },
  { key: "15", label: "Últimos 15 dias" },
  { key: "30", label: "Últimos 30 dias" },
  { key: "month", label: "Este mês" },
  { key: "custom", label: "Período personalizado" },
];

export function isoDate(date: Date): string {
  const month = String(date.getMonth() + 1).padStart(2, "0");
  const day = String(date.getDate()).padStart(2, "0");
  return `${date.getFullYear()}-${month}-${day}`;
}

export function shiftDays(date: Date, days: number): Date {
  const copy = new Date(date.getFullYear(), date.getMonth(), date.getDate());
  copy.setDate(copy.getDate() + days);
  return copy;
}

export function parseIso(value: string): Date {
  const [year, month, day] = value.split("-").map(Number);
  return new Date(year, (month ?? 1) - 1, day ?? 1);
}

export function resolvePeriod(key: PeriodKey, now = new Date(), custom?: DateRange): DateRange {
  const today = isoDate(now);
  switch (key) {
    case "today": return { from: today, to: today };
    case "yesterday": {
      const day = isoDate(shiftDays(now, -1));
      return { from: day, to: day };
    }
    case "7": case "15": case "30": {
      const length = Number(key);
      return { from: isoDate(shiftDays(now, -(length - 1))), to: today };
    }
    case "month":
      return { from: `${today.slice(0, 7)}-01`, to: today };
    case "custom": {
      if (!custom?.from || !custom.to) return { from: today, to: today };
      return custom.from <= custom.to ? { ...custom }
        : { from: custom.to, to: custom.from };
    }
  }
}

/** Mesmo número de dias, imediatamente antes do período (comparações não se sobrepõem). */
export function previousRange(range: DateRange): DateRange {
  const from = parseIso(range.from);
  const to = parseIso(range.to);
  const length = Math.round((to.getTime() - from.getTime()) / 86_400_000) + 1;
  return { from: isoDate(shiftDays(from, -length)), to: isoDate(shiftDays(from, -1)) };
}

export function daysInRange(range: DateRange): number {
  return Math.max(1,
    Math.round((parseIso(range.to).getTime() - parseIso(range.from).getTime()) / 86_400_000) + 1);
}

export type DailyPoint = { date: string; cents: number; orders: number };

/**
 * Série diária completa do período: dias sem venda entram como zero, nunca como ausentes (o eixo
 * não pode sugerir movimento onde não houve) e nenhum valor é inventado para dias futuros.
 */
export function fillDaily(daily: SalesDailyTotal[], range: DateRange): DailyPoint[] {
  const byDate = new Map(daily.map(item => [item.business_date, item]));
  const result: DailyPoint[] = [];
  const end = parseIso(range.to);
  for (let day = parseIso(range.from); day <= end; day = shiftDays(day, 1)) {
    const key = isoDate(day);
    const item = byDate.get(key);
    result.push({ date: key, cents: item?.total_cents ?? 0, orders: item?.orders ?? 0 });
  }
  return result;
}

export function percentChange(current: number | null, previous: number | null): number | null {
  if (current === null || previous === null || previous <= 0) return null;
  return Math.round(((current - previous) / previous) * 100);
}

/** Rótulo curto do período, usado em descrições e tooltips. */
export function rangeLabel(range: DateRange): string {
  return range.from === range.to ? shortDate(range.from) : `${shortDate(range.from)} a ${shortDate(range.to)}`;
}

export function shortDate(value: string): string {
  const [year, month, day] = value.split("-");
  return `${day}/${month}/${year}`;
}

export function axisDate(value: string): string {
  const [, month, day] = value.split("-");
  return `${day}/${month}`;
}
