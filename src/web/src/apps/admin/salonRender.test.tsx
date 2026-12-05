import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";

import type { SalonTable } from "../../features/orders/api";
import { SalonTableCard } from "./SalonTableCard";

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

describe("cartão de mesa do mapa", () => {
  it("mostra mesa livre sem valor em aberto", () => {
    const markup = text(renderToStaticMarkup(
      <SalonTableCard table={table()} valueCents={null} now={NOW} />));
    expect(markup).toContain('aria-label="Mesa 12: Livre"');
    expect(markup).toContain("Disponível para atendimento.");
    expect(markup).not.toContain("Em aberto");
  });

  it("mostra comanda, atendente, tempo e valor da mesa ocupada", () => {
    const markup = text(renderToStaticMarkup(<SalonTableCard
      table={table({ occupancy: "occupied", order_id: "o1", order_number: 7,
        order_status: "open", channel: "salon", opened_at: "2026-12-04T11:45:00Z",
        opened_by_name: "Ana", people: 2, ready_count: 1, preparing_count: 2 })}
      valueCents={4250} now={NOW} />));
    expect(markup).toContain('aria-label="Mesa 12: Comanda aberta"');
    expect(markup).toContain("Comanda #7");
    expect(markup).toContain("Salão");
    expect(markup).toContain("Atendente: Ana");
    expect(markup).toContain("15 min");
    expect(markup).toContain("2 pessoas");
    expect(markup).toContain("1 pronto(s)");
    expect(markup).toContain("2 em preparo");
    expect(markup).toContain("R$ 42,50");
  });

  it("mostra conta pedida e travessão quando o valor não está disponível", () => {
    const markup = text(renderToStaticMarkup(<SalonTableCard
      table={table({ occupancy: "occupied", order_id: "o1", order_number: 8,
        order_status: "closing", bill_requested: true,
        opened_at: "2026-12-04T11:30:00Z" })}
      valueCents={null} now={NOW} />));
    expect(markup).toContain('aria-label="Mesa 12: Conta pedida"');
    expect(markup).toContain("Em aberto");
    expect(markup).toContain("—");
  });
});
