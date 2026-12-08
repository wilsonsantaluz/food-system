// Maquininha virtual, aberta no celular pela chave do terminal. Não pede dados de cartão.
import { Alert, Box, Button, Card, CardContent, CssBaseline, Stack, ThemeProvider, Typography } from "@mui/material";
import { useCallback, useEffect, useState } from "react";
import { useParams } from "react-router-dom";
import { ApiError, formatCents } from "../../shared/api/client";
import { cardApi } from "../../features/payments/api";
import type { SimulatorScreen } from "../../features/payments/api";
import { createAppTheme } from "../../shared/theme/muiTheme";
import { useThemePreference } from "../../shared/theme/useThemePreference";

const stateLabel: Record<string, string> = {
  waiting: "Aguardando o cliente", approved: "Aprovada", declined: "Recusada", cancelled: "Cancelada",
  busy: "Recusada: ocupada", silent: "Sem resposta (tempo esgotado)", refunding: "Estorno solicitado",
  refunded: "Estornada", refund_rejected: "Estorno recusado",
};

const waitingActions: [string, string][] = [
  ["approve", "Aprovar"], ["decline", "Recusar"], ["cancel", "Cancelar"], ["busy", "Ocupada"],
  ["timeout", "Não responder"], ["delay", "Aprovar em 30 s"], ["duplicate", "Aprovar 2 vezes"],
];

function actionsFor(state: string): [string, string][] {
  if (state === "waiting") return waitingActions;
  if (state === "silent") return waitingActions.filter(([code]) => ["approve", "decline", "delay"].includes(code));
  if (state === "refunding") return [["refund_approve", "Confirmar estorno"], ["refund_reject", "Recusar estorno"]];
  return [];
}

export function SimulatorPage() {
  const { key = "" } = useParams();
  const [theme] = useThemePreference();
  const [screen, setScreen] = useState<SimulatorScreen | null>(null);
  const [error, setError] = useState("");

  const load = useCallback(() => cardApi.screen(key)
    .then(value => { setScreen(value); setError(""); })
    .catch((failure: unknown) => setError(failure instanceof ApiError && failure.status === 404
      ? "Terminal virtual indisponível. Confira o endereço e se a filial está em simulação."
      : "Sem conexão com o servidor.")), [key]);

  useEffect(() => {
    void load();
    const timer = window.setInterval(() => void load(), 2000);
    return () => window.clearInterval(timer);
  }, [load]);

  async function act(id: string, action: string) {
    try {
      setScreen(await cardApi.act(key, id, action));
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : "Não foi possível simular.");
    }
  }

  return <ThemeProvider theme={createAppTheme(theme)}>
    <CssBaseline />
    <Box component="main" sx={{ maxWidth: 480, mx: "auto", p: 2, minHeight: "100vh" }}>
      <Alert severity="warning" variant="filled" sx={{ position: "sticky", top: 8, zIndex: 1, mb: 2 }}>
        SIMULAÇÃO — SEM VALIDADE FINANCEIRA
      </Alert>
      <Typography component="h1" variant="h5" sx={{ mb: 2 }}>{screen?.terminal_name ?? "Maquininha virtual"}</Typography>
      {error && <Alert severity="error" role="alert" sx={{ mb: 2 }}>{error}</Alert>}
      {screen && !screen.charges?.length && <Typography color="text.secondary">Nenhuma cobrança por enquanto.</Typography>}
      <Stack spacing={2}>
        {screen?.charges?.map(item => <Card key={item.id} variant="outlined">
          <CardContent>
            <Typography color="text.secondary">
              Comanda {item.order_number}{item.table_identification ? ` · Mesa ${item.table_identification}` : ""}
            </Typography>
            <Typography sx={{ fontSize: 34, fontWeight: 800 }}>{formatCents(item.amount_cents)}</Typography>
            <Typography>{item.method_description}{item.kind === "CREDIT" ? ` · ${item.installments}x` : ""}</Typography>
            <Typography role="status" sx={{ fontWeight: 700, my: 1 }}>{stateLabel[item.state] ?? item.state}</Typography>
            <Box sx={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 1 }}>
              {actionsFor(item.state).map(([action, label]) => <Button key={action} sx={{ minHeight: 48 }}
                variant={action === "approve" || action === "refund_approve" ? "contained" : "outlined"}
                onClick={() => void act(item.id, action)}>{label}</Button>)}
            </Box>
          </CardContent>
        </Card>)}
      </Stack>
    </Box>
  </ThemeProvider>;
}

export default SimulatorPage;
