// Atendimento e envio do carrinho pelo tablet (Fase 9.4), sobre o transporte comum de /v1/tablet/.
//
// - O servidor resolve filial, mesa e comanda pela credencial (cookie HttpOnly); o tablet envia só o
//   id do atendimento que está vendo (para recusar envio atrasado de um atendimento anterior).
// - POST /v1/tablet/orders/submissions é idempotente pela chave: 201 no primeiro envio, 200 no reenvio.
// - Falha de rede ou 5xx depois de enviar não significa que falhou: consultar GET .../{key}.
import { ApiError } from "../../shared/api/client";
import type { FetchLike } from "../../shared/api/client";
import { createTabletTransport } from "../terminals/api";
import type { PriceChange, SubmissionBody } from "./cart";

/**
 * Projeção pública de preparo. O servidor agrega a produção sem expor setor, funcionário, motivo
 * ou histórico interno; o tablet apenas apresenta o rótulo correspondente.
 */
export type ProductionStatus = "received" | "awaiting_preparation" | "preparing" | "ready" |
  "partially_delivered" | "delivered" | "cancelled";

/** Item do consumo da mesa (do tablet e do atendente), sem cancelados. */
export type AttendanceItem = {
  id: string; parent_item_id: string | null; kind: string; description: string; quantity: number;
  unit_price_cents: number; total_cents: number; note: string | null; status: "pending" | "sent";
  origin: "staff" | "tablet"; created_at: string;
  production_status?: ProductionStatus; delivered_quantity?: number;
};

/** Comanda da mesa com os totais oficiais do servidor (Fase 9.5); o tablet não calcula a conta. */
export type Attendance = {
  id: string; number: number; status: "open" | "closing"; opened_at: string;
  subtotal_cents: number; service_fee_cents: number; discount_cents: number; total_cents: number;
  paid_cents: number; balance_cents: number; items: AttendanceItem[];
  production_status?: ProductionStatus;
};

export type ServiceKind = "waiter" | "bill" | "help";
export type ServiceRequest = {
  id: string; kind: ServiceKind; status: "pending" | "acknowledged" | "resolved" | "cancelled";
  attendance_id: string | null; created_at: string; acknowledged_at: string | null;
};

/**
 * GET /v1/tablet/attendance: comanda (ou null) e chamados abertos da mesa. self_open: sem comanda, o
 * primeiro envio abre a mesa (autoatendimento ligado na filial).
 */
export type TableState = {
  attendance: Attendance | null; requests: ServiceRequest[]; self_open?: boolean;
  /** A filial tem cartões-comanda: pedir e pedir a conta exigem o código do cartão. */
  tab_code_required?: boolean;
};

/** Conferência do código digitado (POST /v1/tablet/tab-cards/check): só o estado e as sugestões. */
export type TabCodeCheck = { state: "free" | "in_use" | "inactive" | "unknown"; code?: string; suggestions: string[] };

export type SubmittedItem = {
  id: string; parent_item_id: string | null; kind: string; description: string; quantity: number;
  unit_price_cents: number; total_cents: number; note: string | null; status: string;
};
export type Submission = {
  id: string; idempotency_key: string; attendance_id: string; order_number: number; tab_name?: string; total_cents: number;
  created_at: string; replayed: boolean; items: SubmittedItem[];
};

export const attendancePath = "/v1/tablet/attendance";
export const submissionsPath = "/v1/tablet/orders/submissions";
export const attendanceQueryKey = ["tablet", "attendance"] as const;
export const serviceRequestsPath = "/v1/tablet/service-requests";

/**
 * Intervalo da consulta do atendimento: 15 s; com falhas seguidas dobra até 2 min (o servidor ou a
 * rede fora do ar não recebem uma enxurrada de tablets). Com a tela em segundo plano o TanStack
 * Query não consulta (refetchIntervalInBackground falso).
 */
export function pollDelay(failures: number): number {
  return Math.min(15_000 * 2 ** Math.max(0, failures), 120_000);
}

/** Recusa do envio com detalhes: linha (422 + item_index) ou mudança de preço (409 + items). */
export class SubmissionError extends ApiError {
  constructor(status: number, code: string, readonly itemIndex?: number, readonly priceChanges?: PriceChange[]) {
    super(status, code);
    this.name = "SubmissionError";
  }
}

