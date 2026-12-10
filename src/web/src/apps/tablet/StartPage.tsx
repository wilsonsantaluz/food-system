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
import BadgeIcon from "@mui/icons-material/Badge";
import { useId, useState } from "react";
import type { FormEvent } from "react";
import { formatTableCodeInput } from "../../features/terminals/api";
import { QrScanButton } from "./QrScanButton";

export type StartState = { pending: boolean; error: string; submit: (pin: string, tableCode: string) => void };

const messages: Record<string, string> = {
  invalid_credentials: "PIN ou código da mesa incorreto. Confira e tente novamente.",
  table_inactive: "Esta mesa está inativa. Procure o gerente do restaurante.",
  attendance_temporarily_limited: "Muitas tentativas seguidas. Aguarde alguns minutos e tente de novo.",
  attendance_closed: "A conta desta mesa está em fechamento. Procure o gerente.",
  offline: "Sem conexão com o servidor. Verifique a rede Wi-Fi do restaurante.",
  https_required: "Abra o tablet pelo endereço https:// mostrado em Salão e mesas › Terminais › Rede e tablets.",
};

function startMessage(code: string): string {
  return messages[code] ?? "Não foi possível iniciar o atendimento. Tente novamente.";
}

/**
 * Fase 9.7: o garçom identifica-se com o PIN individual e informa o código da mesa definido no cadastro.
 * O servidor decide se abre a comanda ou continua a que já está aberta; o consumidor só usa a
 * tela depois disso. Nada de PIN, código ou sessão fica no armazenamento do tablet.
 */
export function StartPage({ online, start }: { online: boolean; start: StartState }) {
  const [pin, setPin] = useState("");
  const [code, setCode] = useState("");
  const pinId = useId();
  const codeId = useId();
  const complete = pin.length === 6 && code.trim().length > 0;
  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (complete && !start.pending) start.submit(pin, code.trim());
  }
  return <Box component="main" sx={{
    minHeight: "100dvh", display: "grid", placeItems: "center", p: { xs: 2, md: 4 }, bgcolor: "background.default",
  }}>
    <Card variant="outlined" sx={{ width: "100%", maxWidth: 720 }}>
      <CardContent sx={{ p: { xs: 3, md: 5 } }}>
        <Stack spacing={3} alignItems="center" textAlign="center">
          <BadgeIcon color="primary" sx={{ fontSize: 72 }} aria-hidden />
          <Typography variant="h1">Iniciar atendimento</Typography>
          <Typography color="text.secondary" sx={{ fontSize: 18 }}>
            Garçom: informe seu PIN e leia o QR Code da mesa (ou digite o código). O consumidor usa o tablet depois disso.
          </Typography>
          <Box component="form" onSubmit={submit} noValidate sx={{ width: "100%", maxWidth: 460 }}>
            <Stack spacing={2}>
              <TextField id={pinId} label="Seu PIN" value={pin} autoComplete="off" disabled={start.pending}
                onChange={event => setPin(event.target.value.replace(/\D/g, "").slice(0, 6))}
                error={start.error !== ""}
                slotProps={{ htmlInput: {
                  maxLength: 6, inputMode: "numeric", spellCheck: false,
                  style: { fontSize: 32, letterSpacing: 8, textAlign: "center", fontWeight: 700 },
                } }} />
              <TextField id={codeId} label="Código da mesa" value={code} autoComplete="off" disabled={start.pending}
                onChange={event => setCode(formatTableCodeInput(event.target.value))}
                placeholder="M1" error={start.error !== ""}
                slotProps={{ htmlInput: {
                  maxLength: 20, autoCapitalize: "characters", spellCheck: false, inputMode: "text",
                  style: { fontSize: 28, letterSpacing: 2, textAlign: "center", fontWeight: 700 },
                } }} />
              <QrScanButton disabled={start.pending} label="Ler QR Code da mesa"
                onCode={value => setCode(formatTableCodeInput(value))} />
              {start.error && <Alert severity="error" role="alert">{startMessage(start.error)}</Alert>}
              <Button type="submit" variant="contained" size="large" disabled={!complete || start.pending || !online}
                startIcon={start.pending ? <CircularProgress size={20} color="inherit" aria-hidden /> : undefined}
                sx={{ minHeight: 56, fontSize: 20 }}>
                {start.pending ? "Iniciando..." : "Iniciar atendimento"}
              </Button>
            </Stack>
          </Box>
          <Typography color="text.secondary" sx={{ fontSize: 15 }}>
            O código da mesa é a identificação definida no cadastro (Salão e mesas › Mesas) e não muda. Esqueceu o PIN? Procure o gerente.
          </Typography>
          <Chip color={online ? "success" : "warning"} label={online ? "Conectado à rede" : "Sem conexão"} />
        </Stack>
      </CardContent>
    </Card>
  </Box>;
}
