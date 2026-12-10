// Fase D: fila de produção/KDS. O React só lê a projeção e envia transições explícitas com
// ETag/versão; nenhum valor financeiro ou dado pessoal faz parte do contrato do KDS.
import { ApiError } from "../../shared/api/client";
import type { FetchLike } from "../../shared/api/client";

export type ProductionStatus = "waiting" | "preparing" | "ready" | "delivered" | "cancelled";
export type DeliveryStatus = "pending" | "partial" | "delivered";
export type ProductionChild = { description: string; kind: string; note: string | null; quantity: number };
export type ProductionItem = {
  id: string; order_id: string; order_item_id: string; order_number: number;
  channel: "salon" | "counter" | "pickup" | "delivery"; table_identification: string | null;
  call_number: string | null; tab_name?: string | null; order_status: string; paid: boolean; product_id: string; description: string;
  note: string | null; origin: string; quantity: number; delivered_quantity: number; delivery_status: DeliveryStatus;
  status: ProductionStatus; sector_id: string | null; sector_name: string | null; sector_missing: boolean;
  direct_delivery: boolean; attention_minutes: number; critical_minutes: number;
  cancel_request_status: "none" | "pending" | "authorized" | "denied"; cancel_requested_by: string | null;
  cancel_requested_at: string | null; cancel_reason: string | null; cancel_authorized_by: string | null;
  cancel_authorized_at: string | null; cancel_denied_by: string | null; cancel_denied_at: string | null;
  cancel_denied_reason: string | null; commercial_resolution: "none" | "pending" | "cancelled" | "kept";
  commercial_resolved_by: string | null; commercial_resolved_at: string | null;
  commercial_resolution_reason: string | null;
  opened_at: string; sent_at: string | null; started_at: string | null;
  ready_at: string | null; delivered_at: string | null; cancelled_at: string | null; updated_at: string;
  version: number; children: ProductionChild[];
};
export type ProductionEvent = {
  id: string; order_id: string; order_item_id: string; production_item_id: string; sector_id: string | null;
  event_type: string; from_status: string | null; to_status: string | null; quantity: number;
  waste_quantity: number;
  actor_id: string | null; terminal: string | null; reason: string | null; occurred_at: string;
};
export type ProductionSector = {
  id: string; name: string; active: boolean; attention_minutes: number; critical_minutes: number;
};

const idPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const requireId = (id: string) => idPattern.test(id) ? id : (() => { throw new ApiError(400, "invalid_identifier"); })();

export function createProductionApi(fetchFn: FetchLike, baseUrl = "") {
  async function request<T>(method: string, path: string, token: string, body?: unknown, expected = 200,
    headers: Record<string, string> = {}): Promise<T> {
    let response: Response;
    try {
      response = await fetchFn(baseUrl + path, {
        method, headers: { Accept: "application/json", Authorization: `Bearer ${token}`,
          ...(body === undefined ? {} : { "Content-Type": "application/json" }), ...headers },
        body: body === undefined ? undefined : JSON.stringify(body),
        credentials: "omit", cache: "no-store", redirect: "error",
      });
    } catch { throw new ApiError(0, "offline"); }
    if (response.status !== expected) {
      let code = `http_${response.status}`;
      try { code = ((await response.json()) as { error?: string }).error ?? code; } catch { /* corpo não JSON */ }
      throw new ApiError(response.status, code);
    }
    if (expected === 204) return undefined as T;
    return await response.json() as T;
  }
  const base = (est: string) => `/v1/establishments/${requireId(est)}/production`;
  const itemPath = (est: string, id: string) => `${base(est)}/items/${requireId(id)}`;
  return {
    board: async (token: string, est: string, params: { sectorId?: string; status?: string; limit?: number } = {}) => {
      const query = new URLSearchParams();
      if (params.sectorId) query.set("sector_id", params.sectorId);
      if (params.status) query.set("status", params.status);
      if (params.limit) query.set("limit", String(params.limit));
      const suffix = query.toString() ? `?${query}` : "";
      return (await request<{ data: ProductionItem[] }>("GET", base(est) + "/board" + suffix, token)).data;
    },
    events: async (token: string, est: string, id: string) =>
      (await request<{ data: ProductionEvent[] }>("GET", itemPath(est, id) + "/events", token)).data,
    sectors: async (token: string, est: string) =>
      (await request<{ data: ProductionSector[] }>("GET",
        `/v1/establishments/${requireId(est)}/production-sectors?page_size=100&active=true`, token)).data,
    start: (token: string, est: string, id: string, version: number) =>
      request<ProductionItem>("POST", itemPath(est, id) + "/start", token, undefined, 200,
        { "If-Match": `"${version}"` }),
    ready: (token: string, est: string, id: string, version: number) =>
      request<ProductionItem>("POST", itemPath(est, id) + "/ready", token, undefined, 200,
        { "If-Match": `"${version}"` }),
    deliver: (token: string, est: string, id: string, version: number, quantity: number) =>
      request<ProductionItem>("POST", itemPath(est, id) + "/deliver", token, { quantity }, 200,
        { "If-Match": `"${version}"` }),
    requestCancel: (token: string, est: string, id: string, version: number, reason: string) =>
      request<ProductionItem>("POST", itemPath(est, id) + "/cancel-request", token, { reason }, 200,
        { "If-Match": `"${version}"` }),
    authorizeCancel: (token: string, est: string, id: string, version: number) =>
      request<ProductionItem>("POST", itemPath(est, id) + "/cancel-authorize", token, undefined, 200,
        { "If-Match": `"${version}"` }),
    denyCancel: (token: string, est: string, id: string, version: number, reason: string) =>
      request<ProductionItem>("POST", itemPath(est, id) + "/cancel-deny", token, { reason }, 200,
        { "If-Match": `"${version}"` }),
  };
}

export type ProductionApi = ReturnType<typeof createProductionApi>;
