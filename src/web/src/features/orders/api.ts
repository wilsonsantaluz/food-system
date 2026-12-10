// Contratos operacionais usados pelo PDV. Nenhum cálculo financeiro é feito aqui: os valores
// exibidos vêm da API em centavos inteiros e as mutações devolvem a comanda recalculada.
import { ApiError } from "../../shared/api/client";
import type { FetchLike } from "../../shared/api/client";

export type OrderStatus = "open" | "closing" | "paid" | "cancelled";
export type OrderChannel = "salon" | "counter" | "pickup" | "delivery";
export type ItemStatus = "pending" | "sent" | "cancelled";

export type OrderItem = {
  id: string; line: number; product_id: string | null; parent_item_id: string | null;
  kind: "product" | "addon" | "included"; option_id: string | null; code: string; description: string;
  unit_code: string; quantity: number; paid_quantity: number; unit_price_cents: number; total_cents: number;
  note: string | null; status: ItemStatus; service_fee_exempt: boolean; sent_at: string | null;
  cancel_reason: string | null; created_at: string; origin: "staff" | "tablet";
};

export type OrderPaymentItem = { item_id: string; quantity: number };
export type OrderPayment = {
  id: string; payment_method_id: string; method_code: string; method_description: string; fiscal_code: string;
  amount_cents: number; change_cents: number; reference: string | null; note: string | null;
  cash_session_id: string | null; customer_id: string | null; items: OrderPaymentItem[]; status: string;
  created_at: string;
};

export type OrderFiscal = { document_id: string; status: string; series: number; number: number; access_key: string | null };

export type Order = {
  id: string; number: number; business_date: string; channel: OrderChannel; table_id: string | null;
  table_identification: string | null; status: OrderStatus; people: number | null; customer_document: string | null;
  opened_at: string; closed_at: string | null; paid_at: string | null; subtotal_cents: number;
  service_fee_bps: number; service_fee_cents: number; discount_cents: number; discount_reason: string | null;
  total_cents: number; paid_cents: number; change_cents: number; balance_cents: number;
  cancel_reason: string | null; version: number; customer_id: string | null; customer_name: string | null;
  customer_phone: string | null; delivery_address: unknown; delivery_zone_id: string | null;
  delivery_zone_description: string | null; delivery_fee_cents: number; estimated_minutes: number | null;
  scheduled_for: string | null; courier_id: string | null; attendant_id: string | null; note: string | null;
  stage: string | null; call_number: string | null; finish_on_payment: boolean; tab_name?: string | null;
  tab_card_id?: string | null;
  commercial_pending_count: number;
  items: OrderItem[]; payments: OrderPayment[]; fiscal: OrderFiscal | null;
};

export type SalonTable = {
  table_id: string; identification: string; room_id: string; room_name: string;
  occupancy: "free" | "occupied"; order_id: string | null; order_number: number | null;
  order_status: OrderStatus | null; channel: OrderChannel | null; opened_at: string | null;
  opened_by_name: string | null; people: number | null; ready_count: number; preparing_count: number; tab_count?: number; table_pending_cents?: number;
  waiting_count: number; service_pending_count: number; bill_requested: boolean;
  commercial_pending_count: number; legacy_without_production: boolean;
};
export type SalonSummary = {
  free: number; occupied: number; ready: number; calls: number; bill_requests: number;
  commercial_pending: number;
};
export type SalonBoard = { data: SalonTable[]; summary: SalonSummary };
export type TimelineEntry = {
  id: string; type: string; order_item_id: string | null; item_description: string | null;
  sector_name: string | null; actor_id: string | null; actor_name: string | null;
  terminal: string | null; reason: string | null; occurred_at: string; to_status: string | null;
  quantity: number; amount_cents: number | null;
};

export type OrderPage = { data: Order[]; meta: { page: number; page_size: number; total: number } };
export type PaymentMethod = {
  id: string; code: string; description: string; fiscal_code: string; active: boolean;
  requires_reference: boolean; allows_change: boolean; on_account: boolean; position: number;
};
export type CustomerOption = {
  id: string; name: string; document: string | null; phone: string | null; active: boolean;
};

export type StaffOption = {
  id: string; product_id: string | null; description: string; additional_cents: number; included: boolean;
};
export type StaffOptionGroup = {
  id: string; question: string; pricing: string; min_answers: number; max_answers: number;
  min_quantity: number; max_quantity: number; options: StaffOption[];
};

export type OpenOrderInput = {
  channel: OrderChannel; table_id?: string; people?: number; customer_id?: string; address_id?: string;
  delivery_zone_id?: string; scheduled_for?: string; courier_id?: string; attendant_id?: string;
  note?: string; finish_on_payment?: boolean; call_number?: string;
  /** Código do cartão-comanda: abre a comanda do cartão (ou retoma a que já está aberta). */
  tab_code?: string;
};

export type AddOrderItemInput = {
  product_id: string; quantity: number; note?: string; size_id?: string;
  options?: { option_id: string; quantity?: number }[];
};

export type PaymentInput = {
  payment_method_id: string; amount_cents: number; reference?: string; note?: string;
  customer_id?: string; idempotency_key: string; items?: OrderPaymentItem[];
};

export type CloseOrderInput = {
  service_fee?: boolean; discount_cents?: number; discount_reason?: string; customer_document?: string;
};

export type SplitResult = {
  total_cents: number; balance_cents: number; parts: number; total_parts: number[];
  balance_parts: number[]; items: { item_id: string; quantity: number; amount_cents: number }[];
  items_cents: number; suggested_cents: number;
};

const idPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const requireId = (id: string) => idPattern.test(id) ? id : (() => { throw new ApiError(400, "invalid_identifier"); })();
const versionHeader = (version: number) => `"${version}"`;

export function createOrdersApi(fetchFn: FetchLike, baseUrl = "") {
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

  const orders = (est: string) => `/v1/establishments/${requireId(est)}/orders`;
  const order = (est: string, id: string) => `${orders(est)}/${requireId(id)}`;

  return {
    async list(token: string, est: string, params: { status?: string; channel?: OrderChannel; tableId?: string;
      limit?: number } = {}): Promise<OrderPage> {
      const query = new URLSearchParams();
      if (params.status) query.set("status", params.status);
      if (params.channel) query.set("channel", params.channel);
      if (params.tableId) query.set("table_id", requireId(params.tableId));
      if (params.limit) query.set("limit", String(params.limit));
      const suffix = query.toString() ? `?${query}` : "";
      return request<OrderPage>("GET", orders(est) + suffix, token);
    },
    read: (token: string, est: string, id: string) => request<Order>("GET", order(est, id), token),
    open: (token: string, est: string, input: OpenOrderInput) =>
      request<Order>("POST", orders(est), token, input, 201),
    addItem: (token: string, est: string, id: string, input: AddOrderItemInput) =>
      request<Order>("POST", order(est, id) + "/items", token, input, 201),
    cancelItem: (token: string, est: string, id: string, itemId: string, reason: string) =>
      request<Order>("POST", `${order(est, id)}/items/${requireId(itemId)}/cancel`, token, { reason }),
    changeItemQuantity: (token: string, est: string, id: string, itemId: string, quantity: number,
      version: number) =>
      request<Order>("POST", `${order(est, id)}/items/${requireId(itemId)}/quantity`, token, { quantity }, 200,
        { "If-Match": versionHeader(version) }),
    send: (token: string, est: string, id: string) =>
      request<Order>("POST", order(est, id) + "/send", token),
    close: (token: string, est: string, id: string, input: CloseOrderInput, version: number) =>
      request<Order>("POST", order(est, id) + "/close", token, input, 200,
        { "If-Match": versionHeader(version) }),
    reopen: (token: string, est: string, id: string, version: number) =>
      request<Order>("POST", order(est, id) + "/reopen", token, undefined, 200,
        { "If-Match": versionHeader(version) }),
    pay: (token: string, est: string, id: string, input: PaymentInput) =>
      request<Order>("POST", order(est, id) + "/payments", token, input),
    cancel: (token: string, est: string, id: string, reason: string, version: number) =>
      request<Order>("POST", order(est, id) + "/cancel", token, { reason }, 200,
        { "If-Match": versionHeader(version) }),
    /** Traz a comanda sourceId para a comanda id (destino); a origem é encerrada sem cobrança. */
    merge: (token: string, est: string, id: string, version: number, sourceId: string, sourceVersion: number,
      reason: string) =>
      request<Order>("POST", order(est, id) + "/merge", token,
        { source_order_id: requireId(sourceId), source_version: sourceVersion, reason }, 200,
        { "If-Match": versionHeader(version) }),
    /** Move itens principais da comanda id (origem) para outra; devolve as duas já recalculadas. */
    moveItems: (token: string, est: string, id: string, version: number, toId: string, toVersion: number,
      itemIds: string[], reason: string) =>
      request<{ source: Order; target: Order }>("POST", order(est, id) + "/move-items", token,
        { to_order_id: requireId(toId), to_version: toVersion, item_ids: itemIds.map(requireId), reason }, 200,
        { "If-Match": versionHeader(version) }),
    split: (token: string, est: string, id: string, parts: number) =>
      request<SplitResult>("POST", order(est, id) + "/split", token, { parts }),
    salonBoard: (token: string, est: string, roomId?: string) =>
      request<SalonBoard>("GET", `/v1/establishments/${requireId(est)}/salon/board` +
        (roomId ? `?room_id=${requireId(roomId)}` : ""), token),
    timeline: async (token: string, est: string, id: string, includeFinancial: boolean) =>
      (await request<{ data: TimelineEntry[] }>("GET", order(est, id) + "/timeline" +
        (includeFinancial ? "?include_financial=1" : ""), token)).data,
    resolveProductionPending: (token: string, est: string, id: string, productionItemId: string,
      decision: "cancel" | "keep_charge", reason: string, version: number) =>
      request<Order>("POST", `${order(est, id)}/production-pending/${requireId(productionItemId)}/resolve`,
        token, { decision, reason }, 200, { "If-Match": versionHeader(version) }),
    options: async (token: string, est: string, productId: string): Promise<StaffOptionGroup[]> =>
      (await request<{ data: StaffOptionGroup[] }>("GET",
        `/v1/establishments/${requireId(est)}/order-options/${requireId(productId)}`, token)).data,
    paymentMethods: async (token: string, companyId: string): Promise<PaymentMethod[]> =>
      (await request<{ data: PaymentMethod[] }>("GET",
        `/v1/companies/${requireId(companyId)}/payment-methods?page_size=100&active=true`, token)).data,
    customers: async (token: string, companyId: string, search: string): Promise<CustomerOption[]> => {
      const query = new URLSearchParams({ q: search.trim(), page_size: "20" });
      return (await request<{ data: CustomerOption[] }>("GET",
        `/v1/companies/${requireId(companyId)}/customers?${query}`, token)).data;
    },
  };
}

export type OrdersApi = ReturnType<typeof createOrdersApi>;
