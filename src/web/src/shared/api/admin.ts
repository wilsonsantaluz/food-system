// Cliente administrativo autenticado (console React). O token continua só em memória.
// As regras de negócio são do servidor: aqui só montamos a chamada, o tenant vem da URL
// autenticada e nunca do corpo. Escopo (empresa/filial) é decidido pelo contexto da sessão.
import { ApiError } from "./client";
import type { FetchLike } from "./client";

export type ResourceScope = "company" | "establishment";

export type ResourceRow = {
  id: string;
  active?: boolean;
  version?: number;
  created_at?: string;
  updated_at?: string;
  [field: string]: unknown;
};

export type Page<T> = { data: T[]; meta: { page: number; page_size: number; total: number } };

export type ListQuery = {
  page?: number;
  pageSize?: number;
  search?: string;
  active?: boolean | "all";
  sort?: string;
  filters?: Record<string, string | undefined>;
};

export type ResourceInput = Record<string, unknown>;

export type StockBalance = {
  product_id: string;
  product_code: string;
  product_description: string;
  warehouse_id: string;
  warehouse_name: string;
  quantity_milli: number;
  reserved_milli: number;
  available_milli: number;
  cost_cents: number;
  has_policy: boolean;
  minimum_milli: number;
  below_minimum: boolean;
  version: number;
  updated_at: string;
};

/** Indicadores agregados do estoque da filial (ST09). */
export type StockIndicators = {
  products_tracked: number;
  below_minimum: number;
  out_of_stock: number;
  total_value_cents: number;
  reconciliation_mismatches: number;
};

export type StockMovement = {
  id: string;
  warehouse_id: string;
  warehouse_name: string | null;
  product_id: string;
  product_code: string | null;
  product_description: string | null;
  kind: string;
  quantity_milli: number;
  unit_cost_cents: number;
  balance_after_milli: number;
  reason: string | null;
  origin_type: string | null;
  origin_id: string | null;
  actor_id: string | null;
  actor_name: string | null;
  reverses_movement_id: string | null;
  occurred_at: string;
};

export type StockReceiptLineInput = {
  product_id: string;
  unit_id: string;
  quantity_milli: number;
  unit_cost_cents: number;
};

export type StockReceipt = {
  id: string;
  warehouse_id: string;
  supplier_name: string | null;
  document: string | null;
  nfe_key?: string | null;
  total_cents: number;
  confirmed_at: string | null;
  lines: Array<StockReceiptLineInput & {
    factor_milli: number; base_quantity_milli: number; base_cost_cents: number; movement_id: string | null;
  }>;
};

export type StockTransferInput = { product_id: string; quantity_milli: number };

export type StockTransfer = {
  id: string;
  from_warehouse_id: string;
  to_warehouse_id: string;
  reason: string | null;
  occurred_at: string;
  lines: Array<{ product_id: string; quantity_milli: number; movement_out_id: string | null; movement_in_id: string | null }>;
};

export type StockCountLine = {
  product_id: string;
  product_code: string | null;
  product_description: string | null;
  balance_milli: number;
  counted_milli: number;
  difference_milli: number;
  movement_id: string | null;
};

export type StockCount = {
  id: string;
  warehouse_id: string;
  notes: string | null;
  confirmed_at: string | null;
  lines: StockCountLine[];
};

export type StockCountLineInput = { product_id: string; counted_milli: number };

export type StockProductionLine = {
  component_product_id: string;
  component_code: string | null;
  component_description: string | null;
  quantity_milli: number;
  unit_cost_cents: number;
  movement_out_id: string | null;
};

export type StockProduction = {
  id: string;
  warehouse_id: string;
  product_id: string;
  product_code: string | null;
  product_description: string | null;
  quantity_milli: number;
  unit_cost_cents: number;
  notes: string | null;
  produced_at: string;
  lines: StockProductionLine[];
};

export type StockExplosionLine = { product_id: string; quantity_milli: number };

export type OrganizationKind = "companies" | "establishments" | "economic-groups";

export type OrganizationRow = {
  id: string;
  name: string;
  active: boolean;
  version: number;
  economic_group_id?: string | null;
  company_id?: string | null;
  cnpj?: string | null;
  created_at?: string;
  updated_at?: string;
};

export type UserRow = {
  id: string;
  login: string;
  display_name: string;
  email: string | null;
  active: boolean;
  has_pin: boolean;
  version: number;
};

export type RoleRow = {
  id: string;
  name: string;
  scope_kind: string;
  company_id: string | null;
  active: boolean;
  protected: boolean;
  version: number;
  permissions: string[];
};

export type RoleBinding = {
  id: string;
  user_id: string;
  role_id: string;
  role_name: string;
  scope_kind: string;
  company_id: string | null;
  establishment_id: string | null;
};

export type PermissionCode = { code: string; scope_kind: string };

export type ProductImage = {
  id: string;
  media_type: string;
  created_at?: string;
  product_id?: string;
  byte_size?: number;
  width?: number;
  height?: number;
  sha256?: string;
  position?: number;
};

/** Configuração fiscal da filial (GET /fiscal-settings). Segredos nunca voltam na resposta. */
export type FiscalSettings = {
  establishment_id: string;
  company_id: string;
  legal_name: string;
  trade_name: string;
  state_registration: string;
  municipal_registration: string;
  tax_regime: number | null;
  zip_code: string;
  street: string;
  street_number: string;
  complement: string;
  district: string;
  city: string;
  city_code: string;
  state: string;
  phone: string;
  environment: "production" | "homologation";
  nfce_enabled: boolean;
  nfce_series: number;
  nfce_next_number: number;
  csc_id: string;
  csc_configured: boolean;
  certificate: { subject: string; document: string; expires_at: string } | null;
  version: number;
  created_at: string;
  updated_at: string;
};

/** PUT substitui a configuração inteira; cscToken ausente mantém, null remove, texto troca. */
export type FiscalSettingsInput = {
  legalName: string;
  tradeName: string;
  stateRegistration: string;
  municipalRegistration: string;
  taxRegime: number | null;
  zipCode: string;
  street: string;
  streetNumber: string;
  complement: string;
  district: string;
  city: string;
  cityCode: string;
  state: string;
  phone: string;
  environment: "production" | "homologation";
  nfceEnabled: boolean;
  nfceSeries: number;
  nfceNextNumber: number;
  cscId: string;
  cscToken?: string | null;
};

export type SmtpSettings = {
  enabled: boolean;
  host: string;
  port: number;
  security: string;
  username: string;
  has_password: boolean;
  from_name: string;
  from_email: string;
  notify_email: string;
};

