import CssBaseline from "@mui/material/CssBaseline";
import { ThemeProvider } from "@mui/material/styles";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { useMemo, useState } from "react";
import { useLocation } from "react-router-dom";
import { apiBaseUrl, createApi } from "../../shared/api/client";
import { createAdminTheme } from "../../shared/theme/adminTheme";
import { useThemePreference } from "../../shared/theme/useThemePreference";
import { OperationsAuthProvider } from "../operations/AuthContext";
import { AdminRoutes } from "./AdminRoutes";
import { Laboratory } from "./Laboratory";
import "./styles.css";

function createQueryClient() {
  return new QueryClient({ defaultOptions: { queries: { staleTime: 10_000, refetchOnWindowFocus: true } } });
}

/** Área administrativa web (/admin). "#laboratorio" mantém o laboratório visual separado. */
export default function AdminApp() {
  const { hash } = useLocation();
  const [queryClient] = useState(createQueryClient);
  const [theme, toggleTheme] = useThemePreference();
  const muiTheme = useMemo(() => createAdminTheme(theme), [theme]);
  const api = useMemo(() => createApi(window.fetch.bind(window),
    apiBaseUrl(import.meta.env.VITE_API_BASE_URL)), []);
  if (hash === "#laboratorio") return <Laboratory />;
  return <QueryClientProvider client={queryClient}>
    <ThemeProvider theme={muiTheme}>
      <CssBaseline enableColorScheme />
      <OperationsAuthProvider api={api}>
        <AdminRoutes theme={theme} onToggleTheme={toggleTheme} />
      </OperationsAuthProvider>
    </ThemeProvider>
  </QueryClientProvider>;
}
