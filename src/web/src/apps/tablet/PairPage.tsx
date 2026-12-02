import Alert from "@mui/material/Alert";
import Box from "@mui/material/Box";
import Button from "@mui/material/Button";
import Card from "@mui/material/Card";
import CardContent from "@mui/material/CardContent";
import Chip from "@mui/material/Chip";
import CircularProgress from "@mui/material/CircularProgress";
import Stack from "@mui/material/Stack";
import TextField from "@mui/material/TextField";
import Typography from "@mui/material/Typography";
import TabletAndroidIcon from "@mui/icons-material/TabletAndroid";
import { useId, useState } from "react";
import type { FormEvent } from "react";
import type { InstallPrompt } from "../../features/pwa/useInstallPrompt";
import { formatPairingInput } from "../../features/terminals/api";

/** HTTPS (ou localhost): Service Worker, instalação da PWA e cookie Secure dependem disso. */
export function isSecureContextNow(): boolean {
  return typeof window === "undefined" || window.isSecureContext !== false;
}

export type PairingState = { pending: boolean; error: string; submit: (code: string) => void };

/**
 * Tablet sem credencial de terminal válida (nunca pareado ou revogado). Um funcionário gera o
 * código no Desktop (Salão e mesas > Terminais) e o digita aqui; o consumidor não usa esta tela.
 */
export function PairPage({ online, install, version, pairing, secure = isSecureContextNow() }: {
  online: boolean; install: InstallPrompt; version: string; pairing: PairingState; secure?: boolean;
}) {
  const [code, setCode] = useState("");
  const fieldId = useId();
  const complete = code.replace("-", "").length === 8;
  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (complete && !pairing.pending) pairing.submit(code);
  }
  return <Box component="main" sx={{
    minHeight: "100dvh", display: "grid", placeItems: "center", p: { xs: 2, md: 4 }, bgcolor: "background.default",
  }}>
    <Card variant="outlined" sx={{ width: "100%", maxWidth: 720 }}>
      <CardContent sx={{ p: { xs: 3, md: 5 } }}>
        <Stack spacing={3} alignItems="center" textAlign="center">
          <TabletAndroidIcon color="primary" sx={{ fontSize: 72 }} aria-hidden />
          <Typography variant="h1">Tablet não vinculado</Typography>
          <Typography color="text.secondary" sx={{ fontSize: 18 }}>
            Este aparelho ainda não está vinculado ao restaurante. Chame um funcionário para liberar o tablet.
          </Typography>
          {!secure && <Alert severity="warning" sx={{ width: "100%", maxWidth: 420, textAlign: "left" }}>
            Conexão sem HTTPS: o vínculo e a instalação do aplicativo podem ser recusados. Abra o endereço
            https:// mostrado no Desktop em Salão e mesas › Terminais › Rede e tablets.
          </Alert>}
          <Box component="form" onSubmit={submit} noValidate sx={{ width: "100%", maxWidth: 420 }}>
            <Stack spacing={2}>
              <TextField id={fieldId} label="Código de pareamento" value={code} autoComplete="off"
                onChange={event => setCode(formatPairingInput(event.target.value))}
                placeholder="ABCD-EFGH" disabled={pairing.pending}
                error={pairing.error !== ""}
                slotProps={{ htmlInput: {
                  maxLength: 9, autoCapitalize: "characters", spellCheck: false, inputMode: "text",
                  style: { fontSize: 32, letterSpacing: 4, textAlign: "center", fontWeight: 700 },
                } }} />
              {pairing.error && <Alert severity="error" role="alert">{pairing.error}</Alert>}
              <Button type="submit" variant="contained" size="large" disabled={!complete || pairing.pending || !online}
                startIcon={pairing.pending ? <CircularProgress size={20} color="inherit" aria-hidden /> : undefined}>
                {pairing.pending ? "Vinculando..." : "Vincular tablet"}
              </Button>
            </Stack>
          </Box>
          <Typography color="text.secondary" sx={{ fontSize: 15 }}>
            No sistema administrativo: Salão e mesas › Terminais › Parear. O código vale 10 minutos e
            pode ser usado uma vez. A mesa é escolhida pelo garçom a cada atendimento.
          </Typography>
          <Stack direction="row" spacing={1} flexWrap="wrap" justifyContent="center" useFlexGap>
            <Chip color={online ? "success" : "warning"} label={online ? "Conectado à rede" : "Sem conexão"} />
            <Chip variant="outlined" label={install.installed ? "Aplicativo instalado" : "Aberto no navegador"} />
            <Chip variant="outlined" label={`Versão ${version}`} />
          </Stack>
          {install.canInstall && <Button variant="outlined" size="large" onClick={() => { void install.install(); }}>
            Instalar aplicativo</Button>}
        </Stack>
      </CardContent>
    </Card>
  </Box>;
}
