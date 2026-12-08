import { describe, expect, it, vi } from "vitest";
import { ApiError, friendlyError } from "../../shared/api/client";
import { proxyAllows, proxyAllowsWrite, proxyKeepsCookie } from "../../shared/api/proxyRules";
import { createTerminalApi, csrfHeader, formatPairingInput, pairingPath } from "./api";
import type { TerminalIdentity } from "./api";

const json = (status: number, body: unknown, headers: Record<string, string> = {}) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json", ...headers } });

const identity: TerminalIdentity = {
  terminal_id: "t1", name: "Tablet mesa 7",
  company: { id: "c1", name: "Sabor da Casa", logo_url: "/v1/tablet/logo" },
  establishment: { id: "e1", name: "Centro" },
  table: { id: "m7", identification: "07", room_name: "Salão" },
};

describe("pairing client", () => {
  it("sends the code and non-identifying platform metadata, with CSRF and the same-origin cookie", async () => {
    const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) => json(201, identity));
    await expect(createTerminalApi(fetchFn).pair(" ABCD-EFGH ")).resolves.toEqual(identity);
    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(pairingPath);
    expect(init?.method).toBe("POST");
    expect(init?.credentials).toBe("same-origin");
    expect((init?.headers as Record<string, string>)[csrfHeader]).toBe("1");
    expect(JSON.parse(String(init?.body))).toMatchObject({ code: "ABCD-EFGH" });
    expect(Object.keys(JSON.parse(String(init?.body))).sort()).toEqual(["code", "model", "platform"]);
    expect(JSON.stringify(init?.headers)).not.toMatch(/authorization/i);
  });
  it("maps rejected, expired, used and limited codes to staff-friendly messages", async () => {
    for (const [code, text] of [["pairing_code_expired", "expirado"], ["pairing_code_used", "já foi usado"],
      ["pairing_code_invalid", "não encontrado"], ["table_inactive", "mesa"]]) {
      await expect(createTerminalApi(async () => json(422, { error: code })).pair("ABCDEFGH"))
        .rejects.toThrow(text);
    }
    const limited = createTerminalApi(async () => json(429, { error: "pairing_temporarily_limited" },
      { "Retry-After": "600" }));
    await expect(limited.pair("ABCDEFGH")).rejects.toMatchObject({ status: 429, retryAfter: 600 });
    await expect(limited.pair("ABCDEFGH")).rejects.toThrow("10 minuto");
  });
  it("never treats a network failure as a successful pairing", async () => {
    await expect(createTerminalApi(async () => { throw new TypeError("network"); }).pair("ABCDEFGH"))
      .rejects.toBeInstanceOf(ApiError);
  });
  it("reports HTTPS misconfiguration instead of pretending the tablet is unpaired", async () => {
    await expect(createTerminalApi(async () => json(403, { error: "https_required" })).current())
      .rejects.toThrow("HTTPS");
  });
  it("resolves the company logo against the configured API origin", async () => {
    const status = await createTerminalApi(async () => json(200, identity), "https://pdv.local").current();
    expect(status.paired && status.identity.company.logo_url).toBe("https://pdv.local/v1/tablet/logo");
  });
  it("formats the typed code for the staff member", () => {
    expect(formatPairingInput("abcd")).toBe("ABCD");
    expect(formatPairingInput("abcdefgh")).toBe("ABCD-EFGH");
    expect(formatPairingInput("ab cd-ef gh 12")).toBe("ABCD-EFGH");
    expect(friendlyError(429, "pairing_temporarily_limited")).toContain("15 minuto");
  });
});

