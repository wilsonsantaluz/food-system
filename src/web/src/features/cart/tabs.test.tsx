import { describe, expect, it, vi } from "vitest";
import { ApiError } from "../../shared/api/client";
import { createTerminalApi } from "../terminals/api";
import { createCartApi, tabLabel } from "./api";
import type { TableTab } from "./api";
import { buildLine, cartReducer, emptyCart, newKey } from "./cart";
import type { CartState } from "./cart";

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
const A = "11111111-1111-4111-8111-111111111111";
const B = "22222222-2222-4222-8222-222222222222";
const tab = (extra: Partial<TableTab> = {}): TableTab =>
  ({ attendance_id: A, order_number: 7, name: null, current: true, ...extra });

const burger = {
  product_id: "00000000-0000-4000-8000-000000000001", code: "B", description: "Hambúrguer", category: "Lanches",
  unit: "UN", available: true, amount_cents: 3000, image_url: null,
};
const withLine = (attendanceId: string): CartState => cartReducer(emptyCart, {
  type: "add", attendanceId, line: buildLine({ item: burger, groups: [], selections: [], quantity: 1, note: "" }, newKey()),
});

describe("comandas da mesa no tablet", () => {
  it("labels the main comanda by number and the others by name", () => {
    expect(tabLabel(tab())).toBe("Comanda 7");
    expect(tabLabel(tab({ name: "Ana" }))).toBe("Ana");
  });

  it("lists, opens and selects comandas through the terminal transport", async () => {
    const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) => json(200, { self_open: true, data: [tab()] }));
    const api = createCartApi(fetchFn);
    await expect(api.tabs()).resolves.toEqual({ self_open: true, data: [tab()] });
    expect(fetchFn.mock.calls[0][0]).toBe("/v1/tablet/tabs");

    const created = vi.fn(async (_url: string, _init?: RequestInit) => json(201, { self_open: true, data: [] }));
    await createCartApi(created).openTab("Ana");
    expect(created.mock.calls[0][0]).toBe("/v1/tablet/tabs");
    expect(created.mock.calls[0][1]?.method).toBe("POST");
    expect(JSON.parse(String(created.mock.calls[0][1]?.body))).toEqual({ name: "Ana" });
    expect(JSON.stringify(created.mock.calls[0][1]?.headers)).toContain("X-RhemAlice-Terminal");

    await createCartApi(created).openTab("Bia", "123456");
    expect(JSON.parse(String(created.mock.calls[1][1]?.body))).toEqual({ name: "Bia", pin: "123456" });

    const selected = vi.fn(async (_url: string, _init?: RequestInit) => json(200, { self_open: true, data: [] }));
    await createCartApi(selected).selectTab(B);
    expect(selected.mock.calls[0][0]).toBe(`/v1/tablet/tabs/${B}/select`);
    await expect(createCartApi(selected).selectTab("../x")).rejects.toBeInstanceOf(RangeError);
  });

  it("surfaces the server code when a comanda cannot be opened", async () => {
    const taken = createCartApi(async () => json(409, { error: "tab_name_taken" }));
    await expect(taken.openTab("Ana")).rejects.toMatchObject({ code: "tab_name_taken" });
    const pin = createCartApi(async () => json(422, { error: "invalid_field:pin" }));
    await expect(pin.openTab("Ana")).rejects.toBeInstanceOf(ApiError);
  });

  it("keeps one cart per comanda while switching", () => {
    // Troca A -> B: o carrinho de A é guardado e B começa vazio; ao voltar, A reaparece.
    const carts = new Map<string, CartState>();
    const inA = withLine(A);
    carts.set(A, inA);
    const inB = cartReducer(emptyCart, { type: "attendance", attendanceId: B });
    expect(inB.lines).toHaveLength(0);
    expect(cartReducer(inB, { type: "restore", state: carts.get(A)! })).toBe(inA);
    expect(cartReducer(inA, { type: "restore", state: inB }).attendanceId).toBe(B);
    // Sem troca (comanda encerrada): o carrinho não é reaproveitado por outra comanda.
    expect(cartReducer(inA, { type: "attendance", attendanceId: B }).lines).toHaveLength(0);
  });

  it("starts or moves the table only with the waiter PIN and the table code", async () => {
    const session = { id: "s", attendance_id: A, order_number: 7, status: "open", opened_at: "2026-12-09T10:00:00Z" };
    const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) => json(201, { session }));
    await expect(createTerminalApi(fetchFn).startSession("246810", "M2")).resolves.toMatchObject({ attendance_id: A });
    expect(fetchFn.mock.calls[0][0]).toBe("/v1/tablet/session");
    expect(JSON.parse(String(fetchFn.mock.calls[0][1]?.body))).toEqual({ pin: "246810", table_code: "M2" });
    const wrong = createTerminalApi(async () => json(422, { error: "invalid_credentials" }));
    await expect(wrong.startSession("000000", "M2")).rejects.toMatchObject({ code: "invalid_credentials" });
  });
});
