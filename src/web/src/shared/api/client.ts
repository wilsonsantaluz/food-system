// Cliente da API local para as telas operacionais (tablet/celular).
// - Same-origin: o servidor Vite encaminha /v1 para a API Indy em ambiente controlado.
// - O token fica somente na memória do React; nunca em localStorage/sessionStorage.
// - Somente consultas, login e logout: o administrativo continua no VCL.

export type Channel = "salon" | "delivery";

export class ApiError extends Error {
  /** retryAfter: segundos do cabeçalho Retry-After (429/503), quando enviado. */
  constructor(readonly status: number, readonly code: string, readonly retryAfter?: number) {
    super(friendlyError(status, code, retryAfter));
    this.name = "ApiError";
  }
}

export type NamedRef = { id: string; name: string };
export type CompanyContext = NamedRef & { establishments: NamedRef[] };
export type Contexts = {
  user_id: string; login: string; display_name: string; installation: boolean;
  permissions: string[]; companies: CompanyContext[];
};
export type MenuItem = {
  menu_id: string; menu_name: string; product_id: string; code: string; description: string;
  category: string; unit: string; position: number; amount_cents: number | null; image_id: string | null;
  composition?: string | null; has_sizes?: boolean;
  sizes?: { id: string; name: string; code: string | null; amount_cents: number }[];
};
export type MenuView = { channel: Channel; at: string; currency: "BRL"; items: MenuItem[] };
export type Room = { id: string; name: string; position: number; active: boolean };
export type DiningTable = {
  id: string; room_id: string; identification: string; capacity: number | null; position: number; active: boolean;
};
type Page<T> = { data: T[]; meta: { page: number; page_size: number; total: number } };

export type FetchLike = (input: string, init?: RequestInit) => Promise<Response>;

const tabletErrors: Record<string, string> = {
  pairing_code_invalid: "Código não encontrado. Confira as letras e números ou gere um novo código no sistema.",
  pairing_code_expired: "Código expirado. Gere um novo código no sistema administrativo.",
  pairing_code_used: "Este código já foi usado. Gere um novo código no sistema administrativo.",
  terminal_inactive: "Este terminal está inativo no sistema administrativo.",
  table_inactive: "A mesa deste terminal está inativa no sistema administrativo.",
  https_required: "Conexão sem HTTPS recusada. Abra o aplicativo pelo endereço seguro do servidor.",
  csrf_check_failed: "Requisição recusada pela proteção do servidor. Recarregue a página.",
  cross_origin_not_allowed: "Abra o aplicativo pelo endereço do próprio servidor.",
};

// Pagamento em maquininha (também usado como motivo da situação de uma cobrança).
const cardErrors: Record<string, string> = {
  card_payment_pending: "Há cobrança em andamento na maquininha para esta comanda.",
  card_payment_unknown: "Há uma cobrança sem resposta nesta comanda. Aguarde o resultado antes de cobrar de novo.",
  card_amount_exceeds_balance: "O valor ultrapassa o saldo disponível da comanda.",
  card_integration_disabled: "O pagamento por maquininha está desligado nesta filial.",
  card_method_not_integrated: "Esta forma de pagamento não usa a maquininha.",
  terminal_busy: "A maquininha está ocupada.",
  card_cancel_unavailable: "A cobrança não pode mais ser cancelada. Consulte a situação.",
  card_refund_unavailable: "Esta transação não pode ser estornada agora.",
  card_refund_rejected: "O estorno foi recusado.",
  card_pix_refund_unsupported: "A adquirente não permite estornar este PIX.",
  card_no_answer: "O provedor não respondeu.",
  card_not_received: "O provedor não recebeu a cobrança.",
  card_credentials_missing: "Credenciais do Smart TEF não configuradas.",
  card_provider_denied: "O Smart TEF recusou as credenciais.",
  card_provider_refused: "O Smart TEF recusou a cobrança.",
  card_terminal_serial_missing: "Informe o número de série da maquininha.",
  card_amount_below_minimum: "O valor mínimo na maquininha é R$ 1,00.",
  card_amount_mismatch: "O valor confirmado difere do cobrado. Confira antes de lançar.",
  card_not_approved: "A cobrança não está aprovada.",
  simulator_forbidden_in_production: "O simulador não é permitido com a NFC-e em produção.",
  cash_card_pending: "Há cobrança na maquininha sem desfecho neste caixa. Resolva antes de fechar.",
  card_manual_blocked: "Esta forma só é recebida pela maquininha nesta filial.",
  card_refund_table_busy: "A mesa já tem outro pedido aberto; encerre-o antes de estornar.",
  card_refund_fiscal_pending: "Falta cancelar a NFC-e deste estorno.",
  simulator_action_unavailable: "Essa ação não vale para a situação atual.",
  order_not_closing: "A comanda não está em fechamento.",
};

