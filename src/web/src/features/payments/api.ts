// Pagamento em maquininha (Smart TEF ou simulador). O servidor decide tudo; aqui só os contratos.
import { ApiError } from "../../shared/api/client";
import type { FetchLike } from "../../shared/api/client";

export type CardEnvironment = "simulation" | "homologation" | "production";
export type CardKind = "CREDIT" | "DEBIT" | "PIX" | "VOUCHER";
export type CardTerminal = { id: string; name: string; serial_pos: string | null; simulator_key: string | null; active: boolean };
export type CardMethod = { payment_method_id: string; kind: CardKind };
export type CardSettings = {
  enabled: boolean; environment: CardEnvironment; has_credentials: boolean; block_manual?: boolean;
  terminals: CardTerminal[] | null; methods: CardMethod[] | null;
};
export type CardSettingsInput = {
  enabled: boolean; environment: CardEnvironment; store_token?: string; gateway_key?: string; block_manual?: boolean;
  terminals: { id?: string; name: string; serial_pos?: string; active: boolean }[]; methods: CardMethod[];
};
export type CardStatus = "sending" | "pending" | "processing" | "unknown" | "approved" | "recorded" | "declined" |
  "cancelled" | "failed" | "refund_pending" | "refunded";
export type CardPayment = {
  id: string; order_id: string; environment: CardEnvironment; kind: CardKind; status: CardStatus;
  reason: string | null; amount_cents: number; installments: number; method_description: string;
  terminal_name: string; nsu: string | null;
};
export type CardStart = {
  payment_method_id: string; terminal_id: string; amount_cents: number; installments: number;
  idempotency_key: string; note?: string;
};
export type SimulatorScreen = {
  terminal_name: string;
  charges: { id: string; state: string; kind: CardKind; table_identification: string | null;
    method_description: string; amount_cents: number; installments: number; order_number: number }[] | null;
};

export const cardStatusLabel: Record<CardStatus, string> = {
  sending: "Enviando", pending: "Aguardando na maquininha", processing: "Processando", unknown: "Sem resposta",
  approved: "Aprovada, falta lançar", recorded: "Recebida", declined: "Recusada", cancelled: "Cancelada",
  failed: "Não enviada", refund_pending: "Estorno em andamento", refunded: "Estornada",
};

/** Situações que ainda podem mudar sozinhas: a tela continua consultando. */
export const cardWorking = (status: CardStatus) =>
  ["sending", "pending", "processing", "unknown", "refund_pending"].includes(status);

export function createCardApi(fetchFn: FetchLike, baseUrl = "") {
  async function request<T>(method: string, path: string, token: string | null, body?: unknown): Promise<T> {
    let response: Response;
    try {
      response = await fetchFn(baseUrl + path, {
        method,
        headers: { Accept: "application/json", ...(token ? { Authorization: `Bearer ${token}` } : {}),
          ...(body === undefined ? {} : { "Content-Type": "application/json" }) },
        body: body === undefined ? undefined : JSON.stringify(body),
        credentials: "omit", cache: "no-store", redirect: "error",
      });
    } catch {
      throw new ApiError(0, "offline");
    }
    if (!response.ok) {
      let code = `http_${response.status}`;
      try { code = ((await response.json()) as { error?: string }).error ?? code; } catch { /* corpo não JSON */ }
      throw new ApiError(response.status, code);
    }
    return await response.json() as T;
  }
  const base = (est: string) => `/v1/establishments/${encodeURIComponent(est)}`;
  const simulator = (key: string) => `/v1/payment-simulator/${encodeURIComponent(key)}`;
  return {
    settings: (token: string, est: string) => request<CardSettings>("GET", base(est) + "/payment-integration", token),
    save: (token: string, est: string, input: CardSettingsInput) =>
      request<CardSettings>("PUT", base(est) + "/payment-integration", token, input),
    options: (token: string, est: string) =>
      request<CardSettings>("GET", base(est) + "/payment-integration/options", token),
    list: async (token: string, est: string, orderId: string) => (await request<{ data: CardPayment[] }>("GET",
      `${base(est)}/card-payments?order_id=${encodeURIComponent(orderId)}`, token)).data,
    start: (token: string, est: string, orderId: string, input: CardStart) =>
      request<CardPayment>("POST", `${base(est)}/orders/${encodeURIComponent(orderId)}/card-payments`, token, input),
    command: (token: string, est: string, id: string, verb: "sync" | "cancel" | "record" | "refund") =>
      request<CardPayment>("POST", `${base(est)}/card-payments/${encodeURIComponent(id)}/${verb}`, token, {}),
    screen: (key: string) => request<SimulatorScreen>("GET", simulator(key), null),
    act: (key: string, id: string, action: string) =>
      request<SimulatorScreen>("POST", `${simulator(key)}/charges/${encodeURIComponent(id)}`, null, { action }),
  };
}

export type CardApi = ReturnType<typeof createCardApi>;
export const cardApi = createCardApi((input, init) => fetch(input, init));
