import { describe, expect, it } from "vitest";

import type { Order, SalonTable } from "../../features/orders/api";
import {
  channelLabel, formatElapsed, groupTablesByRoom, indexOrdersById, orderMatchesSearch,
  orderStatusLabel, orderStatusTone, orderValueCents, tableSignal,
} from "./salon";

const table = (overrides: Partial<SalonTable> = {}): SalonTable => ({
  table_id: "t1", identification: "12", room_id: "r1", room_name: "Salão",
  occupancy: "free", order_id: null, order_number: null, order_status: null,
  channel: null, opened_at: null, opened_by_name: null, people: null,
  ready_count: 0, preparing_count: 0, waiting_count: 0, service_pending_count: 0,
  bill_requested: false, commercial_pending_count: 0, legacy_without_production: false,
  ...overrides,
});

const order = (overrides: Partial<Order> = {}): Order => ({
  id: "o1", number: 7, business_date: "2026-12-04", channel: "salon", table_id: "t1",
  table_identification: "12", status: "open", people: 2, customer_document: null,
  opened_at: "2026-12-04T11:45:00Z", closed_at: null, paid_at: null,
  subtotal_cents: 4250, service_fee_bps: 0, service_fee_cents: 0, discount_cents: 0,
  discount_reason: null, total_cents: 4250, paid_cents: 0, change_cents: 0,
  balance_cents: 4250, cancel_reason: null, version: 1, customer_id: null,
  customer_name: "Maria", customer_phone: null, delivery_address: null,
  delivery_zone_id: null, delivery_zone_description: null, delivery_fee_cents: 0,
  estimated_minutes: null, scheduled_for: null, courier_id: null, attendant_id: null,
  note: null, stage: null, call_number: null, finish_on_payment: false,
  commercial_pending_count: 0, items: [], payments: [], fiscal: null,
  ...overrides,
});

const NOW = Date.parse("2026-12-04T12:00:00Z");

describe("agrupamento do quadro do salão", () => {
  it("mantém a ordem do servidor e agrupa por ambiente", () => {
    const groups = groupTablesByRoom([
      table({ table_id: "a", identification: "01", room_id: "r1", room_name: "Salão" }),
      table({ table_id: "b", identification: "02", room_id: "r1", room_name: "Salão" }),
      table({ table_id: "c", identification: "01", room_id: "r2", room_name: "Varanda" }),
    ]);
    expect(groups.map(group => group.roomName)).toEqual(["Salão", "Varanda"]);
    expect(groups[0].tables.map(row => row.identification)).toEqual(["01", "02"]);
    expect(groups[1].tables).toHaveLength(1);
  });

  it("devolve lista vazia sem mesas", () => {
    expect(groupTablesByRoom([])).toEqual([]);
  });
});

describe("situação apresentada da mesa", () => {
  it("livre quando não há comanda", () => {
    expect(tableSignal(table())).toMatchObject({ key: "free", label: "Livre", tone: "success" });
  });

  it("comanda aberta e em fechamento", () => {
    expect(tableSignal(table({ order_id: "o1", order_status: "open" })))
      .toMatchObject({ key: "occupied", label: "Comanda aberta", tone: "info" });
    expect(tableSignal(table({ order_id: "o1", order_status: "closing" })))
      .toMatchObject({ key: "closing", label: "Em fechamento", tone: "warning" });
  });

  it("conta pedida e chamado têm prioridade sobre a ocupação", () => {
    const base = { order_id: "o1", order_status: "open" as const };
    expect(tableSignal(table({ ...base, bill_requested: true })))
      .toMatchObject({ key: "bill", label: "Conta pedida", tone: "warning" });
    expect(tableSignal(table({ ...base, service_pending_count: 2 })))
      .toMatchObject({ key: "call", label: "Chamado", tone: "warning" });
    expect(tableSignal(table({ ...base, bill_requested: true, service_pending_count: 2 })).key)
      .toBe("bill");
  });
});

describe("valor em aberto da comanda", () => {
  it("cruza o id da comanda do quadro com a lista de pedidos", () => {
    const byId = indexOrdersById([order(), order({ id: "o2", total_cents: 1000 })]);
    expect(orderValueCents("o1", byId)).toBe(4250);
    expect(orderValueCents("o2", byId)).toBe(1000);
  });

  it("devolve null sem comanda ou com lista indisponível", () => {
    expect(orderValueCents(null, new Map())).toBeNull();
    expect(orderValueCents("o1", new Map())).toBeNull();
  });
});

describe("tempo aberto", () => {
  it("formata minutos, horas e dias", () => {
    expect(formatElapsed(null, NOW)).toBe("—");
    expect(formatElapsed("data inválida", NOW)).toBe("—");
    expect(formatElapsed("2026-12-04T11:59:30Z", NOW)).toBe("agora");
    expect(formatElapsed("2026-12-04T11:45:00Z", NOW)).toBe("15 min");
    expect(formatElapsed("2026-12-04T10:55:00Z", NOW)).toBe("1 h 5 min");
    expect(formatElapsed("2026-12-04T11:00:00Z", NOW)).toBe("1 h");
    expect(formatElapsed("2026-12-02T09:00:00Z", NOW)).toBe("2 d 3 h");
    expect(formatElapsed("2026-12-04T15:00:00Z", NOW)).toBe("agora");
  });
});

describe("rótulos e busca dos atendimentos", () => {
  it("traduz canal e status", () => {
    expect(channelLabel("salon")).toBe("Salão");
    expect(channelLabel("delivery")).toBe("Delivery");
    expect(channelLabel(null)).toBe("—");
    expect(orderStatusLabel("closing")).toBe("Em fechamento");
    expect(orderStatusLabel(null)).toBe("—");
    expect(orderStatusTone("paid")).toBe("success");
    expect(orderStatusTone("cancelled")).toBe("neutral");
  });

  it("busca por número, mesa, cliente, canal e status", () => {
    const row = order({ number: 42, table_identification: "12", customer_name: "Maria" });
    expect(orderMatchesSearch(row, "")).toBe(true);
    expect(orderMatchesSearch(row, " 42 ")).toBe(true);
    expect(orderMatchesSearch(row, "12")).toBe(true);
    expect(orderMatchesSearch(row, "maria")).toBe(true);
    expect(orderMatchesSearch(row, "salão")).toBe(true);
    expect(orderMatchesSearch(row, "aberta")).toBe(true);
    expect(orderMatchesSearch(row, "inexistente")).toBe(false);
  });
});
