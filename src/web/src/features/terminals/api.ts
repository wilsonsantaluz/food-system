// Identidade do terminal de autoatendimento (tablet fixo de uma mesa), Fase 9.2.
//
// - Rotas do autoatendimento ficam sob /v1/tablet/ (allowlist simples no proxy do Vite).
// - A credencial do aparelho é um cookie HttpOnly emitido no pareamento; o React nunca vê o
//   segredo: as chamadas usam credentials "same-origin" e nenhum token.
// - O servidor resolve empresa, filial e mesa pela credencial; o tablet nunca envia ids.
// - Escritas levam o cabeçalho X-RhemAlice-Terminal (proteção CSRF exigida pela API).
import { ApiError } from "../../shared/api/client";
import type { FetchLike } from "../../shared/api/client";

export type TerminalIdentity = {
  terminal_id: string;
  name: string;
  company: { id: string; name: string; logo_url: string | null };
  establishment: { id: string; name: string };
  // Fase 9.7: null enquanto o garçom não inicia o atendimento (terminal da filial).
  table: { id: string; identification: string; room_name: string } | null;
  employee_name?: string | null;
};

/** Sessão temporária de mesa iniciada pelo garçom (Fase 9.7). */
export type TabletSession = {
  id: string; attendance_id: string; order_number: number; status: "open" | "closing"; opened_at: string;
  employee: { id: string; name: string };
  table: { id: string; identification: string; room_name: string };
};

/** required: o garçom precisa informar PIN e código da mesa antes de usar o tablet. */
export type SessionStatus = { session: TabletSession | null; required: boolean };

/** Resultado da consulta: pareado ou não pareado (sem credencial ou revogada). */
export type TerminalStatus = { paired: true; identity: TerminalIdentity } | { paired: false };

export const terminalPath = "/v1/tablet/terminal";
export const pairingPath = "/v1/tablet/pairing";
export const sessionPath = "/v1/tablet/session";
export const csrfHeader = "X-RhemAlice-Terminal";

/** Aceita o código com ou sem hífen/espaços; devolve 'ABCD-EFGH' para exibição no campo. */
export function formatPairingInput(text: string): string {
  const clean = text.toUpperCase().replace(/[^A-Z0-9]/g, "").slice(0, 8);
  return clean.length > 4 ? `${clean.slice(0, 4)}-${clean.slice(4)}` : clean;
}

/** Código curto da mesa (Fase 9.7): 6 caracteres sem ambíguos, exibidos como 'ABC-DEF'. */
export function formatTableCodeInput(text: string): string {
  const clean = text.toUpperCase().replace(/[^A-Z0-9]/g, "").slice(0, 6);
  return clean.length > 3 ? `${clean.slice(0, 3)}-${clean.slice(3)}` : clean;
}

/**
 * Transporte comum das rotas /v1/tablet/: cookie same-origin, sem token, sem cache HTTP, CSRF nas
 * escritas. Usado pela identidade (aqui) e pelo cardápio (features/menu).
 */
export function createTabletTransport(fetchFn: FetchLike, baseUrl = "") {
  async function send(method: string, path: string, body?: unknown, signal?: AbortSignal): Promise<Response> {
    const headers: Record<string, string> = { Accept: "application/json" };
    if (method !== "GET") headers[csrfHeader] = "1";
    if (body !== undefined) headers["Content-Type"] = "application/json";
    try {
      return await fetchFn(baseUrl + path, {
        method, headers, signal, body: body === undefined ? undefined : JSON.stringify(body),
        credentials: "same-origin", cache: "no-store", redirect: "error",
      });
    } catch (error) {
      if (error instanceof DOMException && error.name === "AbortError") throw error;
      throw new ApiError(0, "offline");
    }
  }
  async function failure(response: Response): Promise<ApiError> {
    let code = `http_${response.status}`;
    try { code = ((await response.json()) as { error?: string }).error ?? code; } catch { /* corpo não JSON */ }
    return new ApiError(response.status, code, Number(response.headers.get("Retry-After") ?? "") || undefined);
  }
  /** GET que exige 200; qualquer outro status vira ApiError com o código da API. */
  async function getJson<T>(path: string, signal?: AbortSignal): Promise<T> {
    const response = await send("GET", path, undefined, signal);
    if (response.status !== 200) throw await failure(response);
    return (await response.json()) as T;
  }
  /** URLs relativas devolvidas pela API (logotipo, fotos) ganham o prefixo da API em outra origem. */
  const url = (path: string | null): string | null => path && path.startsWith("/") ? baseUrl + path : path;
  return { send, failure, getJson, url };
}

export function createTerminalApi(fetchFn: FetchLike, baseUrl = "") {
  const { send, failure, getJson, url } = createTabletTransport(fetchFn, baseUrl);
  // O logotipo vem do servidor pela mesma credencial (rota relativa); com API em outra origem, prefixa.
  const resolve = (identity: TerminalIdentity): TerminalIdentity =>
    ({ ...identity, company: { ...identity.company, logo_url: url(identity.company.logo_url) } });
  return {
    async current(signal?: AbortSignal): Promise<TerminalStatus> {
      const response = await send("GET", terminalPath, undefined, signal);
      // 401: sem credencial ou revogada (o servidor também apaga o cookie). 404: rota ausente.
      if (response.status === 401 || response.status === 404) return { paired: false };
      if (response.status !== 200) throw await failure(response);
      return { paired: true, identity: resolve((await response.json()) as TerminalIdentity) };
    },
    /** Consome o código de uso único; o servidor grava o cookie HttpOnly e devolve a mesa autorizada. */
    async pair(code: string): Promise<TerminalIdentity> {
      const response = await send("POST", pairingPath, { code: code.trim() });
      if (response.status !== 201) throw await failure(response);
      return resolve((await response.json()) as TerminalIdentity);
    },
    /** Fase 9.7: sessão ativa do terminal e se o garçom precisa iniciá-la. */
    async session(signal?: AbortSignal): Promise<SessionStatus> {
      const status = await getJson<SessionStatus>(sessionPath, signal);
      return { session: status.session ?? null, required: status.required === true };
    },
    /** Início do atendimento pelo garçom: PIN individual + código curto da mesa. */
    async startSession(pin: string, tableCode: string): Promise<TabletSession> {
      const response = await send("POST", sessionPath, { pin, table_code: tableCode });
      if (response.status !== 200 && response.status !== 201) throw await failure(response);
      return ((await response.json()) as { session: TabletSession }).session;
    },
  };
}

export type TerminalApi = ReturnType<typeof createTerminalApi>;
