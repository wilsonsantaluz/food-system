import { Alert, Box } from "@mui/material";
import { Circle } from "@mui/icons-material";

/** Indicação discreta de conexão no cabeçalho; a falha real continua sendo a da API. */
export function ConnectionStatus({ online }: { online: boolean }) {
  return <Box component="span" sx={{ display: "inline-flex", alignItems: "center", gap: 0.75,
    color: online ? "success.main" : "warning.main", fontSize: 14, whiteSpace: "nowrap" }}>
    <Circle sx={{ fontSize: 10 }} aria-hidden="true" />
    {online ? "Conectado" : "Sem conexão"}
  </Box>;
}

/** Aviso persistente quando a rede cai; não confirma nenhuma escrita enquanto offline. */
export function ConnectionBanner({ online }: { online: boolean }) {
  if (online) return null;
  return <Alert severity="warning" sx={{ mb: 2 }}>
    Sem conexão com a rede. As telas mantêm a última leitura, mas nenhuma operação será confirmada.
  </Alert>;
}