describe("Vite proxy rules (development only)", () => {
  it("lets the tablet write through /v1/tablet/ with its cookie", () => {
    expect(proxyAllows("POST", "/v1/tablet/pairing")).toBe(true);
    expect(proxyKeepsCookie("/v1/tablet/terminal")).toBe(true);
  });
  it("lets the public panel pair and tracking exchange cookies", () => {
    expect(proxyAllows("POST", "/v1/public/panel/pairing")).toBe(true);
    expect(proxyAllows("POST", "/v1/public/tracking/session")).toBe(true);
    expect(proxyAllows("DELETE", "/v1/public/tracking/session")).toBe(true);
    expect(proxyAllows("GET", "/v1/public/panel")).toBe(true);
    expect(proxyKeepsCookie("/v1/public/panel")).toBe(true);
    expect(proxyKeepsCookie("/v1/public/tracking")).toBe(true);
    expect(proxyAllows("POST", "/v1/public/panel/other")).toBe(false);
  });
  it("allows the administrative console to write its resources without cookies", () => {
    const company = "/v1/companies/11111111-1111-1111-1111-111111111111";
    const est = "/v1/establishments/22222222-2222-2222-2222-222222222222";
    expect(proxyAllows("POST", `${company}/customers`)).toBe(true);
    expect(proxyAllows("PUT", `${company}/products/33333333-3333-3333-3333-333333333333`)).toBe(true);
    expect(proxyAllows("POST", `${est}/stock-receipts`)).toBe(false);
    expect(proxyAllows("POST", `${est}/stock/receipts`)).toBe(true);
    const receipts = `${est}/customers/11111111-1111-4111-8111-111111111111/receipts`;
    expect(proxyAllows("POST", receipts)).toBe(true);
    expect(proxyAllows("DELETE", receipts)).toBe(false);
    expect(proxyAllows("PUT", `${est}/stock-warehouses/44444444-4444-4444-4444-444444444444`)).toBe(true);
    expect(proxyAllows("DELETE", `${est}/table-terminals/55555555-5555-5555-5555-555555555555`)).toBe(true);
    expect(proxyAllows("POST", `${est}/table-terminals`)).toBe(true);
    expect(proxyKeepsCookie(`${est}/products`)).toBe(false);
    expect(proxyAllows("POST", "/v1/economic-groups")).toBe(true);
    expect(proxyAllows("POST", `${company}/users`)).toBe(false);
    expect(proxyAllows("POST", "/v1/establishments/x/table-terminals")).toBe(false);
    expect(proxyAllows("PUT", "/v1/tablet")).toBe(false);
    expect(proxyAllows("GET", "/v1/me/contexts")).toBe(true);
    expect(proxyAllows("POST", "/v1/sessions")).toBe(true);
    expect(proxyKeepsCookie("/v1/establishments/x/orders")).toBe(false);
    expect(proxyKeepsCookie("/v1/tabletx")).toBe(false);
  });
  it("allows the installation console (companies, users, roles) without cookies", () => {
    const id = "11111111-1111-1111-1111-111111111111";
    for (const [method, path] of [
      ["POST", "/v1/companies"], ["PUT", `/v1/companies/${id}`],
      ["POST", "/v1/establishments"], ["PUT", `/v1/establishments/${id}`],
      ["POST", "/v1/economic-groups"], ["PUT", `/v1/economic-groups/${id}`],
      ["POST", "/v1/users"], ["POST", "/v1/users/invite"], ["PUT", `/v1/users/${id}`],
      ["DELETE", `/v1/users/${id}`], ["PUT", `/v1/users/${id}/password`],
      ["POST", `/v1/users/${id}/pin`], ["PUT", `/v1/users/${id}/pin`],
      ["DELETE", `/v1/users/${id}/pin`],
      ["POST", "/v1/roles"], ["PUT", `/v1/roles/${id}`],
      ["POST", "/v1/role-bindings"], ["DELETE", `/v1/role-bindings/${id}`],
    ] as const) {
      expect(proxyAllows(method, path), `${method} ${path}`).toBe(true);
      expect(proxyKeepsCookie(path), `${method} ${path}`).toBe(false);
    }
    expect(proxyAllows("POST", "/v1/users/not-a-uuid")).toBe(false);
    expect(proxyAllows("POST", "/v1/users/../roles")).toBe(false);
    expect(proxyAllows("POST", "/v1/roles/%2e%2e/users")).toBe(false);
    expect(proxyAllows("DELETE", "/v1/companies")).toBe(false);
    expect(proxyAllows("POST", "/v1/permissions")).toBe(false);
  });
  it("allows only the operational write prefixes without cookies", () => {
    const est = "/v1/establishments/11111111-1111-1111-1111-111111111111";
    for (const path of [`${est}/orders`, `${est}/orders/22222222-2222-2222-2222-222222222222/items`,
      `${est}/cash-sessions`, `${est}/service-requests/33333333-3333-3333-3333-333333333333/resolve`,
      `${est}/production/items/44444444-4444-4444-4444-444444444444/start`]) {
      expect(proxyAllows("POST", path)).toBe(true);
      expect(proxyAllowsWrite(path)).toBe(true);
      expect(proxyKeepsCookie(path)).toBe(false);
    }
    expect(proxyAllows("POST", `${est}/products`)).toBe(false);
    expect(proxyAllows("PUT", `${est}/orders`)).toBe(false);
    expect(proxyAllows("POST", "/v1/establishments/x/orders")).toBe(false);
    expect(proxyAllows("POST", `${est}/orders-archive`)).toBe(false);
    expect(proxyAllows("POST", `${est}/orders/../companies`)).toBe(false);
    expect(proxyAllows("POST", `${est}/orders/%2e%2e/companies`)).toBe(false);
    expect(proxyAllows("DELETE", `${est}/orders/1`)).toBe(false);
  });
});
