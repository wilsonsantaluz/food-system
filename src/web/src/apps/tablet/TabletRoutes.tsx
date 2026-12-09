import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useCallback, useEffect, useRef, useState } from "react";
import type { ReactNode } from "react";
import { Navigate, Route, Routes, useLocation, useNavigate } from "react-router-dom";
import { shouldApplyUpdate, useActivity, useActivityBusy, useIdleMs } from "../../features/pwa/updatePolicy";
import type { PwaUpdate } from "../../features/pwa/usePwaUpdate";
import type { InstallPrompt } from "../../features/pwa/useInstallPrompt";
import type { TabletMenuApi } from "../../features/menu/api";
import type { CartApi } from "../../features/cart/api";
import { attendanceQueryKey } from "../../features/cart/api";
import { cartCount } from "../../features/cart/cart";
import { CartProvider, useCart } from "../../features/cart/CartContext";
import type { TerminalApi, TerminalIdentity, TerminalStatus } from "../../features/terminals/api";
import { ApiError } from "../../shared/api/client";
import { useOnlineStatus } from "../../shared/hooks/useOnlineStatus";
import type { Theme } from "../../shared/theme/preference";
import { IdentifyPage } from "./IdentifyPage";
import { PairPage } from "./PairPage";
import { StartPage } from "./StartPage";
import { BillPage, OrdersPage, ServiceDialog, ServicePage } from "./AttendancePages";
import { CartPage } from "./CartPage";
import { MenuPage } from "./MenuPage";
import { sessionQueryKey, terminalQueryKey } from "./queryKeys";
import { StatusScreen } from "./StatusScreen";
import { TabsButton } from "./TabsButton";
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
      navigate("/tablet", { replace: true });
    },
  });
  // Fase 9.7: sessão temporária de mesa. Sem terminal com mesa fixa, o garçom precisa iniciar.
  const session = useQuery({
    queryKey: sessionQueryKey,
    queryFn: ({ signal }) => terminalApi.session(signal),
    enabled: terminal.data?.paired === true,
    refetchInterval: 15_000,
    retry: (count, error) => error instanceof ApiError && error.status === 0 && count < 2,
  });
  const starting = useMutation({
    mutationFn: ({ pin, code }: { pin: string; code: string }) => terminalApi.startSession(pin, code),
    onSuccess: async session => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: sessionQueryKey }),
        queryClient.invalidateQueries({ queryKey: terminalQueryKey }),
        queryClient.invalidateQueries({ queryKey: attendanceQueryKey }),
      ]);
      // Fase 9.9: uma única etapa opcional de CPF por atendimento.
      const identified = session.customer_identified || session.customer_skipped;
      navigate(identified ? "/tablet/menu" : "/tablet/identify", { replace: true });
    },
    onError: error => {
      // Credencial revogada enquanto o garçom iniciava: volta ao pareamento.
      if (error instanceof ApiError && error.status === 401)
        void queryClient.invalidateQueries({ queryKey: terminalQueryKey });
    },
  });
  // CPF opcional: o servidor decide se associa o cliente; o tablet nunca guarda o CPF.
  const identifying = useMutation({
    mutationFn: async (cpf: string) => {
      const found = await terminalApi.identify(cpf);
      // CPF desconhecido segue sem identificação e não cria cadastro fictício.
      if (!found) await terminalApi.skipCustomer();
      return found;
    },
    onSuccess: async () => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: sessionQueryKey }),
        queryClient.invalidateQueries({ queryKey: attendanceQueryKey }),
      ]);
      navigate("/tablet/menu", { replace: true });
    },
  });
  const skipping = useMutation({
    mutationFn: () => terminalApi.skipCustomer(),
    onSuccess: async () => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: sessionQueryKey }),
        queryClient.invalidateQueries({ queryKey: attendanceQueryKey }),
      ]);
      navigate("/tablet/menu", { replace: true });
    },
  });
  useActivity("pairing", pairing.isPending);
  useActivity("pairing", starting.isPending);
  useActivity("pairing", identifying.isPending);
  useActivity("pairing", skipping.isPending);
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
  // Terminal sem mesa fixa: espera a sessão antes de decidir entre início e cardápio.
  if (identity && identity.table === null && session.isPending)
    return <StatusScreen state="loading" title="Verificando o atendimento" />;
  if (identity && identity.table === null && session.isError && !session.data)
    return <StatusScreen state="error" onRetry={() => void session.refetch()}
      title="Não foi possível verificar o atendimento">{session.error.message}</StatusScreen>;
  const activeSession = session.data?.session ?? null;
  const table = activeSession?.table ?? identity?.table ?? null;
  const employeeName = activeSession?.employee.name ?? identity?.employee_name ?? "";
  const needsStart = identity !== null && session.data?.required === true && activeSession === null;
  const needsIdentification = activeSession !== null && !activeSession.customer_identified &&
    !activeSession.customer_skipped;
  const shell = (content: ReactNode) => identity
    ? <CartShell identity={identity} table={table} employeeName={employeeName} path={location.pathname} online={online}
        theme={theme} onToggleTheme={onToggleTheme} onNavigate={path => navigate(path)} serviceOpen={serviceOpen}
        onServiceOpen={setServiceOpen} terminalApi={terminalApi}>
        {content}
      </CartShell>
    : <Navigate to="/tablet/pair" replace />;
  const pairingState = {
    pending: pairing.isPending,
    error: pairing.error ? pairing.error.message : "",
    submit: (code: string) => pairing.mutate(code),
  };
  const startState = {
    pending: starting.isPending,
    // A tela de início traduz o código da API (invalid_credentials, limite, transporte, rede).
    error: starting.error ? (starting.error instanceof ApiError ? starting.error.code : starting.error.message) : "",
    submit: (pin: string, code: string) => starting.mutate({ pin, code }),
  };
  const identifyState = {
    pending: identifying.isPending,
    skipping: skipping.isPending,
    error: identifying.error
      ? (identifying.error instanceof ApiError ? identifying.error.code : identifying.error.message)
      : skipping.error ? (skipping.error instanceof ApiError ? skipping.error.code : skipping.error.message) : "",
    submit: (cpf: string) => identifying.mutate(cpf),
    skip: () => skipping.mutate(),
  };
  const guarded = (content: ReactNode) => needsStart ? <Navigate to="/tablet/start" replace />
    : needsIdentification ? <Navigate to="/tablet/identify" replace />
    : shell(content);

  // Fase 9.4: o carrinho fica acima das rotas (sobrevive à navegação interna), só em memória.
  return <CartProvider api={cartApi} enabled={identity !== null} onDenied={denied}>
   <Routes>
    <Route index element={<Navigate to={identity
      ? (needsStart ? "/tablet/start" : needsIdentification ? "/tablet/identify" : "/tablet/menu")
      : "/tablet/pair"} replace />} />
    <Route path="pair" element={identity ? <Navigate to="/tablet" replace />
      : <PairPage online={online} install={install} version={version} pairing={pairingState} />} />
    <Route path="start" element={!identity ? <Navigate to="/tablet/pair" replace />
      : !needsStart ? <Navigate to={needsIdentification ? "/tablet/identify" : "/tablet/menu"} replace />
      : <StartPage online={online} start={startState} />} />
    <Route path="identify" element={!identity ? <Navigate to="/tablet/pair" replace />
      : needsStart ? <Navigate to="/tablet/start" replace />
      : !needsIdentification ? <Navigate to="/tablet/menu" replace />
      : <IdentifyPage online={online} state={identifyState} />} />
    <Route path="menu" element={guarded(<MenuPage menuApi={menuApi} onOpenCart={() => navigate("/tablet/cart")}
      onCallService={() => setServiceOpen(true)} table={table?.identification ?? ""} />)} />
    <Route path="cart" element={guarded(<CartPage menuApi={menuApi} onMenu={() => navigate("/tablet/menu")}
      onOrders={() => navigate("/tablet/orders")} />)} />
    <Route path="orders" element={guarded(<OrdersPage onMenu={() => navigate("/tablet/menu")} />)} />
    <Route path="service" element={guarded(<ServicePage />)} />
    <Route path="bill" element={guarded(<BillPage onMenu={() => navigate("/tablet/menu")} />)} />
    <Route path="*" element={<Navigate to="/tablet" replace />} />
   </Routes>
  </CartProvider>;
}

/**
 * Moldura com o contador do carrinho, o botão de chamados e o painel "Atendimento". Quando o
 * atendimento termina (ou muda), volta às boas-vindas (cardápio) com o aviso de encerramento.
 */
function CartShell({ serviceOpen, onServiceOpen, terminalApi, ...props }: Omit<Parameters<typeof TabletShell>[0],
  "cartCount" | "openRequests" | "onService" | "tabs"> & { terminalApi: TerminalApi; serviceOpen: boolean; onServiceOpen: (open: boolean) => void }) {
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
      onService={() => onServiceOpen(true)} tabs={cart.attendance ? <TabsButton switchTable={(pin, code) => terminalApi.startSession(pin, code)} /> : null} />
    {serviceOpen && <ServiceDialog onClose={() => onServiceOpen(false)} />}
  </>;
}
