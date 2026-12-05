import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";

import type { SalonTable } from "../../features/orders/api";
import { SalonTableCard } from "./SalonTableCard";
import { TableVisual, drawnChairs } from "./TableVisual";

const NOW = Date.parse("2026-12-04T12:00:00Z");

const table = (overrides: Partial<SalonTable> = {}): SalonTable => ({
  table_id: "t1", identification: "12", room_id: "r1", room_name: "Salão",
  occupancy: "free", order_id: null, order_number: null, order_status: null,
  channel: null, opened_at: null, opened_by_name: null, people: null,
  ready_count: 0, preparing_count: 0, waiting_count: 0, service_pending_count: 0,
  bill_requested: false, commercial_pending_count: 0, legacy_without_production: false,
  ...overrides,
});

const text = (markup: string) => markup.replace(/\s/g, " ");
const chairCount = (markup: string) => (markup.match(/salon-chair/g) ?? []).length;

describe("cartão de mesa do mapa", () => {
  it("mostra mesa livre com a capacidade cadastrada", () => {
    const markup = text(renderToStaticMarkup(
      <SalonTableCard table={table()} capacity={4} valueCents={null} now={NOW} />));
    expect(markup).toContain('aria-label="Mesa 12: Livre"');
    expect(markup).toContain("4 lugares");
    expect(markup).not.toContain("Disponível para atendimento");
    expect(chairCount(markup)).toBe(4);
  });

  it("mostra ocupação, tempo, pessoas e valor da mesa ocupada", () => {
    const markup = text(renderToStaticMarkup(<SalonTableCard
      table={table({ occupancy: "occupied", order_id: "o1", order_number: 7,
        order_status: "open", channel: "salon", opened_at: "2026-12-04T11:45:00Z",
        opened_by_name: "Ana", people: 2, ready_count: 1, preparing_count: 2 })}
      capacity={2} valueCents={4250} now={NOW} />));
    expect(markup).toContain('aria-label="Mesa 12: Ocupada"');
    expect(markup).toContain("Ocupada");
    expect(markup).toContain("há 15 min");
    expect(markup).toContain("2 pessoas");
    expect(markup).toContain("R$ 42,50");
    expect(markup).toContain('aria-label="1 pedido(s) pronto(s)"');
    expect(chairCount(markup)).toBe(2);
  });

  it("evento simultâneo não substitui a ocupação: conta pedida mantém a mesa ocupada", () => {
    const markup = text(renderToStaticMarkup(<SalonTableCard
      table={table({ occupancy: "occupied", order_id: "o1", order_number: 8,
        order_status: "closing", bill_requested: true,
        opened_at: "2026-12-04T11:30:00Z" })}
      valueCents={null} now={NOW} />));
    expect(markup).toContain('aria-label="Mesa 12: Conta pedida"');
    expect(markup).toContain("Conta pedida");
    expect(markup).toContain('aria-label="Conta solicitada"');
    expect(markup).toContain("Em aberto");
    expect(markup).toContain("—");
  });
});

describe("mesa vetorial parametrizada", () => {
  it("desenha exatamente a capacidade cadastrada", () => {
    for (const capacity of [2, 4, 6, 8]) {
      const markup = renderToStaticMarkup(<TableVisual identification="X" capacity={capacity}
        colors={{ background: "#fff", accent: "#000" }} />);
      expect(chairCount(markup)).toBe(capacity);
    }
  });

  it("limita o desenho a doze cadeiras sem truncar a capacidade textual", () => {
    expect(drawnChairs(20)).toBe(12);
    const markup = text(renderToStaticMarkup(<TableVisual identification="X" capacity={20}
      colors={{ background: "#fff", accent: "#000" }} />));
    expect(chairCount(markup)).toBe(12);
    expect(markup).toContain("20 lugares");
  });

  it("não desenha cadeiras quando a capacidade não está cadastrada", () => {
    const markup = renderToStaticMarkup(<TableVisual identification="X" capacity={null}
      colors={{ background: "#fff", accent: "#000" }} />);
    expect(chairCount(markup)).toBe(0);
  });
});
