import { Box, IconButton, Stack, Typography } from "@mui/material";
import { DarkMode, LightMode } from "@mui/icons-material";
import type { Theme } from "../../shared/theme/preference";

/** Painel público da Fase B: rota sem login, sem dados e sem simular a operação futura. */
export function PublicPanelPage({ theme, onToggleTheme }: { theme: Theme; onToggleTheme: () => void }) {
  return <Box sx={{ minHeight: "100vh", bgcolor: "background.default", display: "flex", flexDirection: "column" }}>
    <Box component="header" sx={{ minHeight: 64, px: { xs: 2, md: 3 }, py: 1, display: "flex",
      alignItems: "center", gap: 1, borderBottom: 1, borderColor: "divider", bgcolor: "background.paper" }}>
      <Typography component="span" sx={{ fontSize: 20, fontWeight: 800, color: "primary.main" }}>
        RhemAlice-Food
      </Typography>
      <Typography component="span" sx={{ fontWeight: 700 }}>Painel público</Typography>
      <Box sx={{ flex: 1 }} />
      <IconButton aria-label={`Tema ${theme === "light" ? "claro" : "escuro"}`} onClick={onToggleTheme}
        sx={{ minWidth: 48, minHeight: 48 }}>
        {theme === "light" ? <DarkMode /> : <LightMode />}
      </IconButton>
    </Box>
    <Box component="main" sx={{ flex: 1, display: "grid", placeItems: "center", px: 2, py: 4 }}>
      <Stack spacing={2} alignItems="center" sx={{ maxWidth: 720, textAlign: "center" }}>
        <Typography variant="h1" sx={{ fontSize: "clamp(32px, 6vw, 64px)", m: 0 }}>
          Painel em preparação
        </Typography>
        <Typography sx={{ fontSize: 20, color: "text.secondary" }}>
          A exibição pública dos pedidos será ativada quando o acompanhamento de produção estiver
          disponível. Esta tela não mostra nomes, mesas, valores nem dados pessoais.
        </Typography>
      </Stack>
    </Box>
  </Box>;
}
