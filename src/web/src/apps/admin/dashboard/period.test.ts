import { describe, expect, it } from "vitest";
import {
  daysInRange, fillDaily, percentChange, previousRange, resolvePeriod,
} from "./period";

const now = new Date(2026, 11, 5); // 05/12/2026, horário local.

describe("resolvePeriod", () => {
  it("resolve hoje e ontem na data comercial local", () => {
    expect(resolvePeriod("today", now)).toEqual({ from: "2026-12-05", to: "2026-12-05" });
    expect(resolvePeriod("yesterday", now)).toEqual({ from: "2026-12-04", to: "2026-12-04" });
  });

  it("conta o dia atual dentro dos últimos N dias", () => {
    expect(resolvePeriod("7", now)).toEqual({ from: "2026-11-29", to: "2026-12-05" });
    expect(daysInRange(resolvePeriod("7", now))).toBe(7);
    expect(daysInRange(resolvePeriod("30", now))).toBe(30);
  });

  it("começa este mês no primeiro dia", () => {
    expect(resolvePeriod("month", now)).toEqual({ from: "2026-12-01", to: "2026-12-05" });
  });

  it("mantém o período personalizado e cai para hoje quando incompleto", () => {
    expect(resolvePeriod("custom", now, { from: "2026-11-10", to: "2026-11-20" }))
      .toEqual({ from: "2026-11-10", to: "2026-11-20" });
    expect(resolvePeriod("custom", now, { from: "", to: "2026-11-20" }))
      .toEqual({ from: "2026-12-05", to: "2026-12-05" });
  });
});

describe("previousRange", () => {
  it("usa o mesmo número de dias, sem sobrepor o período atual", () => {
    expect(previousRange({ from: "2026-11-29", to: "2026-12-05" }))
      .toEqual({ from: "2026-11-22", to: "2026-11-28" });
    expect(previousRange({ from: "2026-12-05", to: "2026-12-05" }))
      .toEqual({ from: "2026-12-04", to: "2026-12-04" });
  });

  it("atravessa a virada do mês", () => {
    expect(previousRange({ from: "2026-12-01", to: "2026-12-05" }))
      .toEqual({ from: "2026-11-26", to: "2026-11-30" });
  });
});

describe("fillDaily", () => {
  it("completa com zero os dias sem venda e preserva os dias com venda", () => {
    const points = fillDaily([
      { business_date: "2026-12-02", orders: 3, total_cents: 12000 },
      { business_date: "2026-12-05", orders: 1, total_cents: 4500 },
    ], { from: "2026-12-01", to: "2026-12-05" });
    expect(points.map(point => point.date)).toEqual([
      "2026-12-01", "2026-12-02", "2026-12-03", "2026-12-04", "2026-12-05",
    ]);
    expect(points.map(point => point.cents)).toEqual([0, 12000, 0, 0, 4500]);
    expect(points[1].orders).toBe(3);
  });

  it("ignora registros fora do período consultado", () => {
    const points = fillDaily([
      { business_date: "2026-11-30", orders: 9, total_cents: 9900 },
    ], { from: "2026-12-01", to: "2026-12-01" });
    expect(points).toEqual([{ date: "2026-12-01", cents: 0, orders: 0 }]);
  });

  it("devolve um único dia sem vendas como zero", () => {
    const points = fillDaily([], { from: "2026-12-05", to: "2026-12-05" });
    expect(points).toEqual([{ date: "2026-12-05", cents: 0, orders: 0 }]);
  });
});

describe("percentChange", () => {
  it("compara com a base do período anterior", () => {
    expect(percentChange(150, 100)).toBe(50);
    expect(percentChange(100, 200)).toBe(-50);
  });

  it("não inventa variação quando não houve base", () => {
    expect(percentChange(100, 0)).toBeNull();
    expect(percentChange(null, 100)).toBeNull();
    expect(percentChange(0, 100)).toBe(-100);
  });
});