/** Resultado incerto (rede caiu, timeout, servidor indisponível): o pedido pode ter sido gravado. */
export function isUncertain(error: unknown): boolean {
  return error instanceof ApiError && (error.status === 0 || error.status >= 500);
}

/** Uma das comandas abertas da mesa (nome e número; sem valores, a mesa é compartilhada). */
export type TableTab = { attendance_id: string; order_number: number; name: string | null; current: boolean };
export type TableTabs = { self_open: boolean; data: TableTab[] };
export const tabsQueryKey = ["tablet", "tabs"] as const;
export const tabLabel = (tab: TableTab): string => tab.name ?? `Comanda ${tab.order_number}`;

export function createCartApi(fetchFn: FetchLike, baseUrl = "") {
  const { send, getJson, failure } = createTabletTransport(fetchFn, baseUrl);
  return {
    /** tabCode: consulta a comanda do cartão informado (filial com cartões); sem ele a mesa não tem comanda. */
    async tableState(signal?: AbortSignal, tabCode?: string): Promise<TableState> {
      const path = tabCode ? `${attendancePath}?tab_code=${encodeURIComponent(tabCode)}` : attendancePath;
      const state = await getJson<TableState>(path, signal);
      return {
        attendance: state.attendance, requests: state.requests ?? [], self_open: state.self_open === true,
        tab_code_required: state.tab_code_required === true,
      };
    },
    /** Confere o código antes de enviar: livre, em uso, inativo ou desconhecido (com sugestões). */
    async checkTabCode(code: string): Promise<TabCodeCheck> {
      const response = await send("POST", "/v1/tablet/tab-cards/check", { code });
      if (response.status !== 200) throw await failure(response);
      const check = (await response.json()) as TabCodeCheck;
      return { ...check, suggestions: check.suggestions ?? [] };
    },
    /** Chamado da mesa: 201 novo; 200 o já aberto do mesmo tipo. attendanceId: o atendimento visto. */
    async callService(kind: ServiceKind, attendanceId: string | null, tabCode?: string): Promise<ServiceRequest> {
      const response = await send("POST", serviceRequestsPath,
        tabCode ? { kind, attendance_id: null, tab_code: tabCode } : { kind, attendance_id: attendanceId });
      if (response.status !== 200 && response.status !== 201) throw await failure(response);
      return (await response.json()) as ServiceRequest;
    },
    tabs(signal?: AbortSignal): Promise<TableTabs> {
      return getJson<TableTabs>("/v1/tablet/tabs", signal);
    },
    /** Abre outra comanda na mesa; pin só quando a filial não permite ao consumidor abrir. */
    async openTab(name: string, pin?: string): Promise<void> {
      const response = await send("POST", "/v1/tablet/tabs", pin ? { name, pin } : { name });
      if (response.status !== 201) throw await failure(response);
    },
    async selectTab(attendanceId: string): Promise<void> {
      if (!/^[0-9a-f-]{36}$/.test(attendanceId)) throw new RangeError("Comanda inválida.");
      const response = await send("POST", `/v1/tablet/tabs/${attendanceId}/select`, {});
      if (response.status !== 200) throw await failure(response);
    },
    async cancelService(id: string): Promise<ServiceRequest> {
      if (!/^[0-9a-f-]{36}$/.test(id)) throw new RangeError("Chamado inválido.");
      const response = await send("POST", `${serviceRequestsPath}/${id}/cancel`, {});
      if (response.status !== 200) throw await failure(response);
      return (await response.json()) as ServiceRequest;
    },
    async submit(body: SubmissionBody, signal?: AbortSignal): Promise<Submission> {
      const response = await send("POST", submissionsPath, body, signal);
      if (response.status === 200 || response.status === 201) return (await response.json()) as Submission;
      let payload: { error?: string; item_index?: number; items?: PriceChange[] } = {};
      try { payload = await response.json(); } catch { /* corpo não JSON */ }
      throw new SubmissionError(response.status, payload.error ?? `http_${response.status}`, payload.item_index,
        payload.items);
    },
    /** Envio já registrado com esta chave? null = não chegou ao servidor (pode reenviar a mesma chave). */
    async submission(key: string, signal?: AbortSignal): Promise<Submission | null> {
      if (!/^[A-Za-z0-9-]{16,64}$/.test(key)) throw new RangeError("Chave inválida.");
      try {
        return await getJson<Submission>(`${submissionsPath}/${key}`, signal);
      } catch (error) {
        if (error instanceof ApiError && error.status === 404) return null;
        throw error;
      }
    },
  };
}

