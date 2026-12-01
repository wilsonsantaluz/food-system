import { useQuery, useQueryClient } from "@tanstack/react-query";
import { createContext, useContext, useEffect, useMemo, useReducer, useState } from "react";
import type { Dispatch, ReactNode } from "react";
import { useActivity } from "../pwa/updatePolicy";
import { ApiError } from "../../shared/api/client";
import { attendanceQueryKey } from "./api";
import type { Attendance, CartApi } from "./api";
import { cartReducer, emptyCart } from "./cart";
import type { CartAction, CartState } from "./cart";

// Carrinho da mesa (Fase 9.4): fica acima das rotas do tablet, então sobrevive à navegação interna
// (cardápio, carrinho, conta), mas só em memória: recarregar a página ou trocar de atendimento o
// esvazia. O atendimento (comanda aberta pelo funcionário) é consultado a cada 15 s e ao voltar o
// foco; se terminar ou mudar, o carrinho não passa para a próxima pessoa da mesa.

export type CartContextValue = {
  state: CartState;
  dispatch: Dispatch<CartAction>;
  api: CartApi;
  /** undefined = ainda sem resposta do servidor; null = mesa sem comanda aberta. */
  attendance: Attendance | null | undefined;
  refreshAttendance: () => void;
  notice: string;
  clearNotice: () => void;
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
  const queryClient = useQueryClient();
  const attendance = useQuery({
    queryKey: attendanceQueryKey,
    queryFn: ({ signal }) => api.attendance(signal),
    refetchInterval: 15_000,
    enabled,
    retry: (count, error) => error instanceof ApiError && error.status === 0 && count < 2,
  });
  const denied = attendance.error instanceof ApiError && attendance.error.status === 401;
  useEffect(() => { if (denied) onDenied(); }, [denied, onDenied]);

  // Só uma resposta do servidor muda o vínculo: data guarda a última resposta válida (uma falha de
  // rede depois dela não esvazia o carrinho nem bloqueia o pedido).
  const currentId = attendance.data === undefined ? undefined : attendance.data?.id ?? null;
  useEffect(() => {
    if (currentId === undefined || currentId === state.attendanceId) return;
    if (state.attendanceId !== null && state.lines.length > 0)
      setNotice("O atendimento anterior desta mesa foi encerrado. Os itens não enviados foram descartados.");
    dispatch({ type: "attendance", attendanceId: currentId });
  }, [currentId, state.attendanceId, state.lines.length]);

  // A atualização automática da PWA espera enquanto houver itens no carrinho.
  useActivity("cart", state.lines.length > 0);

  const value = useMemo<CartContextValue>(() => ({
    state, dispatch, api,
    attendance: attendance.data,
    refreshAttendance: () => void queryClient.invalidateQueries({ queryKey: attendanceQueryKey }),
    notice, clearNotice: () => setNotice(""),
  }), [state, api, attendance.data, queryClient, notice]);
  return <CartContext.Provider value={value}>{children}</CartContext.Provider>;
}
