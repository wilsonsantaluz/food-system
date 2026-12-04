// Caixa do operador (CX-01..04) sobre os endpoints existentes. O caixa é o mesmo do Desktop:
// não há sessão paralela para o Web. Valores em centavos inteiros.
import { ApiError } from "../../shared/api/client";
import type { FetchLike } from "../../shared/api/client";

export type CashMovement = {
  id: string; kind: string; payment_method_id: string | null; method_code: string | null;
  method_description: string | null; amount_cents: number; reason: string | null; order_id: string | null;
  order_number: number | null; order_channel: string | null; table_identification: string | null;
  payment_id: string | null; customer_id: string | null; created_by: string; created_at: string;
};
export type CashTotal = {
  payment_method_id: string; method_code: string; method_description: string; expected_cents: number;
  counted_cents: number | null; difference_cents: number | null;
};
export type CashSession = {
  id: string; operator_id: string; operator_name: string | null; business_date: string;
  status: "open" | "closed"; opened_at: string; opening_cents: number; opening_note: string | null;
  closed_at: string | null; closed_by: string | null; closing_note: string | null;
  counted_cents: number | null; expected_cents: number; difference_cents: number | null; version: number;
  movements: CashMovement[]; totals: CashTotal[];
};

const idPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const requireId = (id: string) => idPattern.test(id) ? id : (() => { throw new ApiError(400, "invalid_identifier"); })();

export function createCashApi(fetchFn: FetchLike, baseUrl = "") {
  async function request<T>(method: string, path: string, token: string, body?: unknown,
    expected = 200, headers: Record<string, string> = {}): Promise<T> {
    let response: Response;
    try {
      response = await fetchFn(baseUrl + path, {
        method,
        headers: { Accept: "application/json", Authorization: `Bearer ${token}`,
          ...(body === undefined ? {} : { "Content-Type": "application/json" }), ...headers },
        body: body === undefined ? undefined : JSON.stringify(body),
        credentials: "omit", cache: "no-store", redirect: "error",
      });
    } catch {
      throw new ApiError(0, "offline");
    }
    if (response.status !== expected) {
      let code = `http_${response.status}`;
      try { code = ((await response.json()) as { error?: string }).error ?? code; } catch { /* corpo não JSON */ }
      throw new ApiError(response.status, code);
    }
    if (expected === 204) return undefined as T;
    return await response.json() as T;
  }

  const base = (est: string) => `/v1/establishments/${requireId(est)}/cash-sessions`;
  return {
    current: async (token: string, est: string): Promise<CashSession | null> => {
      try {
        return await request<CashSession>("GET", base(est) + "/current", token);
      } catch (error) {
        if (error instanceof ApiError && (error.status === 404 || error.code === "not_found")) return null;
        throw error;
      }
    },
    open: (token: string, est: string, openingCents: number, note?: string) =>
      request<CashSession>("POST", base(est), token, { opening_cents: openingCents, note }, 201),
    movement: (token: string, est: string, id: string, kind: "supply" | "withdrawal",
      amountCents: number, reason: string) =>
      request<CashSession>("POST", `${base(est)}/${requireId(id)}/movements`, token,
        { kind, amount_cents: amountCents, reason }, 201),
    close: (token: string, est: string, id: string, version: number,
      counted: { payment_method_id: string; amount_cents: number }[], note?: string) =>
      request<CashSession>("POST", `${base(est)}/${requireId(id)}/close`, token,
        { counted, note }, 200, { "If-Match": `"${version}"` }),
  };
}

export type CashApi = ReturnType<typeof createCashApi>;
