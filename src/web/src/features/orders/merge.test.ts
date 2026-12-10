import { describe, expect, it, vi } from "vitest";
import { ApiError } from "../../shared/api/client";
import { mergeMessage } from "../../apps/operations/pdv/MergeDialog";
import { createOrdersApi } from "./api";

const A = "11111111-1111-4111-8111-111111111111";
const B = "22222222-2222-4222-8222-222222222222";
const I = "33333333-3333-4333-8333-333333333333";
const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

describe("unir comandas e mover itens", () => {
  it("merges with the target version in If-Match and the source in the body", async () => {
    const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) => json(200, { id: A }));
    await createOrdersApi(fetchFn).merge("tok", A, A, 4, B, 7, "Mesa juntou");
    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toContain(`/orders/${A}/merge`);
    expect(JSON.stringify(init?.headers)).toContain('\\"4\\"');
    expect(JSON.parse(String(init?.body))).toEqual({ source_order_id: B, source_version: 7, reason: "Mesa juntou" });
  });

  it("moves the chosen items with the source version in If-Match", async () => {
    const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) => json(200, { source: {}, target: {} }));
    await createOrdersApi(fetchFn).moveItems("tok", A, A, 3, B, 5, [I], "Racharam");
    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toContain(`/orders/${A}/move-items`);
    expect(JSON.stringify(init?.headers)).toContain('\\"3\\"');
    expect(JSON.parse(String(init?.body))).toEqual({ to_order_id: B, to_version: 5, item_ids: [I], reason: "Racharam" });
  });

  it("explains the refusals", () => {
    expect(mergeMessage(new ApiError(409, "order_has_payments"))).toContain("pagamento");
    expect(mergeMessage(new ApiError(422, "required_field:reason"))).toContain("motivo");
    expect(mergeMessage(new ApiError(412, "version_conflict"))).toContain("mudou");
    expect(mergeMessage(new Error("x"))).toContain("Não foi possível");
  });
});
