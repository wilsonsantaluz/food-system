import CssBaseline from "@mui/material/CssBaseline";
import { ThemeProvider } from "@mui/material/styles";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { useMemo, useState } from "react";
import { apiBaseUrl, createApi } from "../../shared/api/client";
import { createAdminTheme } from "../../shared/theme/adminTheme";
import { useThemePreference } from "../../shared/theme/useThemePreference";
import { LoginPage } from "../operations/LoginPage";
import { OperationsAuthProvider, useOperationsAuth } from "../operations/AuthContext";
import { ImplantacaoPage } from "./ImplantacaoPage";

function Gate({ theme, onToggleTheme }: { theme: "light" | "dark"; onToggleTheme: () => void }) {
  const auth = useOperationsAuth();
  if (auth.status !== "ready" || !auth.contexts) {
    return <LoginPage theme={theme} onToggleTheme={onToggleTheme} />;
  }
  return <ImplantacaoPage theme={theme} onToggleTheme={onToggleTheme} />;
}

/** Módulo de implantação (/implantacao): só o administrador da instalação; pode ser revisitado. */
export default function SetupWizardApp() {
  const [queryClient] = useState(() => new QueryClient({
    defaultOptions: { queries: { staleTime: 5_000, refetchOnWindowFocus: false } },
  }));
  const [theme, toggleTheme] = useThemePreference();
  const muiTheme = useMemo(() => createAdminTheme(theme), [theme]);
  const api = useMemo(() => createApi(window.fetch.bind(window),
    apiBaseUrl(import.meta.env.VITE_API_BASE_URL)), []);
  return <QueryClientProvider client={queryClient}>
    <ThemeProvider theme={muiTheme}>
      <CssBaseline enableColorScheme />
      <OperationsAuthProvider api={api} allowEmpty>
        <Gate theme={theme} onToggleTheme={toggleTheme} />
      </OperationsAuthProvider>
    </ThemeProvider>
  </QueryClientProvider>;
}
