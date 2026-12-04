import { Alert, Box, Button, CircularProgress, Stack, Typography } from "@mui/material";
import type { ReactNode } from "react";
import { CloudOff, InboxOutlined, WarningAmber } from "@mui/icons-material";

export type UiStateKind = "loading" | "empty" | "error" | "offline";

const titles: Record<UiStateKind, string> = {
  loading: "Carregando",
  empty: "Nada por aqui",
  error: "Não foi possível carregar",
  offline: "Sem conexão",
};

/** Um único lugar para carregando, vazio, erro e desconectado. */
export function StateView({ state, title, children, onRetry }: {
  state: UiStateKind;
  title?: string;
  children?: ReactNode;
  onRetry?: () => void;
}) {
  const text = title ?? titles[state];
  if (state === "error" || state === "offline") {
    return <Alert severity={state === "offline" ? "warning" : "error"} role={state === "error" ? "alert" : undefined}
      icon={state === "offline" ? <CloudOff /> : <WarningAmber />}
      action={onRetry ? <Button color="inherit" size="small" onClick={onRetry}>Tentar de novo</Button> : undefined}>
      <Typography component="strong" sx={{ display: "block" }}>{text}</Typography>
      {children}
    </Alert>;
  }
  if (state === "loading") {
    return <Stack role="status" aria-live="polite" alignItems="center" spacing={1.5} sx={{ py: 6 }}>
      <CircularProgress size={28} />
      <Typography color="text.secondary">{text}</Typography>
      {children}
    </Stack>;
  }
  return <Box sx={{ py: 6, textAlign: "center", color: "text.secondary" }}>
    <InboxOutlined sx={{ fontSize: 40, mb: 1 }} />
    <Typography component="strong" sx={{ display: "block", color: "text.primary" }}>{text}</Typography>
    {children}
  </Box>;
}
