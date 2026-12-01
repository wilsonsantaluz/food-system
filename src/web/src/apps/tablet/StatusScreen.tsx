import Box from "@mui/material/Box";
import Button from "@mui/material/Button";
import CircularProgress from "@mui/material/CircularProgress";
import Typography from "@mui/material/Typography";
import WifiOffIcon from "@mui/icons-material/WifiOff";
import ErrorOutlineIcon from "@mui/icons-material/ErrorOutline";
import type { ReactNode } from "react";

/** Estados de tela inteira do tablet: carregando, sem conexão e erro, com ação de tentar de novo. */
export function StatusScreen({ state, title, children, onRetry }: {
  state: "loading" | "offline" | "error"; title: string; children?: ReactNode; onRetry?: () => void;
}) {
  const icon = state === "loading" ? <CircularProgress size={56} aria-hidden /> : state === "offline"
    ? <WifiOffIcon sx={{ fontSize: 64 }} color="warning" aria-hidden />
    : <ErrorOutlineIcon sx={{ fontSize: 64 }} color="error" aria-hidden />;
  return <Box role={state === "loading" ? "status" : "alert"} aria-live="polite" sx={{
    minHeight: "100dvh", display: "flex", flexDirection: "column", alignItems: "center",
    justifyContent: "center", gap: 2, p: 4, textAlign: "center",
  }}>
    {icon}
    <Typography variant="h2" component="h1">{title}</Typography>
    {children && <Typography color="text.secondary" sx={{ maxWidth: 560, fontSize: 18 }}>{children}</Typography>}
    {onRetry && <Button variant="contained" size="large" onClick={onRetry}>Tentar novamente</Button>}
  </Box>;
}
