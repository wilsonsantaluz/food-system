// Identidade do terminal de autoatendimento (tablet fixo de uma mesa).
//
// Contrato planejado para a Fase 9.2 (docs/architecture/pwa-phase-handoff.md):
// - Todas as rotas do autoatendimento ficam sob /v1/tablet/ (allowlist simples no proxy).
// - A credencial do dispositivo é um cookie HttpOnly emitido no pareamento; o React nunca
//   vê o segredo, por isso as chamadas usam credentials "same-origin" e nenhum token.
// - O servidor resolve filial, mesa e comanda a partir dessa credencial; o cliente nunca
//   envia establishment_id/table_id para se identificar.
import { ApiError } from "../../shared/api/client";
import type { FetchLike } from "../../shared/api/client";

export type TerminalIdentity = {
  terminal_id: string;
  name: string;
  company: { id: string; name: string; logo_url: string | null };
  establishment: { id: string; name: string };
  table: { id: string; identification: string; room_name: string };
};

/** Resultado da consulta: pareado, não pareado (sem credencial/revogada) ou falha. */
export type TerminalStatus = { paired: true; identity: TerminalIdentity } | { paired: false };

export const terminalPath = "/v1/tablet/terminal";

export function createTerminalApi(fetchFn: FetchLike, baseUrl = "") {
  return {
    async current(signal?: AbortSignal): Promise<TerminalStatus> {
      let response: Response;
      try {
        response = await fetchFn(baseUrl + terminalPath, {
          method: "GET", headers: { Accept: "application/json" }, signal,
          credentials: "same-origin", cache: "no-store", redirect: "error",
        });
      } catch (error) {
        if (error instanceof DOMException && error.name === "AbortError") throw error;
        throw new ApiError(0, "offline");
      }
      // 401: sem credencial ou credencial revogada. 404: rota ainda não publicada no servidor.
      if (response.status === 401 || response.status === 404) return { paired: false };
      if (response.status !== 200) {
        let code = `http_${response.status}`;
        try { code = ((await response.json()) as { error?: string }).error ?? code; } catch { /* corpo não JSON */ }
        throw new ApiError(response.status, code);
      }
      return { paired: true, identity: (await response.json()) as TerminalIdentity };
    },
  };
}

export type TerminalApi = ReturnType<typeof createTerminalApi>;
