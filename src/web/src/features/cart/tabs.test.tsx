import { describe, expect, it, vi } from "vitest";
import { createTerminalApi } from "../terminals/api";
import { buildLine, cartReducer, emptyCart, newKey } from "./cart";
import type { CartState } from "./cart";

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
const A = "11111111-1111-4111-8111-111111111111";
const B = "22222222-2222-4222-8222-222222222222";

const burger = {
  product_id: "00000000-0000-4000-8000-000000000001", code: "B", description: "Hambúrguer", category: "Lanches",
  unit: "UN", available: true, amount_cents: 3000, image_url: null,
};
const withLine = (attendanceId: string): CartState => cartReducer(emptyCart, {
  type: "add", attendanceId, line: buildLine({ item: burger, groups: [], selections: [], quantity: 1, note: "" }, newKey()),
});

describe("troca de atendimento no tablet", () => {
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
