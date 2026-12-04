import { Box, Paper, Stack, Typography } from "@mui/material";
import { Construction } from "@mui/icons-material";
import { useOperationsAuth } from "./AuthContext";
import type { OperationalModule } from "./moduleAccess";
import { StateView } from "./components/StateView";

/** Estrutura da Fase B: acesso e navegação prontos; nenhuma operação comercial simulada. */
export function ModulePage({ module }: { module: OperationalModule }) {
  const auth = useOperationsAuth();
  const establishment = auth.selected;
  return <Stack spacing={2}>
    <Box>
      <Typography variant="h1" sx={{ fontSize: { xs: 24, sm: 30 }, m: 0 }}>{module.title}</Typography>
      <Typography color="text.secondary">
        {establishment ? `${establishment.company.name} · ${establishment.unit.name}` : "Selecione um estabelecimento."}
      </Typography>
    </Box>
    <Paper elevation={0} sx={{ p: { xs: 2, sm: 3 }, border: 1, borderColor: "divider" }}>
      <Stack spacing={2}>
        <StateView state="empty" title="Módulo em preparação">
          <Typography sx={{ mt: 1 }}>{module.description}</Typography>
          <Typography sx={{ mt: 2, fontSize: 14 }}>
            O acesso, as permissões, o estabelecimento e o tema já estão ativos.
            As funções operacionais serão liberadas nas próximas entregas.
          </Typography>
        </StateView>
        <Box sx={{ display: "flex", alignItems: "center", gap: 1, color: "text.secondary" }}>
          <Construction aria-hidden="true" />
          <Typography sx={{ fontSize: 14 }}>Nenhum dado fictício é exibido nesta tela.</Typography>
        </Box>
      </Stack>
    </Paper>
  </Stack>;
}
