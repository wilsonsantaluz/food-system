import { useQuery, useQueryClient } from "@tanstack/react-query";
import { createContext, useContext, useEffect, useMemo, useReducer, useRef, useState } from "react";
import type { Dispatch, ReactNode } from "react";
import { useActivity } from "../pwa/updatePolicy";
import { ApiError } from "../../shared/api/client";
import { attendanceQueryKey, pollDelay } from "./api";
import type { Attendance, CartApi, ServiceRequest } from "./api";
import { cartReducer, emptyCart } from "./cart";
import type { CartAction, CartState } from "./cart";

// Carrinho da mesa (Fase 9.4): fica acima das rotas do tablet, então sobrevive à navegação interna
// (cardápio, carrinho, conta), mas só em memória: recarregar a página ou trocar de atendimento o
// esvazia. O atendimento (comanda aberta pelo funcionário) é consultado a cada 15 s e ao voltar o
// foco; se terminar ou mudar, o carrinho não passa para a próxima pessoa da mesa.
// Fase 9.5: a mesma consulta traz o consumo, os totais oficiais e os chamados abertos; com falhas
// seguidas o intervalo dobra até 2 min e em segundo plano não há consulta. O fim do atendimento
// incrementa `ended` (as telas voltam às boas-vindas).

export type CartContextValue = {
  state: CartState;
  dispatch: Dispatch<CartAction>;
  api: CartApi;
  /** undefined = ainda sem resposta do servidor; null = mesa sem comanda aberta. */
  attendance: Attendance | null | undefined;
  requests: ServiceRequest[];
  /** Sem comanda, o primeiro envio do tablet abre a mesa (configuração da filial). */
  selfOpen: boolean;
  /** A filial usa cartões-comanda: o código é pedido ao enviar o pedido e ao pedir a conta. */
  codeRequired: boolean;
  /** Muda a cada atendimento encerrado ou trocado (as telas voltam às boas-vindas). */
  ended: number;
  refreshAttendance: () => void;
  notice: string;
  clearNotice: () => void;
  /** Troca ou abre comanda da mesa: cada uma mantém o próprio carrinho. */
  switchTab: (change: () => Promise<unknown>) => Promise<void>;
};

const CartContext = createContext<CartContextValue | null>(null);

export function useCart(): CartContextValue {
  const value = useContext(CartContext);
  if (!value) throw new Error("useCart fora do CartProvider.");
  return value;
}

export function CartProvider({ api, enabled, onDenied, children }: {
  api: CartApi; enabled: boolean; onDenied: () => void; children: ReactNode;
}) {
  const [state, dispatch] = useReducer(cartReducer, emptyCart);
  const [notice, setNotice] = useState("");
  const [ended, setEnded] = useState(0);
  const queryClient = useQueryClient();
  // Carrinhos das outras comandas da mesa e a marca de troca pedida nesta tela (não é encerramento).
  const carts = useRef(new Map<string, CartState>());
  const switching = useRef(false);
  const attendance = useQuery({
    queryKey: attendanceQueryKey,
    queryFn: ({ signal }) => api.tableState(signal),
    refetchInterval: query => pollDelay(query.state.fetchFailureCount),
    refetchIntervalInBackground: false,
    enabled,
    retry: (count, error) => error instanceof ApiError && error.status === 0 && count < 2,
  });
  const denied = attendance.error instanceof ApiError && attendance.error.status === 401;
  useEffect(() => { if (denied) onDenied(); }, [denied, onDenied]);

  // Só uma resposta do servidor muda o vínculo: data guarda a última resposta válida (uma falha de
  // rede depois dela não esvazia o carrinho nem bloqueia o pedido).
  const currentId = attendance.data === undefined ? undefined : attendance.data.attendance?.id ?? null;
  useEffect(() => {
    if (currentId === undefined || currentId === state.attendanceId) return;
    const saved = currentId === null ? undefined : carts.current.get(currentId);
    if (switching.current) {
      switching.current = false;
      if (state.attendanceId !== null) carts.current.set(state.attendanceId, state);
      dispatch({ type: "restore", state: saved ?? { ...emptyCart, attendanceId: currentId } });
      return;
    }
    if (currentId === null) carts.current.clear();
    if (state.attendanceId !== null) {
      setNotice(state.lines.length > 0
        ? "O atendimento anterior desta mesa foi encerrado. Os itens não enviados foram descartados."
        : "Atendimento encerrado. Obrigado pela visita!");
      setEnded(count => count + 1);
    }
    dispatch(saved ? { type: "restore", state: saved } : { type: "attendance", attendanceId: currentId });
  }, [currentId, state]);

  // A atualização automática da PWA espera enquanto houver itens no carrinho.
  useActivity("cart", state.lines.length > 0);

  const value = useMemo<CartContextValue>(() => ({
    state, dispatch, api,
    attendance: attendance.data === undefined ? undefined : attendance.data.attendance,
    requests: attendance.data?.requests ?? [],
    selfOpen: attendance.data?.self_open === true,
    codeRequired: attendance.data?.tab_code_required === true,
    ended,
    refreshAttendance: () => void queryClient.invalidateQueries({ queryKey: attendanceQueryKey }),
    notice, clearNotice: () => setNotice(""),
    switchTab: async change => {
      switching.current = true;
      try {
        await change();
      } catch (error) {
        switching.current = false;
        throw error;
      }
      await queryClient.invalidateQueries({ queryKey: ["tablet"] });
    },
  }), [state, api, attendance.data, ended, queryClient, notice]);
  return <CartContext.Provider value={value}>{children}</CartContext.Provider>;
}
