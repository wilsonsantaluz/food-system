import CssBaseline from "@mui/material/CssBaseline";
import { ThemeProvider } from "@mui/material/styles";
import GlobalStyles from "@mui/material/GlobalStyles";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { useCallback, useEffect, useMemo, useState } from "react";
import { usePwaUpdate } from "../../features/pwa/usePwaUpdate";
import { useInstallPrompt } from "../../features/pwa/useInstallPrompt";
import { createCartApi } from "../../features/cart/api";
import { createTabletMenuApi } from "../../features/menu/api";
import { createTerminalApi } from "../../features/terminals/api";
import { apiBaseUrl } from "../../shared/api/client";
import { createAppTheme } from "../../shared/theme/muiTheme";
import type { Theme } from "../../shared/theme/preference";
import { TabletRoutes } from "./TabletRoutes";

// Cache só em memória (sem persistência): nada de dados da mesa no armazenamento do tablet.
function createQueryClient() {
  return new QueryClient({ defaultOptions: { queries: { staleTime: 15_000, refetchOnWindowFocus: true } } });
}

/** App de autoatendimento da mesa (rotas /tablet/*). Visual independente do administrativo. */
export default function TabletApp() {
  const [queryClient] = useState(createQueryClient);
  // O tablet do cliente usa só o tema escuro (sem botão de tema); o claro segue nas telas do staff.
  const theme: Theme = "dark";
  const toggleTheme = useCallback(() => {}, []);
  useEffect(() => { document.documentElement.dataset.theme = "dark"; }, []);
  const muiTheme = useMemo(() => createAppTheme(theme), [theme]);
  const [terminalApi, menuApi, cartApi] = useMemo(() => {
    const fetchFn = window.fetch.bind(window);
    const baseUrl = apiBaseUrl(import.meta.env.VITE_API_BASE_URL);
    return [createTerminalApi(fetchFn, baseUrl), createTabletMenuApi(fetchFn, baseUrl),
      createCartApi(fetchFn, baseUrl)] as const;
  }, []);
  const update = usePwaUpdate();
  const install = useInstallPrompt();
  return <QueryClientProvider client={queryClient}>
    <ThemeProvider theme={muiTheme}>
      <CssBaseline enableColorScheme />
      {/* Celular (lado curto até ~520 px): a interface é desenhada para tablet; reduz tudo para caber. */}
      <GlobalStyles styles={{
        "@media (max-width: 520px), (max-height: 520px)": { "#root": { zoom: 0.78 } },
        "@media (max-height: 520px)": { "#root": { zoom: 0.68 } },
      }} />
      <TabletRoutes terminalApi={terminalApi} menuApi={menuApi} cartApi={cartApi} update={update} install={install}
        theme={theme} onToggleTheme={toggleTheme} version={__APP_VERSION__} />
    </ThemeProvider>
  </QueryClientProvider>;
}
