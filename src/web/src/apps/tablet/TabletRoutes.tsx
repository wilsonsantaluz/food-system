import Alert from "@mui/material/Alert";
import Button from "@mui/material/Button";
import Snackbar from "@mui/material/Snackbar";
import { useQuery } from "@tanstack/react-query";
import { useEffect } from "react";
import { Navigate, Route, Routes, useLocation, useNavigate } from "react-router-dom";
import type { PwaUpdate } from "../../features/pwa/usePwaUpdate";
import type { InstallPrompt } from "../../features/pwa/useInstallPrompt";
import type { TerminalApi, TerminalIdentity } from "../../features/terminals/api";
import { ApiError } from "../../shared/api/client";
import { useOnlineStatus } from "../../shared/hooks/useOnlineStatus";
import type { Theme } from "../../shared/theme/preference";
import { PairPage } from "./PairPage";
import { StatusScreen } from "./StatusScreen";
import { SectionPending, TabletShell } from "./TabletShell";

export const terminalQueryKey = ["tablet", "terminal"] as const;

export type TabletRoutesProps = {
  terminalApi: TerminalApi; update: PwaUpdate; install: InstallPrompt;
  theme: Theme; onToggleTheme: () => void; version: string;
};

/** Rotas /tablet/*: o atendimento só abre com terminal pareado; sem credencial vai para /tablet/pair. */
export function TabletRoutes({ terminalApi, update, install, theme, onToggleTheme, version }: TabletRoutesProps) {
  const online = useOnlineStatus();
  const location = useLocation();
  const navigate = useNavigate();
  // Revalida a identidade periodicamente: terminal revogado volta para o pareamento.
  const terminal = useQuery({
    queryKey: terminalQueryKey,
    queryFn: ({ signal }) => terminalApi.current(signal),
    refetchInterval: 60_000,
    // Falha de rede: duas tentativas rápidas e depois a tela "sem conexão" (que continua
    // tentando pelo refetchInterval e ao voltar a rede). Erro HTTP não é repetido.
    retry: (count, error) => error instanceof ApiError && error.status === 0 && count < 2,
    retryDelay: attempt => Math.min(1000 * 2 ** attempt, 5000),
  });
  const atRest = terminal.data?.paired === false;
  // Sem atendimento em andamento (tablet não pareado), a versão nova é aplicada sem perguntar.
  // A partir da Fase 9.4, também com o carrinho vazio e sem envio pendente.
  useEffect(() => { if (update.available && atRest) update.apply(); }, [update, atRest]);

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
  const shell = (title: string, text: string) => identity
    ? <TabletShell identity={identity} path={location.pathname} online={online} theme={theme}
        onToggleTheme={onToggleTheme} onNavigate={path => navigate(path)}>
        <SectionPending title={title}>{text}</SectionPending>
      </TabletShell>
    : <Navigate to="/tablet/pair" replace />;

  return <>
    <Routes>
      <Route index element={<Navigate to={identity ? "/tablet/menu" : "/tablet/pair"} replace />} />
      <Route path="pair" element={identity ? <Navigate to="/tablet/menu" replace />
        : <PairPage online={online} install={install} version={version} />} />
      <Route path="menu" element={shell("Cardápio", "O cardápio da mesa será exibido aqui.")} />
      <Route path="cart" element={shell("Seu pedido", "Os itens escolhidos aparecerão aqui antes do envio.")} />
      <Route path="orders" element={shell("Meus pedidos", "Os itens enviados para a cozinha aparecerão aqui.")} />
      <Route path="bill" element={shell("Minha conta", "O consumo e o total da conta aparecerão aqui.")} />
      <Route path="*" element={<Navigate to="/tablet" replace />} />
    </Routes>
    <Snackbar open={update.available && !atRest} anchorOrigin={{ vertical: "top", horizontal: "center" }}>
      <Alert severity="info" variant="filled" action={<>
        <Button color="inherit" onClick={update.dismiss}>Depois</Button>
        <Button color="inherit" onClick={update.apply}>Atualizar</Button></>}>
        Nova versão do aplicativo disponível.
      </Alert>
    </Snackbar>
  </>;
}
