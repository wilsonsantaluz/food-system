import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useCallback, useEffect, useRef, useState } from "react";
import type { ReactNode } from "react";
import { Navigate, Route, Routes, useLocation, useNavigate } from "react-router-dom";
import { shouldApplyUpdate, useActivity, useActivityBusy, useIdleMs } from "../../features/pwa/updatePolicy";
import type { PwaUpdate } from "../../features/pwa/usePwaUpdate";
import type { InstallPrompt } from "../../features/pwa/useInstallPrompt";
import type { TabletMenuApi } from "../../features/menu/api";
import type { CartApi } from "../../features/cart/api";
import { cartCount } from "../../features/cart/cart";
import { CartProvider, useCart } from "../../features/cart/CartContext";
import type { TerminalApi, TerminalIdentity, TerminalStatus } from "../../features/terminals/api";
import { ApiError } from "../../shared/api/client";
import { useOnlineStatus } from "../../shared/hooks/useOnlineStatus";
import type { Theme } from "../../shared/theme/preference";
import { PairPage } from "./PairPage";
import { BillPage, OrdersPage, ServiceDialog } from "./AttendancePages";
import { CartPage } from "./CartPage";
import { MenuPage } from "./MenuPage";
import { terminalQueryKey } from "./queryKeys";
import { StatusScreen } from "./StatusScreen";
import { TabletShell } from "./TabletShell";

export { terminalQueryKey };

export type TabletRoutesProps = {
  terminalApi: TerminalApi; menuApi: TabletMenuApi; cartApi: CartApi; update: PwaUpdate; install: InstallPrompt;
  theme: Theme; onToggleTheme: () => void; version: string;
};

/** Rotas /tablet/*: o atendimento só abre com terminal pareado; sem credencial vai para /tablet/pair. */
export function TabletRoutes({ terminalApi, menuApi, cartApi, update, install, theme, onToggleTheme, version }: TabletRoutesProps) {
  const online = useOnlineStatus();
  const location = useLocation();
  const navigate = useNavigate();
  const queryClient = useQueryClient();
  // A identidade é revalidada a cada minuto e ao voltar o foco/rede: terminal revogado volta ao
  // pareamento. A revogação vale no servidor já na próxima requisição, independente deste polling.
  const terminal = useQuery({
    queryKey: terminalQueryKey,
    queryFn: ({ signal }) => terminalApi.current(signal),
    refetchInterval: 60_000,
    // Falha de rede: duas tentativas rápidas e depois a tela "sem conexão" (que continua
    // tentando pelo refetchInterval e ao voltar a rede). Erro HTTP não é repetido.
    retry: (count, error) => error instanceof ApiError && error.status === 0 && count < 2,
    retryDelay: attempt => Math.min(1000 * 2 ** attempt, 5000),
  });
  const pairing = useMutation({
    mutationFn: (code: string) => terminalApi.pair(code),
    onSuccess: identity => {
      const status: TerminalStatus = { paired: true, identity };
      queryClient.setQueryData(terminalQueryKey, status);
      navigate("/tablet/menu", { replace: true });
    },
  });
  useActivity("pairing", pairing.isPending);
  // 401 nas rotas do atendimento: revalida a identidade (volta ao pareamento se foi revogada).
  const [serviceOpen, setServiceOpen] = useState(false);
  const denied = useCallback(() => void queryClient.invalidateQueries({ queryKey: terminalQueryKey }), [queryClient]);

  // Atualização sem o consumidor: só sem atividade em andamento (ver features/pwa/updatePolicy.ts).
  const busy = useActivityBusy();
  const idleMs = useIdleMs();
  const paired = terminal.data?.paired === true;
  const applied = useRef(false);
  useEffect(() => {
    if (applied.current || !shouldApplyUpdate({ available: update.available, paired, busy, idleMs })) return;
    applied.current = true;
    update.apply();
  }, [update, paired, busy, idleMs]);

  if (terminal.isPending)
    return <StatusScreen state="loading" title="Preparando o cardápio" />;
  if (terminal.isError && !terminal.data) {
    const offline = terminal.error instanceof ApiError && terminal.error.status === 0;
    return <StatusScreen state={offline ? "offline" : "error"} onRetry={() => void terminal.refetch()}
      title={offline ? "Sem conexão com o servidor" : "Não foi possível abrir o atendimento"}>
      {offline ? "Verifique a rede Wi-Fi do restaurante. O tablet tenta reconectar sozinho."
        : terminal.error.message}
    </StatusScreen>;
  }
  const identity: TerminalIdentity | null = terminal.data.paired ? terminal.data.identity : null;
  const shell = (content: ReactNode) => identity
    ? <CartShell identity={identity} path={location.pathname} online={online} theme={theme}
        onToggleTheme={onToggleTheme} onNavigate={path => navigate(path)} serviceOpen={serviceOpen}
        onServiceOpen={setServiceOpen}>
        {content}
      </CartShell>
    : <Navigate to="/tablet/pair" replace />;
  const pairingState = {
    pending: pairing.isPending,
    error: pairing.error ? pairing.error.message : "",
    submit: (code: string) => pairing.mutate(code),
  };

  // Fase 9.4: o carrinho fica acima das rotas (sobrevive à navegação interna), só em memória.
  return <CartProvider api={cartApi} enabled={identity !== null} onDenied={denied}>
   <Routes>
    <Route index element={<Navigate to={identity ? "/tablet/menu" : "/tablet/pair"} replace />} />
    <Route path="pair" element={identity ? <Navigate to="/tablet/menu" replace />
      : <PairPage online={online} install={install} version={version} pairing={pairingState} />} />
    <Route path="menu" element={shell(<MenuPage menuApi={menuApi} onOpenCart={() => navigate("/tablet/cart")}
      onCallService={() => setServiceOpen(true)} table={identity?.table.identification ?? ""} />)} />
    <Route path="cart" element={shell(<CartPage menuApi={menuApi} onMenu={() => navigate("/tablet/menu")} />)} />
    <Route path="orders" element={shell(<OrdersPage onMenu={() => navigate("/tablet/menu")} />)} />
    <Route path="bill" element={shell(<BillPage onMenu={() => navigate("/tablet/menu")} />)} />
    <Route path="*" element={<Navigate to="/tablet" replace />} />
   </Routes>
  </CartProvider>;
}

/**
 * Moldura com o contador do carrinho, o botão de chamados e o painel "Atendimento". Quando o
 * atendimento termina (ou muda), volta às boas-vindas (cardápio) com o aviso de encerramento.
 */
function CartShell({ serviceOpen, onServiceOpen, ...props }: Omit<Parameters<typeof TabletShell>[0],
  "cartCount" | "openRequests" | "onService"> & { serviceOpen: boolean; onServiceOpen: (open: boolean) => void }) {
  const cart = useCart();
  const navigate = useNavigate();
  const seen = useRef(cart.ended);
  useEffect(() => {
    if (cart.ended === seen.current) return;
    seen.current = cart.ended;
    if (props.path !== "/tablet/menu") navigate("/tablet/menu", { replace: true });
  }, [cart.ended, navigate, props.path]);
  return <>
    <TabletShell {...props} cartCount={cartCount(cart.state.lines)} openRequests={cart.requests.length}
      onService={() => onServiceOpen(true)} />
    {serviceOpen && <ServiceDialog onClose={() => onServiceOpen(false)} />}
  </>;
}