/** password vazio mantém a senha atual; a senha nunca é devolvida pela API. */
export type SmtpSettingsInput = {
  enabled: boolean;
  host: string;
  port: number;
  security: string;
  username: string;
  password?: string;
  fromName: string;
  fromEmail: string;
  notifyEmail: string;
};

export type BackupSettings = {
  enabled: boolean;
  directory: string;
  frequency: string;
  time: string;
  weekday: number;
  retention: number;
  notify_on_failure: boolean;
};

export type BackupHistoryEntry = {
  trigger: string;
  status: string;
  started_at: string;
  finished_at: string | null;
  folder: string;
  size_bytes: number;
  message: string;
};

export type BackupState = {
  settings: BackupSettings;
  running: boolean;
  restore_running: boolean;
  restore: { status: string; message: string; folder: string; updated_at: string | null };
  default_directory: string;
  history: BackupHistoryEntry[];
};

/** O diretório é exibido somente para leitura na tela e volta inalterado na gravação. */
export type BackupSettingsInput = {
  enabled: boolean;
  directory: string;
  frequency: string;
  time: string;
  weekday: number;
  retention: number;
  notifyOnFailure: boolean;
};

/** Painel público (TV): PUT substitui todos os campos e exige o version da leitura. */
export type PublicPanelSettings = {
  display_name: string;
  mode: "pickup" | "tracking";
  theme: "light" | "dark";
  show_counter: boolean;
  show_pickup: boolean;
  show_delivery: boolean;
  refresh_seconds: number;
  highlight_seconds: number;
  remain_seconds: number;
  credential_days: number;
  tracking_after_hours: number;
  tracking_absolute_hours: number;
  audio_enabled: boolean;
  institutional_message: string | null;
  version: number;
};

export type PublicPanelSettingsInput = {
  displayName: string;
  mode: "pickup" | "tracking";
  theme: "light" | "dark";
  showCounter: boolean;
  showPickup: boolean;
  showDelivery: boolean;
  refreshSeconds: number;
  highlightSeconds: number;
  remainSeconds: number;
  credentialDays: number;
  trackingAfterHours: number;
  trackingAbsoluteHours: number;
  audioEnabled: boolean;
  institutionalMessage: string;
};

// ---------------------------------------------------------------------------
// Gestão: relatório de vendas, caixa e documentos fiscais (somente leitura,
// exceto o cancelamento de NFC-e que exige fiscal.cancel).
// ---------------------------------------------------------------------------

export type SalesChannelTotal = { channel: string; orders: number; total_cents: number };

export type SalesPaymentTotal = {
  payment_method_id: string; name: string; count: number; total_cents: number;
};

export type SalesProductTotal = {
  product_id: string; product_code: string; product_description: string;
  quantity_milli: number; total_cents: number;
};

export type SalesDailyTotal = {
  business_date: string; orders: number; total_cents: number;
};

export type SalesCategoryTotal = {
  category_id: string; category_name: string; quantity_milli: number; total_cents: number;
};

/** Relatório agregado de vendas (GET .../reports/sales). Sem datas, últimos 30 dias. */
export type StaffPersonTotal = {
  user_id: string; user_name: string; staff_role_name: string; orders: number;
  base_cents: number; commission_bps: number; commission_cents: number;
};
export type StaffOrderLine = {
  business_date: string; order_number: number; table_name: string; user_name: string;
  base_cents: number; commission_cents: number;
};
export type StaffReport = {
  from: string; to: string; orders_count: number; base_cents: number; commission_cents: number;
  people: StaffPersonTotal[]; orders: StaffOrderLine[];
};

export type SalesReport = {
  from: string;
  to: string;
  orders_count: number;
  items_count: number;
  gross_cents: number;
  paid_cents: number;
  open_cents: number;
  average_ticket_cents: number;
  by_channel: SalesChannelTotal[];
  by_payment: SalesPaymentTotal[];
  top_products: SalesProductTotal[];
  // Dias sem venda ficam fora da série; o painel completa o eixo com zero.
  daily: SalesDailyTotal[];
  // Faturamento dos itens pela categoria atual do produto no catálogo.
  by_category: SalesCategoryTotal[];
};

export type CashSessionMovement = {
  id: string;
  kind: string;
  payment_method_id: string;
  method_code: string;
  method_description: string;
  amount_cents: number;
  reason: string | null;
  order_id: string | null;
  order_number: number | null;
  order_channel: string | null;
  table_identification: string | null;
  payment_id: string | null;
  customer_id: string | null;
  created_by: string;
  created_at: string;
};

export type CashSessionTotal = {
  payment_method_id: string;
  method_code: string;
  method_description: string;
  expected_cents: number;
  counted_cents: number | null;
  difference_cents: number | null;
};

/** Sessão de caixa do operador. Contado e diferença só existem após o fechamento. */
export type CashSession = {
  id: string;
  operator_id: string;
  operator_name: string | null;
  business_date: string;
  status: string;
  opened_at: string;
  opening_cents: number;
  opening_note: string | null;
  closed_at: string | null;
  closed_by: string | null;
  closing_note: string | null;
  counted_cents: number | null;
  expected_cents: number;
  difference_cents: number | null;
  version: number;
  movements: CashSessionMovement[];
  totals: CashSessionTotal[];
};

export type FiscalDocument = {
  id: string;
  order_id: string | null;
  order_number: number;
  model: number;
  series: number;
  number: number;
  environment: "production" | "homologation";
  emission_type: "normal" | "offline_contingency";
  status: string;
  access_key: string | null;
  issued_at: string | null;
  authorized_at: string | null;
  protocol: string | null;
  status_code: number | null;
  status_reason: string | null;
  total_cents: number;
  customer_document: string | null;
  qr_code: string | null;
  consult_url: string | null;
  contingency_at: string | null;
  contingency_reason: string | null;
  cancel_protocol: string | null;
  cancel_reason: string | null;
  cancelled_at: string | null;
  attempts: number;
  last_attempt_at: string | null;
  created_at: string;
  version: number;
};

/** Resposta de uma operação fiscal: o documento atualizado mais o evento da SEFAZ. */
export type FiscalEventResult = FiscalDocument & {
  event: { status_code: number; status_reason: string; protocol: string | null };
};

const idPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

function requireId(id: string, what = "identificador"): string {
  if (!idPattern.test(id)) throw new ApiError(400, `invalid_${what}`);
  return id;
}

function queryString(query: ListQuery): string {
  const params = new URLSearchParams();
  if (query.page) params.set("page", String(query.page));
  if (query.pageSize) params.set("page_size", String(query.pageSize));
  if (query.search?.trim()) params.set("q", query.search.trim());
  if (query.active === true) params.set("active", "true");
  if (query.active === false) params.set("active", "false");
  if (query.sort) params.set("sort", query.sort);
  for (const [key, value] of Object.entries(query.filters ?? {})) {
    if (value !== undefined && value !== "") params.set(key, value);
  }
  const text = params.toString();
  return text ? `?${text}` : "";
}

