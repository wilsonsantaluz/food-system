import Alert from "@mui/material/Alert";
import Box from "@mui/material/Box";
import Button from "@mui/material/Button";
import Card from "@mui/material/Card";
import CardContent from "@mui/material/CardContent";
import CircularProgress from "@mui/material/CircularProgress";
import Stack from "@mui/material/Stack";
import TextField from "@mui/material/TextField";
import Typography from "@mui/material/Typography";
import PersonSearchIcon from "@mui/icons-material/PersonSearch";
import { useId, useState } from "react";
import type { FormEvent } from "react";

export type IdentifyState = {
  pending: boolean; skipping: boolean; error: string;
  submit: (cpf: string) => void; skip: () => void;
};

function formatCpfInput(text: string): string {
  const digits = text.replace(/\D/g, "").slice(0, 11);
  return digits
    .replace(/^(\d{3})(\d)/, "$1.$2")
    .replace(/^(\d{3})\.(\d{3})(\d)/, "$1.$2.$3")
    .replace(/\.(\d{3})(\d{1,2})$/, ".$1-$2");
}

/** CPF válido apenas no cliente (o servidor revalida); nunca é gravado no aparelho. */
function validCpf(cpf: string): boolean {
  const digits = cpf.replace(/\D/g, "");
  if (digits.length !== 11 || /^(\d)\1{10}$/.test(digits)) return false;
  const calc = (length: number) => {
    let sum = 0;
    for (let i = 0; i < length; i += 1) sum += Number(digits[i]) * (length + 1 - i);
    const rest = (sum * 10) % 11;
    return rest === 10 ? 0 : rest;
  };
  return calc(9) === Number(digits[9]) && calc(10) === Number(digits[10]);
}

const messages: Record<string, string> = {
  invalid_field: "CPF inválido. Confira os números.",
  attendance_required: "O atendimento não está mais ativo. Peça ao garçom para abrir a mesa.",
  attendance_temporarily_limited: "Muitas tentativas seguidas. Aguarde alguns minutos e tente de novo.",
  customer_locked: "Esta comanda já está vinculada a outro cliente. Procure o gerente.",
  offline: "Sem conexão com o servidor. Verifique a rede Wi-Fi do restaurante.",
};

/**
 * Fase 9.9: etapa opcional depois do PIN do garçom e antes do cardápio. "Continuar sem CPF" é
 * sempre possível; CPF desconhecido também segue sem identificação (não cria cadastro fictício).
 * A finalidade é o atendimento e o fiado; nada de consentimento de marketing presumido.
 */
export function IdentifyPage({ online, state }: { online: boolean; state: IdentifyState }) {
  const [cpf, setCpf] = useState("");
  const fieldId = useId();
  const complete = validCpf(cpf);
  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (complete && !state.pending && !state.skipping) state.submit(cpf);
  }
  return <Box component="main" sx={{
    minHeight: "100dvh", display: "grid", placeItems: "center", p: { xs: 2, md: 4 }, bgcolor: "background.default",
  }}>
    <Card variant="outlined" sx={{ width: "100%", maxWidth: 640 }}>
      <CardContent sx={{ p: { xs: 3, md: 4 } }}>
        <Stack spacing={3} alignItems="center" textAlign="center">
          <PersonSearchIcon color="primary" sx={{ fontSize: 64 }} aria-hidden />
          <Typography variant="h1">Identificação opcional</Typography>
          <Typography color="text.secondary" sx={{ fontSize: 18 }}>
            Informe seu CPF para vincular esta conta ao seu cadastro. Usamos o CPF apenas para o
            atendimento e para o fiado; ele não vai para a nota fiscal. Você pode continuar sem informar.
          </Typography>
          <Box component="form" onSubmit={submit} noValidate sx={{ width: "100%", maxWidth: 420 }}>
            <Stack spacing={2}>
              <TextField id={fieldId} label="CPF" value={cpf} autoComplete="off"
                disabled={state.pending || state.skipping}
                onChange={event => setCpf(formatCpfInput(event.target.value))}
                error={state.error !== ""}
                slotProps={{ htmlInput: {
                  maxLength: 14, inputMode: "numeric", spellCheck: false,
                  style: { fontSize: 28, letterSpacing: 2, textAlign: "center", fontWeight: 700 },
                } }} />
              {state.error && <Alert severity="error" role="alert">
                {messages[state.error.split(":")[0]] ?? "Não foi possível usar este CPF. Tente novamente."}
              </Alert>}
              <Button type="submit" variant="contained" size="large" disabled={!complete || state.pending || state.skipping || !online}
                startIcon={state.pending ? <CircularProgress size={20} color="inherit" aria-hidden /> : undefined}
                sx={{ minHeight: 56, fontSize: 20 }}>
                {state.pending ? "Verificando..." : "Usar este CPF"}
              </Button>
              <Button variant="outlined" size="large" onClick={state.skip} disabled={state.pending || state.skipping}
                startIcon={state.skipping ? <CircularProgress size={20} color="inherit" aria-hidden /> : undefined}
                sx={{ minHeight: 52, fontSize: 18 }}>
                {state.skipping ? "Continuando..." : "Continuar sem CPF"}
              </Button>
            </Stack>
          </Box>
        </Stack>
      </CardContent>
    </Card>
  </Box>;
}
