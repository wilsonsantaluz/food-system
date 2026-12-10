import { describe, expect, it, vi } from "vitest";
import { createCartApi, orderBlocker, submissionMessage } from "./api";
import { ApiError } from "../../shared/api/client";

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

describe("cartão-comanda no tablet", () => {
  it("reads tab_code_required from the table state and sends the code in the query", async () => {
    const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) =>
      json(200, { attendance: null, requests: [], tab_code_required: true }));
    const api = createCartApi(fetchFn);
    await expect(api.tableState()).resolves.toMatchObject({ attendance: null, tab_code_required: true });
    expect(fetchFn.mock.calls[0][0]).toBe("/v1/tablet/attendance");
    await api.tableState(undefined, "REST 001");
    expect(fetchFn.mock.calls[1][0]).toBe("/v1/tablet/attendance?tab_code=REST%20001");
  });

  it("checks the typed code and returns the suggestions", async () => {
    const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) =>
      json(200, { state: "unknown", suggestions: ["REST-001"] }));
    const api = createCartApi(fetchFn);
    await expect(api.checkTabCode("RSET-001")).resolves.toEqual({ state: "unknown", suggestions: ["REST-001"] });
    expect(fetchFn.mock.calls[0][0]).toBe("/v1/tablet/tab-cards/check");
    expect(JSON.parse(String(fetchFn.mock.calls[0][1]?.body))).toEqual({ code: "RSET-001" });
    const free = createCartApi(async () => json(200, { state: "free", code: "REST-001" }));
    await expect(free.checkTabCode("rest 1")).resolves.toEqual({ state: "free", code: "REST-001", suggestions: [] });
    await expect(createCartApi(async () => json(401, { error: "unauthorized" })).checkTabCode("A"))
      .rejects.toBeInstanceOf(ApiError);
  });

  it("asks the bill with the code and no attendance id", async () => {
    const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) => json(201, { id: "x", kind: "bill" }));
    const api = createCartApi(fetchFn);
    await api.callService("bill", null, "REST-001");
    expect(JSON.parse(String(fetchFn.mock.calls[0][1]?.body)))
      .toEqual({ kind: "bill", attendance_id: null, tab_code: "REST-001" });
    await api.callService("waiter", "11111111-1111-4111-8111-111111111111");
    expect(JSON.parse(String(fetchFn.mock.calls[1][1]?.body)))
      .toEqual({ kind: "waiter", attendance_id: "11111111-1111-4111-8111-111111111111" });
  });

  it("does not block ordering without an open table when the code is asked on send", () => {
    expect(orderBlocker(null)).not.toBe("");
    expect(orderBlocker(null, false, true)).toBe("");
    expect(orderBlocker(undefined, false, true)).not.toBe("");
    expect(orderBlocker({ status: "closing" }, false, true)).not.toBe("");
  });

  it("explains code rejections to the customer", () => {
    expect(submissionMessage(new ApiError(422, "tab_card_unknown"))).toContain("Confira o código");
    expect(submissionMessage(new ApiError(422, "tab_card_inactive"))).toContain("atendente");
    expect(submissionMessage(new ApiError(422, "required_field:tab_code"))).toContain("código");
  });
});