export function friendlyError(status: number, code: string, retryAfter?: number): string {
  if (status === 0) return "API local indisponível. Verifique se o servidor está em execução.";
  if (code === "pairing_temporarily_limited") {
    const minutes = Math.max(1, Math.ceil((retryAfter ?? 900) / 60));
    return `Muitas tentativas de pareamento. Aguarde ${minutes} minuto(s).`;
  }
  if (code in tabletErrors) return tabletErrors[code];
  if (code === "invalid_credentials") return "Usuário ou senha inválidos.";
  if (code === "invalid_session") return "Sessão expirada. Entre novamente.";
  if (code === "cash_not_open") return "Abra o caixa do operador antes de receber.";
  if (cardErrors[code]) return cardErrors[code];
  if (code === "order_not_open") return "A comanda não está mais aberta. Atualize a tela.";
  if (code === "order_not_closing") return "A comanda precisa estar em fechamento para receber.";
  if (code === "order_without_items") return "A comanda não tem itens para fechar.";
  if (code === "version_conflict") return "Outra pessoa alterou a comanda. Atualize antes de tentar de novo.";
  if (code === "amount_exceeds_balance") return "O valor ultrapassa o saldo desta forma de pagamento.";
  if (code === "table_occupied") return "A mesa já está ocupada por outra comanda.";
  if (code === "cash_method_missing") return "A forma dinheiro não está configurada para o troco.";
  if (code === "customer_required") return "Escolha o cliente para o pagamento fiado.";
  if (code === "nothing_to_send") return "Não há itens pendentes para enviar à produção.";
  if (code === "login_temporarily_limited") return "Muitas tentativas. Aguarde alguns minutos.";
  if (code === "permission_denied") return "Seu perfil não tem permissão para esta consulta.";
  if (code === "not_found") return "Registro não encontrado ou fora do seu acesso.";
  return `A API recusou a operação (${status}: ${code}).`;
}

const centsFormat = new Intl.NumberFormat("pt-BR", { style: "currency", currency: "BRL" });

/** Dinheiro sempre em centavos inteiros; formatação só na exibição. */
export function formatCents(cents: number | null): string {
  if (cents === null) return "Sem preço vigente";
  if (!Number.isSafeInteger(cents) || cents < 0) throw new RangeError("Valor em centavos inválido.");
  return centsFormat.format(cents / 100);
}

export function groupByCategory(items: MenuItem[]): { category: string; items: MenuItem[] }[] {
  const groups = new Map<string, MenuItem[]>();
  for (const item of items) {
    const list = groups.get(item.category) ?? [];
    list.push(item);
    groups.set(item.category, list);
  }
  return [...groups].map(([category, list]) => ({ category, items: list }));
}

export function groupTablesByRoom(rooms: Room[], tables: DiningTable[]) {
  return rooms.filter(room => room.active)
    .sort((a, b) => a.position - b.position || a.name.localeCompare(b.name, "pt-BR"))
    .map(room => ({
      room,
      tables: tables.filter(table => table.active && table.room_id === room.id)
        .sort((a, b) => a.position - b.position || a.identification.localeCompare(b.identification, "pt-BR")),
    }));
}

const idPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
function requireId(id: string): string {
  if (!idPattern.test(id)) throw new ApiError(400, "invalid_identifier");
  return id;
}

// URL base da API. Vazia = mesma origem (React publicado pelo servidor Horse ou proxy do
// Vite). VITE_API_BASE_URL aponta um build hospedado fora do servidor (ex.: PWA) para a API;
// essa origem precisa constar em AllowedOrigins no servidor.
export function apiBaseUrl(configured: string | undefined): string {
  const value = (configured ?? "").trim();
  if (value === "") return "";
  if (!/^https?:\/\/[^/]+/i.test(value)) throw new Error("VITE_API_BASE_URL deve começar com http:// ou https://");
  return value.replace(/\/+$/, "");
}

export function createApi(fetchFn: FetchLike, baseUrl = "") {
  async function call<T>(method: string, path: string, token: string | null, body?: unknown, expected = 200): Promise<T> {
    const headers: Record<string, string> = { Accept: "application/json" };
    if (token) headers.Authorization = `Bearer ${token}`;
    if (body !== undefined) headers["Content-Type"] = "application/json";
    let response: Response;
    try {
      response = await fetchFn(baseUrl + path, {
        method, headers, body: body === undefined ? undefined : JSON.stringify(body),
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
    return (expected === 204 ? undefined : await response.json()) as T;
  }
  return {
    signIn: (login: string, password: string) =>
      call<{ token: string; expires_at: string; idle_timeout_seconds: number }>(
        "POST", "/v1/sessions", null, { login, password }, 201),
    /** Troca o código de uso único entregue pelo Desktop por uma sessão nova do mesmo usuário. */
    redeemHandoff: (code: string) =>
      call<{ token: string; expires_at: string; idle_timeout_seconds: number }>(
        "POST", "/v1/sessions/handoff/redeem", null, { code }, 201),
    signOut: (token: string) => call<void>("DELETE", "/v1/sessions/current", token, undefined, 204),
    contexts: (token: string) => call<Contexts>("GET", "/v1/me/contexts", token),
    menuView: async (token: string, establishmentId: string, channel: Channel) =>
      call<MenuView>("GET", `/v1/establishments/${requireId(establishmentId)}/menu-view?channel=${channel}`, token),
    rooms: async (token: string, establishmentId: string) =>
      call<Page<Room>>("GET", `/v1/establishments/${requireId(establishmentId)}/rooms?page_size=100&active=true`, token),
    tables: async (token: string, establishmentId: string) =>
      call<Page<DiningTable>>("GET", `/v1/establishments/${requireId(establishmentId)}/tables?page_size=100&active=true`, token),
    async imageUrl(token: string, companyId: string, imageId: string): Promise<string> {
      let response: Response;
      try {
        response = await fetchFn(`${baseUrl}/v1/companies/${requireId(companyId)}/product-images/${requireId(imageId)}/content`,
          { headers: { Authorization: `Bearer ${token}` }, credentials: "omit", cache: "no-store" });
      } catch {
        throw new ApiError(0, "offline");
      }
      if (response.status !== 200) throw new ApiError(response.status, `http_${response.status}`);
      return URL.createObjectURL(await response.blob());
    },
  };
}

export type Api = ReturnType<typeof createApi>;