export type CartApi = ReturnType<typeof createCartApi>;

export type SendOutcome =
  | { kind: "sent"; submission: Submission }
  | { kind: "price_changed"; changes: PriceChange[] }
  | { kind: "rejected"; error: SubmissionError | ApiError }
  | { kind: "uncertain"; error: ApiError };

/**
 * Envia e, se a resposta se perder (rede/5xx), confirma pela chave antes de dizer que falhou. Nunca
 * declara sucesso sem 200/201 do POST ou o registro encontrado pelo GET.
 */
export async function sendCart(api: CartApi, body: SubmissionBody): Promise<SendOutcome> {
  try {
    return { kind: "sent", submission: await api.submit(body) };
  } catch (error) {
    if (error instanceof SubmissionError && error.code === "price_changed")
      return { kind: "price_changed", changes: error.priceChanges ?? [] };
    if (!isUncertain(error)) return { kind: "rejected", error: error as ApiError };
    try {
      const found = await api.submission(body.idempotency_key);
      if (found) return { kind: "sent", submission: found };
    } catch { /* continua incerto */ }
    return { kind: "uncertain", error: error as ApiError };
  }
}

/**
 * Por que a mesa não pode pedir agora ('' = pode). Sem comanda, só pede se a filial permite que o
 * primeiro envio abra a mesa (selfOpen); senão o funcionário abre.
 */
export function orderBlocker(attendance: Pick<Attendance, "status"> | null | undefined, selfOpen = false,
  codeRequired = false): string {
  if (attendance === undefined) return "Verificando o atendimento da mesa...";
  // Com cartões, a comanda é a do código informado ao enviar: a mesa não precisa estar aberta.
  if (attendance === null)
    return selfOpen || codeRequired ? "" : "A mesa ainda não foi aberta. Chame o atendente para começar o seu pedido.";
  if (attendance.status !== "open")
    return "A conta desta mesa está em fechamento. Para pedir mais, chame o atendente.";
  return "";
}

const messages: Record<string, string> = {
  attendance_closed: "A conta desta mesa está em fechamento. Para pedir mais, chame o atendente.",
  attendance_changed: "O atendimento desta mesa foi encerrado. Chame o atendente para abrir a mesa.",
  product_not_in_menu: "Este produto não está mais disponível. Remova-o do pedido para continuar.",
  product_without_price: "Este produto não está mais disponível. Remova-o do pedido para continuar.",
  flavor_without_price: "Um dos sabores escolhidos não está mais disponível. Edite o item.",
  idempotency_key_reused: "O pedido mudou durante o envio. Confira os itens e envie de novo.",
  database_busy: "O sistema está ocupado. Tente enviar novamente.",
  attendance_required: "A conta só pode ser pedida com a mesa aberta. Chame o atendente.",
  service_request_not_pending: "O garçom já viu o seu chamado e está a caminho.",
  tab_card_unknown: "Não encontramos esta comanda. Confira o código impresso no cartão.",
  tab_card_inactive: "Esta comanda não está disponível. Chame o atendente.",
  "required_field:tab_code": "Informe o código da sua comanda.",
};

/** Mensagem ao consumidor para uma recusa do envio. */
export function submissionMessage(error: ApiError): string {
  if (error.status === 0) return "Sem conexão com o servidor. Seu pedido continua aqui; tente novamente.";
  if (error.code in messages) return messages[error.code];
  if (error.code.startsWith("option_group_limits") || error.code.startsWith("invalid_reference:option") ||
    error.code === "duplicate_option" || error.code === "multiple_flavor_groups")
    return "As opções deste item mudaram. Edite o item e escolha de novo.";
  if (error.status === 422) return "Um item do pedido não pôde ser aceito. Revise o item destacado.";
  return "Não foi possível enviar o pedido. Tente novamente ou chame o atendente.";
}
