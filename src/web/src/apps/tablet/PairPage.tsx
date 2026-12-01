import Box from "@mui/material/Box";
import Button from "@mui/material/Button";
import Card from "@mui/material/Card";
import CardContent from "@mui/material/CardContent";
import Chip from "@mui/material/Chip";
import Stack from "@mui/material/Stack";
import Typography from "@mui/material/Typography";
import TabletAndroidIcon from "@mui/icons-material/TabletAndroid";
import type { InstallPrompt } from "../../features/pwa/useInstallPrompt";

/**
 * Tela exibida enquanto o tablet não tem credencial de terminal válida (nunca pareado ou
 * credencial revogada). O formulário do código de pareamento entra na Fase 9.2, junto com
 * o endpoint e o cadastro de terminais no Desktop.
 */
export function PairPage({ online, install, version }: { online: boolean; install: InstallPrompt; version: string }) {
  return <Box component="main" sx={{
    minHeight: "100dvh", display: "grid", placeItems: "center", p: { xs: 2, md: 4 }, bgcolor: "background.default",
  }}>
    <Card variant="outlined" sx={{ width: "100%", maxWidth: 720 }}>
      <CardContent sx={{ p: { xs: 3, md: 5 } }}>
        <Stack spacing={3} alignItems="center" textAlign="center">
          <TabletAndroidIcon color="primary" sx={{ fontSize: 72 }} aria-hidden />
          <Typography variant="h1">Tablet não vinculado</Typography>
          <Typography color="text.secondary" sx={{ fontSize: 18 }}>
            Este tablet ainda não está vinculado a uma mesa. Chame um funcionário do restaurante.
          </Typography>
          <Box component="ol" sx={{ textAlign: "left", m: 0, pl: 3, color: "text.secondary", lineHeight: 1.8 }}>
            <li>No sistema administrativo, cadastre o terminal da mesa e gere um código de pareamento.</li>
            <li>Informe o código neste tablet.</li>
            <li>O tablet abre o cardápio da mesa e permanece vinculado a ela.</li>
          </Box>
          <Stack direction="row" spacing={1} flexWrap="wrap" justifyContent="center" useFlexGap>
            <Chip color={online ? "success" : "warning"} label={online ? "Conectado à rede" : "Sem conexão"} />
            <Chip variant="outlined" label={install.installed ? "Aplicativo instalado" : "Aberto no navegador"} />
            <Chip variant="outlined" label={`Versão ${version}`} />
          </Stack>
          {install.canInstall && <Button variant="contained" size="large" onClick={() => { void install.install(); }}>
            Instalar aplicativo</Button>}
        </Stack>
      </CardContent>
    </Card>
  </Box>;
}