export type CustomerBalance = {
  customer_id: string; name: string; phone: string | null; active: boolean;
  credit_limit_cents: number; balance_cents: number; available_cents: number;
};
export type CustomerBalances = { total_balance_cents: number; data: CustomerBalance[] };
export type LedgerEntry = {
  id: string; kind: "debit" | "credit"; amount_cents: number; balance_cents: number;
  order_id: string | null; method_code: string | null; note: string | null; created_at: string;
};
export type CustomerAccount = Omit<CustomerBalance, "phone"> & { entries: LedgerEntry[] };
export type ReceiptMethod = {
  id: string; description: string; requires_reference: boolean; on_account: boolean;
};
export type CustomerReceiptInput = {
  payment_method_id: string; amount_cents: number; reference: string; note: string;
  idempotency_key: string;
};

export type SupportMessage = { created: string; from_support: number; author: string; body: string };
export type SupportTicket = {
  id: number; created: string; updated: string; status: "open" | "in_progress" | "resolved";
  title: string; establishment?: string; version?: string; messages: SupportMessage[];
};
export type SupportAttachment = { name: string; content: string };
export type SupportTicketInput = {
  title: string; description: string; contact: string; establishment: string; include_logs: boolean;
  attachments: SupportAttachment[];
};

export function createAdminApi(fetchFn: FetchLike, baseUrl = "") {
  async function call<T>(method: string, path: string, token: string, body?: unknown,
    expected: number | readonly number[] = 200, version?: number): Promise<T> {
    const accepted = typeof expected === "number" ? [expected] : expected;
    const headers: Record<string, string> = { Accept: "application/json" };
    if (token) headers.Authorization = `Bearer ${token}`;
    if (body !== undefined) headers["Content-Type"] = "application/json";
    // PUT/DELETE exigem If-Match: o servidor recusa se outra pessoa alterou o registro antes.
    if (version !== undefined) headers["If-Match"] = `"${version}"`;
    let response: Response;
    try {
      response = await fetchFn(baseUrl + path, {
        method, headers, body: body === undefined ? undefined : JSON.stringify(body),
        credentials: "omit", cache: "no-store", redirect: "error",
      });
    } catch {
      throw new ApiError(0, "offline");
    }
    if (!accepted.includes(response.status)) {
      let code = `http_${response.status}`;
      try { code = ((await response.json()) as { error?: string }).error ?? code; } catch { /* corpo não JSON */ }
      throw new ApiError(response.status, code);
    }
    return (response.status === 204 ? undefined : await response.json()) as T;
  }

  function base(scope: ResourceScope, ownerId: string): string {
    return scope === "company"
      ? `/v1/companies/${requireId(ownerId, "company")}`
      : `/v1/establishments/${requireId(ownerId, "establishment")}`;
  }

  function resource(scope: ResourceScope, ownerId: string, route: string): string {
    if (!/^[a-z0-9-]+$/.test(route)) throw new ApiError(400, "invalid_resource");
    return `${base(scope, ownerId)}/${route}`;
  }

  return {
    supportTickets(token: string): Promise<{ tickets: SupportTicket[] }> {
      return call("GET", "/v1/support/tickets", token);
    },
    openSupportTicket(token: string, input: SupportTicketInput): Promise<unknown> {
      return call("POST", "/v1/support/tickets", token, input, 201);
    },
    replySupportTicket(token: string, ticketId: number, body: string): Promise<unknown> {
      return call("POST", `/v1/support/tickets/${ticketId}/messages`, token, { body }, 201);
    },
    list<T = ResourceRow>(token: string, scope: ResourceScope, ownerId: string, route: string,
      query: ListQuery = {}): Promise<Page<T>> {
      return call<Page<T>>("GET", resource(scope, ownerId, route) + queryString(query), token);
    },
    read<T = ResourceRow>(token: string, scope: ResourceScope, ownerId: string, route: string,
      id: string): Promise<T> {
      return call<T>("GET", `${resource(scope, ownerId, route)}/${requireId(id)}`, token);
    },
    create<T = ResourceRow>(token: string, scope: ResourceScope, ownerId: string, route: string,
      input: ResourceInput): Promise<T> {
      return call<T>("POST", resource(scope, ownerId, route), token, input, 201);
    },
    update<T = ResourceRow>(token: string, scope: ResourceScope, ownerId: string, route: string,
      id: string, input: ResourceInput, version: number): Promise<T> {
      return call<T>("PUT", `${resource(scope, ownerId, route)}/${requireId(id)}`, token, input,
        200, version);
    },
    remove(token: string, scope: ResourceScope, ownerId: string, route: string, id: string,
      version: number): Promise<void> {
      return call<void>("DELETE", `${resource(scope, ownerId, route)}/${requireId(id)}`, token,
        undefined, 204, version);
    },
    /**
     * Lista de apoio para selects de referência (somente ativos). O servidor aceita
     * `page_size` de 1 a 100, então pagina em blocos de 100 até completar o total.
     */
    async lookup(token: string, scope: ResourceScope, ownerId: string, route: string): Promise<ResourceRow[]> {
      const rows: ResourceRow[] = [];
      for (let page = 1; page <= 10; page += 1) {
        const result = await call<Page<ResourceRow>>("GET",
          resource(scope, ownerId, route)
            + queryString({ page, pageSize: 100, active: true }), token);
        rows.push(...result.data);
        if (result.data.length === 0 || rows.length >= result.meta.total) break;
      }
      return rows;
    },

    balances(token: string, establishmentId: string, filters: {
      warehouseId?: string; search?: string; belowMinimum?: boolean; limit?: number;
    } = {}): Promise<StockBalance[]> {
      const params = new URLSearchParams();
      if (filters.warehouseId) params.set("warehouse_id", requireId(filters.warehouseId));
      if (filters.search?.trim()) params.set("search", filters.search.trim());
      if (filters.belowMinimum) params.set("below_minimum", "true");
      if (filters.limit) params.set("limit", String(filters.limit));
      const text = params.toString();
      return call<{ data: StockBalance[] }>("GET",
        `/v1/establishments/${requireId(establishmentId, "establishment")}/stock/balances${text ? `?${text}` : ""}`,
        token).then(result => result.data);
    },
    /** Indicadores do estoque; o depósito é opcional (sem ele, soma a filial inteira). */
    indicators(token: string, establishmentId: string,
      options: { warehouseId?: string } = {}): Promise<StockIndicators> {
      const params = new URLSearchParams();
      if (options.warehouseId) params.set("warehouse_id", requireId(options.warehouseId));
      const text = params.toString();
      return call<StockIndicators>("GET",
        `/v1/establishments/${requireId(establishmentId, "establishment")}/stock/indicators${text ? `?${text}` : ""}`,
        token);
    },
    movements(token: string, establishmentId: string, filters: {
      productId?: string; warehouseId?: string; kind?: string; limit?: number;
    } = {}): Promise<StockMovement[]> {
      const params = new URLSearchParams();
      if (filters.productId) params.set("product_id", requireId(filters.productId));
      if (filters.warehouseId) params.set("warehouse_id", requireId(filters.warehouseId));
      if (filters.kind) params.set("kind", filters.kind);
      if (filters.limit) params.set("limit", String(filters.limit));
      const text = params.toString();
      return call<{ data: StockMovement[] }>("GET",
        `/v1/establishments/${requireId(establishmentId, "establishment")}/stock/movements${text ? `?${text}` : ""}`,
        token).then(result => result.data);
    },
    customerBalances(token: string, companyId: string): Promise<CustomerBalances> {
      return call<CustomerBalances>("GET", `${base("company", companyId)}/customer-accounts`, token);
    },
    customerAccount(token: string, companyId: string, customerId: string): Promise<CustomerAccount> {
      return call<CustomerAccount>("GET",
        `${base("company", companyId)}/customers/${requireId(customerId)}/account?limit=200`, token);
    },
    receiptMethods(token: string, companyId: string): Promise<ReceiptMethod[]> {
      return call<{ data: ReceiptMethod[] }>("GET",
        `${base("company", companyId)}/payment-methods?page_size=100&active=true`, token)
        .then(result => result.data.filter(method => !method.on_account));
    },
    receiveFromCustomer(token: string, establishmentId: string, customerId: string,
      input: CustomerReceiptInput): Promise<CustomerAccount> {
      return call<CustomerAccount>("POST",
        `${base("establishment", establishmentId)}/customers/${requireId(customerId)}/receipts`,
        token, input, 201);
    },
    payables(token: string, establishmentId: string, filter: PayableFilter): Promise<PayableList> {
      const query = new URLSearchParams(
        Object.entries(filter).filter(([, value]) => value !== "")).toString();
      return call<PayableList>("GET",
        `${base("establishment", establishmentId)}/payables?${query}`, token);
    },
    payable(token: string, establishmentId: string, id: string): Promise<Payable> {
      return call<Payable>("GET",
        `${base("establishment", establishmentId)}/payables/${requireId(id)}`, token);
    },
    createPayable(token: string, establishmentId: string, input: PayableFields & {
      repetition: string; count?: number; idempotency_key: string;
    }): Promise<{ data: Payable[] }> {
      return call("POST", `${base("establishment", establishmentId)}/payables`, token, input, 201);
    },
    updatePayable(token: string, establishmentId: string, id: string, input: PayableFields,
      version: number): Promise<Payable> {
      return call<Payable>("PUT", `${base("establishment", establishmentId)}/payables/${requireId(id)}`,
        token, input, 200, version);
    },
    cancelPayable(token: string, establishmentId: string, id: string, reason: string): Promise<Payable> {
      return call<Payable>("POST",
        `${base("establishment", establishmentId)}/payables/${requireId(id)}/cancel`, token, { reason });
    },
    payPayable(token: string, establishmentId: string, id: string,
      input: PayablePaymentInput): Promise<Payable> {
      return call<Payable>("POST",
        `${base("establishment", establishmentId)}/payables/${requireId(id)}/payments`, token, input);
    },
    reversePayablePayment(token: string, establishmentId: string, id: string, paymentId: string,
      reason: string): Promise<Payable> {
      return call<Payable>("POST", `${base("establishment", establishmentId)}/payables/` +
        `${requireId(id)}/payments/${requireId(paymentId)}/reversal`, token, { reason });
    },
    receivables(token: string, establishmentId: string, filter: ReceivableFilter): Promise<ReceivableList> {
      const query = new URLSearchParams(
        Object.entries(filter).filter(([, value]) => value !== "")).toString();
      return call<ReceivableList>("GET",
        `${base("establishment", establishmentId)}/receivables?${query}`, token);
    },
    createReceivable(token: string, establishmentId: string, input: {
      category_id: string; description: string; expected_date: string; amount_cents: number;
      idempotency_key: string;
    }): Promise<Receivable> {
      return call<Receivable>("POST", `${base("establishment", establishmentId)}/receivables`,
        token, input, 201);
    },
    receiveReceivables(token: string, establishmentId: string, ids: string[], receivedOn: string,
      receivedCents?: number): Promise<ReceivableList> {
      return call<ReceivableList>("POST", `${base("establishment", establishmentId)}/receivables/receive`,
        token, { received_on: receivedOn, received_cents: receivedCents,
          items: ids.map(id => ({ id: requireId(id) })) });
    },
    changeReceivable(token: string, establishmentId: string, id: string, action: "reopen" | "cancel",
      reason: string): Promise<Receivable> {
      return call<Receivable>("POST",
        `${base("establishment", establishmentId)}/receivables/${requireId(id)}/${action}`, token, { reason });
    },
    incomeCategories(token: string, companyId: string): Promise<Array<{ id: string; name: string }>> {
      return call<{ data: Array<{ id: string; name: string }> }>("GET",
        `${base("company", companyId)}/financial-categories?kind=income&page_size=100&active=true`,
        token).then(result => result.data);
    },
    financialReport(token: string, establishmentId: string, year: number): Promise<FinancialReport> {
      return call<FinancialReport>("GET",
        `${base("establishment", establishmentId)}/financial-report?year=${year}`, token);
    },
    expenseCategories(token: string, companyId: string):
      Promise<Array<{ id: string; name: string; parent_id: string | null }>> {
      return call<{ data: Array<{ id: string; name: string; parent_id: string | null }> }>("GET",
        `${base("company", companyId)}/financial-categories?kind=expense&page_size=100&active=true`,
        token).then(result => result.data);
    },
    supplierOptions(token: string, companyId: string): Promise<Array<{ id: string; name: string }>> {
      return call<{ data: Array<{ id: string; name: string }> }>("GET",
        `${base("company", companyId)}/suppliers?page_size=100&active=true&sort=name`, token)
        .then(result => result.data);
    },
    receive(token: string, establishmentId: string, input: {
      warehouseId: string; supplierName?: string; document?: string; idempotencyKey: string;
      lines: StockReceiptLineInput[];
    }): Promise<StockReceipt> {
      return call<StockReceipt>("POST",
        `/v1/establishments/${requireId(establishmentId, "establishment")}/stock/receipts`, token, {
          warehouse_id: input.warehouseId,
          supplier_name: input.supplierName ?? "",
          document: input.document ?? "",
          idempotency_key: input.idempotencyKey,
          lines: input.lines,
        }, 201);
    },
    /** Importa XML NF-e; o servidor extrai fornecedor, chave e itens e grava como entrada. */
    receiveNfe(token: string, establishmentId: string, input: {
      warehouseId: string; idempotencyKey: string; xml: string;
    }): Promise<StockReceipt> {
      return call<StockReceipt>("POST",
        `/v1/establishments/${requireId(establishmentId, "establishment")}/stock/receipts/nfe`,
        token, {
          warehouse_id: input.warehouseId,
          idempotency_key: input.idempotencyKey,
          xml: input.xml,
        }, 201);
    },
    issue(token: string, establishmentId: string, input: {
      warehouseId: string; productId: string; reason: string; idempotencyKey: string;
      quantityMilli: number; unitCostCents: number;
    }): Promise<StockMovement> {
      return call<StockMovement>("POST",
        `/v1/establishments/${requireId(establishmentId, "establishment")}/stock/issues`, token, {
          warehouse_id: input.warehouseId,
          product_id: input.productId,
          reason: input.reason,
          idempotency_key: input.idempotencyKey,
          quantity_milli: input.quantityMilli,
          unit_cost_cents: input.unitCostCents,
        }, 201);
    },
    transfer(token: string, establishmentId: string, input: {
      fromWarehouseId: string; toWarehouseId: string; reason: string; idempotencyKey: string;
      lines: StockTransferInput[];
    }): Promise<StockTransfer> {
      return call<StockTransfer>("POST",
        `/v1/establishments/${requireId(establishmentId, "establishment")}/stock/transfers`, token, {
          from_warehouse_id: input.fromWarehouseId,
          to_warehouse_id: input.toWarehouseId,
          reason: input.reason,
          idempotency_key: input.idempotencyKey,
          lines: input.lines,
        }, 201);
    },
    /** Contagens de inventário já confirmadas, das mais recentes para as mais antigas. */
    counts(token: string, establishmentId: string, filters: { limit?: number } = {}):
      Promise<StockCount[]> {
      const params = new URLSearchParams();
      if (filters.limit) params.set("limit", String(filters.limit));
      const text = params.toString();
      return call<{ data: StockCount[] }>("GET",
        `/v1/establishments/${requireId(establishmentId, "establishment")}/stock/counts${text ? `?${text}` : ""}`,
        token).then(result => result.data);
    },
    /** Registra a contagem; o servidor grava um ajuste por divergência e devolve a contagem. */
    createCount(token: string, establishmentId: string, input: {
      warehouseId: string; notes?: string; idempotencyKey: string; lines: StockCountLineInput[];
    }): Promise<StockCount> {
      return call<StockCount>("POST",
        `/v1/establishments/${requireId(establishmentId, "establishment")}/stock/counts`,
        token, {
          warehouse_id: requireId(input.warehouseId),
          notes: input.notes ?? "",
          idempotency_key: input.idempotencyKey,
          lines: input.lines,
        }, 201);
    },
    /** Produz um item a partir da ficha técnica: consome componentes e dá entrada no produto. */
    produce(token: string, establishmentId: string, input: {
      warehouseId: string; productId: string; quantityMilli: number; idempotencyKey: string;
      notes?: string;
    }): Promise<StockProduction> {
      return call<StockProduction>("POST",
        `/v1/establishments/${requireId(establishmentId, "establishment")}/stock/production`,
        token, {
          warehouse_id: requireId(input.warehouseId),
          product_id: requireId(input.productId),
          quantity_milli: input.quantityMilli,
          idempotency_key: input.idempotencyKey,
          notes: input.notes ?? "",
        }, 201);
    },
    /** Produções registradas, das mais recentes para as mais antigas. */
    productions(token: string, establishmentId: string, filters: { limit?: number } = {}):
      Promise<StockProduction[]> {
      const params = new URLSearchParams();
      if (filters.limit) params.set("limit", String(filters.limit));
      const text = params.toString();
      return call<{ data: StockProduction[] }>("GET",
        `/v1/establishments/${requireId(establishmentId, "establishment")}/stock/productions${text ? `?${text}` : ""}`,
        token).then(result => result.data);
    },
    /** Prévia dos componentes consumidos por uma ficha para a quantidade informada. */
    recipeExplosion(token: string, establishmentId: string, recipeId: string,
      quantityMilli: number): Promise<StockExplosionLine[]> {
      const quantity = Math.trunc(quantityMilli);
      if (!Number.isSafeInteger(quantity) || quantity < 0) {
        throw new ApiError(400, "invalid_quantity");
      }
      return call<{ data: StockExplosionLine[] }>("GET",
        `/v1/establishments/${requireId(establishmentId, "establishment")}/stock/recipes/${requireId(recipeId)}/explosion?quantity_milli=${quantity}`,
        token).then(result => result.data);
    },
    reverse(token: string, establishmentId: string, movementId: string, input: {
      reason: string; idempotencyKey: string;
    }): Promise<StockMovement> {
      return call<StockMovement>("POST",
        `/v1/establishments/${requireId(establishmentId, "establishment")}/stock/movements/${requireId(movementId)}/reverse`,
        token, { reason: input.reason, idempotency_key: input.idempotencyKey }, 201);
    },

    // Relatório de vendas: período inclusivo em datas comerciais locais. Sem from/to o
    // servidor aplica os últimos 30 dias. Exige orders.read na filial.
    salesReport(token: string, establishmentId: string,
      period: { from?: string; to?: string } = {}): Promise<SalesReport> {
      const params = new URLSearchParams();
      if (period.from) params.set("from", period.from);
      if (period.to) params.set("to", period.to);
      const text = params.toString();
      return call<SalesReport>("GET",
        `${base("establishment", establishmentId)}/reports/sales${text ? `?${text}` : ""}`, token);
    },

    /** Atendimento e comissão por pessoa (financial_reports.read): pedidos pagos no período. */
    staffReport(token: string, establishmentId: string,
      period: { from?: string; to?: string } = {}): Promise<StaffReport> {
      const params = new URLSearchParams();
      if (period.from) params.set("from", period.from);
      if (period.to) params.set("to", period.to);
      const text = params.toString();
      return call<StaffReport>("GET",
        `${base("establishment", establishmentId)}/reports/staff${text ? `?${text}` : ""}`, token);
    },

    // Caixa: sessões do dia (permissão cash.manage). Sem data, o servidor usa o dia corrente.
    cashSessions(token: string, establishmentId: string, filters: { date?: string } = {}):
      Promise<CashSession[]> {
      const params = new URLSearchParams();
      if (filters.date) params.set("date", filters.date);
      const text = params.toString();
      return call<Page<CashSession>>("GET",
        `${base("establishment", establishmentId)}/cash-sessions${text ? `?${text}` : ""}`, token)
        .then(page => page.data);
    },
    cashSession(token: string, establishmentId: string, id: string): Promise<CashSession> {
      return call<CashSession>("GET",
        `${base("establishment", establishmentId)}/cash-sessions/${requireId(id)}`, token);
    },

    // Documentos fiscais: a lista aceita apenas status e limit no servidor (sem período).
    fiscalDocuments(token: string, establishmentId: string,
      filters: { status?: string; limit?: number } = {}): Promise<FiscalDocument[]> {
      const params = new URLSearchParams();
      if (filters.status) params.set("status", filters.status);
      if (filters.limit) params.set("limit", String(filters.limit));
      const text = params.toString();
      return call<Page<FiscalDocument>>("GET",
        `${base("establishment", establishmentId)}/fiscal/documents${text ? `?${text}` : ""}`, token)
        .then(page => page.data);
    },
    fiscalDocument(token: string, establishmentId: string, id: string): Promise<FiscalDocument> {
      return call<FiscalDocument>("GET",
        `${base("establishment", establishmentId)}/fiscal/documents/${requireId(id)}`, token);
    },
    /** XML assinado ou nfeProc; a rota exige Authorization e responde application/xml. */
    async fiscalDocumentXml(token: string, establishmentId: string, id: string): Promise<Blob> {
      const path = `${base("establishment", establishmentId)}/fiscal/documents/${requireId(id)}/xml`;
      const headers: Record<string, string> = { Accept: "application/xml" };
      if (token) headers.Authorization = `Bearer ${token}`;
      let response: Response;
      try {
        response = await fetchFn(baseUrl + path, {
          method: "GET", headers, credentials: "omit", cache: "no-store", redirect: "error",
        });
      } catch {
        throw new ApiError(0, "offline");
      }
      if (response.status !== 200) {
        let code = `http_${response.status}`;
        try { code = ((await response.json()) as { error?: string }).error ?? code; } catch { /* corpo não XML */ }
        throw new ApiError(response.status, code);
      }
      return await response.blob();
    },
    /** Cancela a NFC-e (evento 110111). O motivo exige de 15 a 255 caracteres. */
    cancelFiscalDocument(token: string, establishmentId: string, id: string,
      reason: string): Promise<FiscalEventResult> {
      return call<FiscalEventResult>("POST",
        `${base("establishment", establishmentId)}/fiscal/documents/${requireId(id)}/cancel`,
        token, { reason: reason.trim() }, 200);
    },

    /** Gera um código de pareamento de uso único (10 min) para o terminal. */
    pairingCode(token: string, establishmentId: string, terminalId: string): Promise<{
      code: string; code_display: string; expires_at: string; expires_in: number;
      terminal: ResourceRow;
    }> {
      return call("POST",
        `${terminalPath(establishmentId)}/${requireId(terminalId)}/pairing-code`, token,
        undefined, 201);
    },
    /** Revoga a credencial do aparelho; o terminal precisa ser pareado novamente. */
    revokeTerminal(token: string, establishmentId: string, terminalId: string): Promise<ResourceRow> {
      return call<ResourceRow>("POST",
        `${terminalPath(establishmentId)}/${requireId(terminalId)}/revoke`, token);
    },
    /** Restaurante de demonstração (cardápio, fotos, salão e mesas); só o administrador da instalação. */
    loadDemoData(token: string): Promise<unknown> {
      return call("POST", "/v1/installation/demo-data", token, {}, [200, 201]);
    },
    /** Cadastra uma faixa de cartões-comanda (idempotente: o que já existe é ignorado). */
    generateTabCards(token: string, establishmentId: string,
      input: { prefix: string; from_number: number; to_number: number; width: number }):
      Promise<{ created: number; skipped: number }> {
      return call("POST", `${base("establishment", establishmentId)}/tab-card-batches`, token, input, 201);
    },
    readTabletSettings(token: string, establishmentId: string): Promise<{ self_open: boolean }> {
      return call("GET", `${base("establishment", establishmentId)}/tablet-settings`, token);
    },
    saveTabletSettings(token: string, establishmentId: string,
      selfOpen: boolean): Promise<void> {
      return call<void>("PUT", `${base("establishment", establishmentId)}/tablet-settings`,
        token, { self_open: selfOpen }, 200);
    },
    /** Processo de cozinha da filial: desligado, os itens enviados não entram na fila de produção/KDS. */
    readKitchenFlow(token: string, establishmentId: string): Promise<{ kitchen_flow: boolean }> {
      return call("GET", `${base("establishment", establishmentId)}/production/settings`, token);
    },
    saveKitchenFlow(token: string, establishmentId: string, kitchenFlow: boolean): Promise<void> {
      return call<void>("PUT", `${base("establishment", establishmentId)}/production/settings`,
        token, { kitchen_flow: kitchenFlow }, 200);
    },

    // Configuração fiscal da filial. O GET devolve 404 enquanto não houver configuração;
    // o PUT substitui o documento inteiro e só exige If-Match quando já existe.
    readFiscalSettings(token: string, establishmentId: string): Promise<FiscalSettings> {
      return call<FiscalSettings>("GET",
        `${base("establishment", establishmentId)}/fiscal-settings`, token);
    },
    saveFiscalSettings(token: string, establishmentId: string, input: FiscalSettingsInput,
      version?: number): Promise<FiscalSettings> {
      const body: Record<string, unknown> = {
        legal_name: input.legalName.trim(),
        trade_name: input.tradeName.trim(),
        state_registration: input.stateRegistration.trim(),
        municipal_registration: input.municipalRegistration.trim(),
        tax_regime: input.taxRegime,
        zip_code: input.zipCode.trim(),
        street: input.street.trim(),
        street_number: input.streetNumber.trim(),
        complement: input.complement.trim(),
        district: input.district.trim(),
        city: input.city.trim(),
        city_code: input.cityCode.trim(),
        state: input.state.trim().toUpperCase(),
        phone: input.phone.trim(),
        environment: input.environment,
        nfce_enabled: input.nfceEnabled,
        nfce_series: input.nfceSeries,
        nfce_next_number: input.nfceNextNumber,
        csc_id: input.cscId.trim(),
      };
      // Sem cscToken a senha atual do CSC é mantida; null remove; texto troca.
      if (input.cscToken !== undefined) body.csc_token = input.cscToken;
      return call<FiscalSettings>("PUT",
        `${base("establishment", establishmentId)}/fiscal-settings`, token, body, 200, version);
    },

    // SMTP da filial. Leitura e gravação exigem users.write; a senha nunca volta.
    readSmtpSettings(token: string, establishmentId: string): Promise<SmtpSettings> {
      return call<SmtpSettings>("GET",
        `${base("establishment", establishmentId)}/notifications/smtp`, token);
    },
    saveSmtpSettings(token: string, establishmentId: string,
      input: SmtpSettingsInput): Promise<SmtpSettings> {
      const body: Record<string, unknown> = {
        enabled: input.enabled,
        host: input.host.trim(),
        port: input.port,
        security: input.security,
        username: input.username.trim(),
        from_name: input.fromName.trim(),
        from_email: input.fromEmail.trim(),
        notify_email: input.notifyEmail.trim(),
      };
      // Senha vazia mantém a atual; só enviamos quando o operador digitou uma nova.
      if (input.password) body.password = input.password;
      return call<SmtpSettings>("PUT",
        `${base("establishment", establishmentId)}/notifications/smtp`, token, body);
    },
    /** Envia um e-mail de teste; falha de entrega chega como 422 com a mensagem do servidor. */
    testSmtpSettings(token: string, establishmentId: string,
      toEmail: string): Promise<{ ok: boolean; message: string }> {
      return call("POST",
        `${base("establishment", establishmentId)}/notifications/smtp/test`, token,
        { to_email: toEmail.trim() }, [200, 422]);
    },

    // Backup local da filial: diretório é definido na instalação e volta somente para exibição.
    readBackupState(token: string, establishmentId: string): Promise<BackupState> {
      return call<BackupState>("GET", `${base("establishment", establishmentId)}/backup`, token);
    },
    saveBackupSettings(token: string, establishmentId: string,
      input: BackupSettingsInput): Promise<BackupState> {
      return call<BackupState>("PUT",
        `${base("establishment", establishmentId)}/backup/settings`, token, {
          enabled: input.enabled,
          directory: input.directory,
          frequency: input.frequency,
          time: input.time,
          weekday: input.weekday,
          retention: input.retention,
          notify_on_failure: input.notifyOnFailure,
        });
    },

    // Painel público da filial: o PUT substitui tudo e exige o version da leitura.
    readPublicPanelSettings(token: string,
      establishmentId: string): Promise<PublicPanelSettings> {
      return call<PublicPanelSettings>("GET",
        `${base("establishment", establishmentId)}/public-panel/settings`, token);
    },
    savePublicPanelSettings(token: string, establishmentId: string,
      input: PublicPanelSettingsInput, version: number): Promise<PublicPanelSettings> {
      return call<PublicPanelSettings>("PUT",
        `${base("establishment", establishmentId)}/public-panel/settings`, token, {
          display_name: input.displayName.trim(),
          mode: input.mode,
          theme: input.theme,
          show_counter: input.showCounter,
          show_pickup: input.showPickup,
          show_delivery: input.showDelivery,
          refresh_seconds: input.refreshSeconds,
          highlight_seconds: input.highlightSeconds,
          remain_seconds: input.remainSeconds,
          credential_days: input.credentialDays,
          tracking_after_hours: input.trackingAfterHours,
          tracking_absolute_hours: input.trackingAbsoluteHours,
          audio_enabled: input.audioEnabled,
          institutional_message: input.institutionalMessage.trim(),
        }, 200, version);
    },

    // Imagens do produto: o conteúdo exige Authorization e é lido como blob (object URL).
    productImages(token: string, companyId: string,
      productId: string): Promise<ProductImage[]> {
      return call<Page<ProductImage>>("GET",
        `${base("company", companyId)}/products/${requireId(productId)}/images`, token)
        .then(page => page.data);
    },
    addProductImage(token: string, companyId: string, productId: string, input: {
      mediaType: string; dataBase64: string;
    }): Promise<ProductImage> {
      return call<ProductImage>("POST",
        `${base("company", companyId)}/products/${requireId(productId)}/images`, token, {
          media_type: input.mediaType,
          data_base64: input.dataBase64,
        }, 201);
    },
    async productImageContent(token: string, companyId: string, imageId: string): Promise<Blob> {
      const path = `${base("company", companyId)}/product-images/${requireId(imageId)}/content`;
      const headers: Record<string, string> = { Accept: "*/*" };
      if (token) headers.Authorization = `Bearer ${token}`;
      let response: Response;
      try {
        response = await fetchFn(baseUrl + path, {
          method: "GET", headers, credentials: "omit", cache: "no-store", redirect: "error",
        });
      } catch {
        throw new ApiError(0, "offline");
      }
      if (response.status !== 200) {
        let code = `http_${response.status}`;
        try { code = ((await response.json()) as { error?: string }).error ?? code; } catch { /* corpo não JSON */ }
        throw new ApiError(response.status, code);
      }
      return await response.blob();
    },
    removeProductImage(token: string, companyId: string, imageId: string): Promise<void> {
      return call<void>("DELETE",
        `${base("company", companyId)}/product-images/${requireId(imageId)}`, token,
        undefined, 204);
    },

    // Organização da instalação: empresas, filiais e grupos econômicos. Não são declarativos;
    // o campo do pai é obrigatório na criação e não muda na alteração (contrato do servidor).
    organizations(token: string, kind: OrganizationKind, query: ListQuery = {}): Promise<Page<OrganizationRow>> {
      return call<Page<OrganizationRow>>("GET", `/v1/${kind}${queryString(query)}`, token);
    },
    createOrganization(token: string, kind: OrganizationKind,
      input: { name: string; parentId?: string; cnpj?: string }): Promise<OrganizationRow> {
      const body: Record<string, unknown> = { name: input.name };
      const parentField = kind === "companies" ? "economic_group_id"
        : kind === "establishments" ? "company_id" : "";
      if (parentField && input.parentId) body[parentField] = input.parentId;
      if (kind === "establishments" && input.cnpj) body.cnpj = input.cnpj;
      return call<OrganizationRow>("POST", `/v1/${kind}`, token, body, 201);
    },
    updateOrganization(token: string, kind: OrganizationKind, id: string,
      input: { name: string; active: boolean; cnpj?: string }, version: number): Promise<OrganizationRow> {
      const body: Record<string, unknown> = { name: input.name, active: input.active };
      if (kind === "establishments" && input.cnpj !== undefined) body.cnpj = input.cnpj;
      return call<OrganizationRow>("PUT", `/v1/${kind}/${requireId(id)}`, token, body, 200, version);
    },

    // Usuários, perfis e vínculos: instalação inteira, não a filial selecionada.
    users(token: string, query: ListQuery = {}): Promise<Page<UserRow>> {
      return call<Page<UserRow>>("GET", `/v1/users${queryString(query)}`, token);
    },
    createUser(token: string, input: {
      login: string; displayName: string; password: string; email?: string;
    }): Promise<UserRow> {
      return call<UserRow>("POST", "/v1/users", token, {
        login: input.login.trim(), display_name: input.displayName.trim(),
        password: input.password, email: input.email?.trim() ?? "",
      }, 201);
    },
    inviteUser(token: string, input: {
      login: string; displayName: string; email: string;
    }): Promise<UserRow> {
      return call<UserRow>("POST", "/v1/users/invite", token, {
        login: input.login.trim(), display_name: input.displayName.trim(), email: input.email.trim(),
      }, 201);
    },
    updateUser(token: string, id: string, input: {
      displayName: string; active: boolean;
    }, version: number): Promise<UserRow> {
      return call<UserRow>("PUT", `/v1/users/${requireId(id)}`, token,
        { display_name: input.displayName.trim(), active: input.active }, 200, version);
    },
    removeUser(token: string, id: string): Promise<void> {
      return call<void>("DELETE", `/v1/users/${requireId(id)}`, token, undefined, 204);
    },
    resetUserPassword(token: string, id: string, password: string): Promise<void> {
      return call<void>("PUT", `/v1/users/${requireId(id)}/password`, token, { password }, 204);
    },
    generateUserPin(token: string, id: string): Promise<{ pin: string }> {
      return call<{ pin: string }>("POST", `/v1/users/${requireId(id)}/pin`, token, undefined, 201);
    },
    setUserPin(token: string, id: string, pin: string): Promise<void> {
      return call<void>("PUT", `/v1/users/${requireId(id)}/pin`, token, { pin }, 204);
    },
    clearUserPin(token: string, id: string): Promise<void> {
      return call<void>("DELETE", `/v1/users/${requireId(id)}/pin`, token, undefined, 204);
    },
    userBindings(token: string, userId: string): Promise<RoleBinding[]> {
      return call<Page<RoleBinding>>("GET", `/v1/users/${requireId(userId)}/bindings`, token)
        .then(page => page.data);
    },
    createBinding(token: string, input: {
      userId: string; roleId: string; establishmentId?: string;
    }): Promise<RoleBinding> {
      return call<RoleBinding>("POST", "/v1/role-bindings", token, {
        user_id: requireId(input.userId), role_id: requireId(input.roleId),
        establishment_id: input.establishmentId ? requireId(input.establishmentId) : "",
      }, 201);
    },
    removeBinding(token: string, id: string): Promise<void> {
      return call<void>("DELETE", `/v1/role-bindings/${requireId(id)}`, token, undefined, 204);
    },
    roles(token: string, companyId?: string): Promise<RoleRow[]> {
      const query = companyId ? `?company_id=${encodeURIComponent(requireId(companyId))}` : "";
      return call<Page<RoleRow>>("GET", `/v1/roles${query}`, token).then(page => page.data);
    },
    createRole(token: string, input: {
      name: string; scopeKind: string; companyId?: string; permissions: string[];
    }): Promise<RoleRow> {
      return call<RoleRow>("POST", "/v1/roles", token, {
        name: input.name.trim(), scope_kind: input.scopeKind,
        company_id: input.companyId ?? "", permissions: input.permissions,
      }, 201);
    },
    updateRole(token: string, id: string, input: {
      name: string; active: boolean; permissions: string[];
    }, version: number): Promise<RoleRow> {
      return call<RoleRow>("PUT", `/v1/roles/${requireId(id)}`, token,
        { name: input.name.trim(), active: input.active, permissions: input.permissions },
        200, version);
    },
    permissions(token: string): Promise<PermissionCode[]> {
      return call<Page<PermissionCode>>("GET", "/v1/permissions", token).then(page => page.data);
    },
  };

  function terminalPath(establishmentId: string): string {
    return `${base("establishment", establishmentId)}/table-terminals`;
  }
}

