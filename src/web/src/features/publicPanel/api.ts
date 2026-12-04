// Fase F: painel e rastreamento públicos. O cookie HttpOnly é a credencial; nenhum token
// é guardado em localStorage. O token de rastreamento viaja no fragmento e é trocado por cookie.
import { ApiError } from "../../shared/api/client";
import type { FetchLike } from "../../shared/api/client";

export type PanelMode = "pickup" | "tracking";
export type PublicOrderStatus = "received" | "preparing" | "ready" | "delivered" | "cancelled";
export type PanelSettings = {
  display_name: string; mode: PanelMode; theme: "light" | "dark";
  show_counter: boolean; show_pickup: boolean; show_delivery: boolean;
  refresh_seconds: number; highlight_seconds: number; remain_seconds: number;
  credential_days: number; tracking_after_hours: number; tracking_absolute_hours: number;
  audio_enabled: boolean; institutional_message: string | null; version: number;
};
export type PublicOrder = {
  public_code: string; label: string; channel: "counter" | "pickup" | "delivery";
  status: PublicOrderStatus; status_text: string; updated_at: string; ready_at: string | null;
  delivered_at: string | null; highlight: boolean; total_items: number; ready_items: number;
  delivered_items: number;
};
export type PanelSnapshot = {
  display_name: string; company_name: string; establishment_name: string; has_logo: boolean;
  generated_at: string; settings: PanelSettings; orders: PublicOrder[];
};
export type PublicTrackingEvent = { type: string; label: string; occurred_at: string };
export type TrackingSnapshot = {
  public_code: string; label: string; status: PublicOrderStatus; status_text: string;
  message: string; updated_at: string; delivered_at: string | null; events: PublicTrackingEvent[];
};
export type IssuedTracking = { token: string; expires_at: string; path: string };
export type PrintedTracking = {
  job: { id: string; kind: string; status: string; content: string; order_number: number };
  tracking: IssuedTracking;
};

const idPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const requireId = (id: string) => idPattern.test(id) ? id : (() => { throw new ApiError(400, "invalid_identifier"); })();

export function createPublicPanelApi(fetchFn: FetchLike, baseUrl = "") {
  async function request<T>(method: string, path: string, body?: unknown, expected = 200,
    headers: Record<string, string> = {}): Promise<T> {
    let response: Response;
    try {
      response = await fetchFn(baseUrl + path, {
        method,
        headers: { Accept: "application/json", ...(body === undefined ? {} : { "Content-Type": "application/json" }),
          ...headers },
        body: body === undefined ? undefined : JSON.stringify(body),
        credentials: "same-origin", cache: "no-store", redirect: "error",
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
  const publicHeaders = { "X-RhemAlice-Panel": "1" };
  return {
    pair: (code: string, platform: string, model: string) =>
      request<PanelSnapshot>("POST", "/v1/public/panel/pairing", { code, platform, model }, 201, publicHeaders),
    panel: () => request<PanelSnapshot>("GET", "/v1/public/panel"),
    panelLogoUrl: () => "/v1/public/panel/logo",
    trackingSession: (token: string) =>
      request<TrackingSnapshot>("POST", "/v1/public/tracking/session", { token }, 200, publicHeaders),
    tracking: () => request<TrackingSnapshot>("GET", "/v1/public/tracking"),
    trackingLogoUrl: () => "/v1/public/tracking/logo",
    endTracking: () => request<void>("DELETE", "/v1/public/tracking/session", undefined, 204),
    settings: (token: string, est: string) =>
      request<PanelSettings>("GET", `/v1/establishments/${requireId(est)}/public-panel/settings`,
        undefined, 200, { Authorization: `Bearer ${token}` }),
    saveSettings: (token: string, est: string, settings: PanelSettings) =>
      request<PanelSettings>("PUT", `/v1/establishments/${requireId(est)}/public-panel/settings`,
        settings, 200, { Authorization: `Bearer ${token}`, "If-Match": `"${settings.version}"` }),
    issueTracking: (token: string, est: string, orderId: string) =>
      request<IssuedTracking>("POST", `/v1/establishments/${requireId(est)}/orders/${requireId(orderId)}/tracking-token`,
        undefined, 201, { Authorization: `Bearer ${token}` }),
    revokeTracking: (token: string, est: string, orderId: string) =>
      request<void>("DELETE", `/v1/establishments/${requireId(est)}/orders/${requireId(orderId)}/tracking-token`,
        undefined, 204, { Authorization: `Bearer ${token}` }),
    /** Comprovante não fiscal (balcão/retirada): emite novo token e enfileira o papel com QR. */
    printTrackingReceipt: (token: string, est: string, orderId: string, baseUrl: string) =>
      request<PrintedTracking>("POST",
        `/v1/establishments/${requireId(est)}/orders/${requireId(orderId)}/tracking-receipt`,
        { base_url: baseUrl }, 201, { Authorization: `Bearer ${token}` }),
  };
}

export type PublicPanelApi = ReturnType<typeof createPublicPanelApi>;
