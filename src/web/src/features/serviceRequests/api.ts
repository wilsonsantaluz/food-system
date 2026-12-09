// Fase E: chamados da mesa para a central do salão. A API já garante a transição e a
// concorrência; o cliente apenas apresenta e envia a ação autorizada.
import { ApiError } from "../../shared/api/client";
import type { FetchLike } from "../../shared/api/client";

export type ServiceRequest = {
  id: string; kind: "waiter" | "bill" | "help"; status: "pending" | "acknowledged" | "resolved" | "cancelled";
  table_id: string; table_identification: string; room_name: string; terminal_name: string;
  attendance_id: string | null; order_number: number | null; tab_name?: string | null; created_at: string;
  acknowledged_at: string | null; acknowledged_by_name: string | null;
  resolved_at: string | null; resolved_by_name: string | null; cancelled_at: string | null; version: number;
};

const idPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const requireId = (id: string) => idPattern.test(id) ? id : (() => { throw new ApiError(400, "invalid_identifier"); })();

export function createServiceRequestsApi(fetchFn: FetchLike, baseUrl = "") {
  async function request<T>(method: string, path: string, token: string, expected = 200): Promise<T> {
    let response: Response;
    try {
      response = await fetchFn(baseUrl + path, {
        method, headers: { Accept: "application/json", Authorization: `Bearer ${token}` },
        credentials: "omit", cache: "no-store", redirect: "error",
      });
    } catch { throw new ApiError(0, "offline"); }
    if (response.status !== expected) {
      let code = `http_${response.status}`;
      try { code = ((await response.json()) as { error?: string }).error ?? code; } catch { /* corpo não JSON */ }
      throw new ApiError(response.status, code);
    }
    return await response.json() as T;
  }
  const base = (est: string) => `/v1/establishments/${requireId(est)}/service-requests`;
  return {
    list: async (token: string, est: string, openOnly = true) =>
      (await request<{ data: ServiceRequest[] }>("GET", `${base(est)}?status=${openOnly ? "open" : "all"}`, token)).data,
    acknowledge: (token: string, est: string, id: string) =>
      request<ServiceRequest>("POST", `${base(est)}/${requireId(id)}/acknowledge`, token),
    resolve: (token: string, est: string, id: string) =>
      request<ServiceRequest>("POST", `${base(est)}/${requireId(id)}/resolve`, token),
  };
}

export type ServiceRequestsApi = ReturnType<typeof createServiceRequestsApi>;