export type AdminApi = ReturnType<typeof createAdminApi>;

/** Chave de idempotência do comando atual; o servidor devolve o mesmo documento se repetir. */
export type PayableFilter = {
  status: string; due_from: string; due_until: string; category_id: string; supplier_id: string;
  q: string;
};
export type PayableFields = {
  category_id: string; supplier_id?: string; description: string; document?: string;
  due_date: string; competence_date?: string; amount_cents: number;
};
export type PayablePayment = {
  id: string; paid_on: string; method_description: string | null; note: string | null;
  reversal_of: string | null; reversed: boolean; amount_cents: number; discount_cents: number;
  interest_cents: number; fine_cents: number;
};
export type Payable = {
  id: string; category_id: string; category_name: string; supplier_id: string | null;
  supplier_name: string | null; description: string; document: string | null; due_date: string;
  competence_date: string; amount_cents: number; paid_cents: number; open_cents: number;
  installment: number; installments: number; status: "open" | "overdue" | "paid" | "cancelled";
  cancel_reason: string | null; version: number; payments: PayablePayment[];
};
export type PayableList = {
  amount_cents: number; paid_cents: number; open_cents: number; overdue_cents: number;
  truncated: boolean; data: Payable[];
};
export type PayablePaymentInput = {
  paid_on?: string; payment_method_id?: string; amount_cents: number; discount_cents: number;
  interest_cents: number; fine_cents: number; idempotency_key: string;
};

export type ReceivableFilter = {
  status: string; from: string; until: string; payment_method_id: string; q: string;
};
export type Receivable = {
  id: string; method_description: string | null; category_name: string | null; description: string;
  brand: string | null; sale_date: string; expected_date: string; received_on: string | null;
  status: "pending" | "late" | "received" | "cancelled"; cancel_reason: string | null;
  gross_cents: number; fee_cents: number; net_cents: number; received_cents: number;
  installment: number; installments: number; manual: boolean; has_rule: boolean;
};
export type ReceivableList = {
  gross_cents: number; fee_cents: number; pending_cents: number; late_cents: number;
  received_cents: number; truncated: boolean; data: Receivable[];
};

export type ReportRow = { key: string; name: string | null; months: number[]; total_cents: number };
export type FinancialReport = {
  year: number; dre: ReportRow[]; flow: ReportRow[]; expenses: ReportRow[]; incomes: ReportRow[];
  methods: ReportRow[]; fees: ReportRow[];
};

export function newIdempotencyKey(): string {
  const values = crypto.getRandomValues(new Uint8Array(16));
  return [...values].map(value => value.toString(16).padStart(2, "0")).join("");
}
