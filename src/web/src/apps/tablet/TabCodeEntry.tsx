import Alert from "@mui/material/Alert";
import Box from "@mui/material/Box";
import Button from "@mui/material/Button";
import TextField from "@mui/material/TextField";
import { useState } from "react";
import type { CartApi } from "../../features/cart/api";
import { ApiError } from "../../shared/api/client";
import { QrScanButton } from "./QrScanButton";

// Cartão-comanda: ao confirmar um pedido ou pedir a conta, o tablet pergunta o código impresso no
// cartão. A conferência (POST /v1/tablet/tab-cards/check) acontece antes do envio: código inexistente
// ou inativo não segue, e um código parecido com um cadastrado vira sugestão ("Quis dizer ...?").

export type TabCodeEntry = {
  code: string; problem: string; suggestions: string[]; checking: boolean;
  setCode: (value: string) => void;
  /** Confere o código; devolve o código a enviar ou null (o motivo fica em `problem`). */
  confirm: (override?: string) => Promise<string | null>;
};

export function useTabCodeEntry(api: CartApi): TabCodeEntry {
  const [code, setCodeState] = useState("");
  const [problem, setProblem] = useState("");
  const [suggestions, setSuggestions] = useState<string[]>([]);
  const [checking, setChecking] = useState(false);

  function setCode(value: string) {
    setCodeState(value);
    setProblem("");
    setSuggestions([]);
  }

  async function confirm(override?: string): Promise<string | null> {
    const typed = (override ?? code).trim();
    if (typed === "") {
      setProblem("Digite o código impresso no seu cartão-comanda.");
      return null;
    }
    setChecking(true);
    try {
      const check = await api.checkTabCode(typed);
      if (check.state === "free" || check.state === "in_use") {
        setProblem("");
        setSuggestions([]);
        return check.code ?? typed;
      }
      if (check.state === "inactive") {
        setProblem("Este cartão não está disponível. Chame o atendente.");
        setSuggestions([]);
      } else {
        setProblem(check.suggestions.length > 0
          ? `Não encontramos o código ${typed}.`
          : `Não encontramos o código ${typed}. Confira o número impresso no cartão ou chame o atendente.`);
        setSuggestions(check.suggestions);
      }
      return null;
    } catch (error) {
      setProblem(error instanceof ApiError && error.status === 0
        ? "Sem conexão com o servidor. Tente novamente."
        : "Não foi possível conferir o código. Tente novamente ou chame o atendente.");
      return null;
    } finally {
      setChecking(false);
    }
  }
  return { code, problem, suggestions, checking, setCode, confirm };
}

/** Campo do código do cartão com o erro e as sugestões da conferência. */
export function TabCodeField({ entry, disabled = false, onSubmit, onScanned }: {
  entry: TabCodeEntry; disabled?: boolean; onSubmit?: () => void;
  /** QR Code lido pela câmera: o código já vem preenchido e a operação segue sem novo toque. */
  onScanned?: (code: string) => void;
}) {
  return <Box>
    <TextField label="Código da comanda" value={entry.code} fullWidth autoFocus disabled={disabled}
      onChange={event => entry.setCode(event.target.value)} error={entry.problem !== ""}
      helperText="Está impresso no seu cartão-comanda. Ex.: REST-001"
      onKeyDown={event => { if (event.key === "Enter" && onSubmit) { event.preventDefault(); onSubmit(); } }}
      slotProps={{ htmlInput: { autoCapitalize: "characters", autoComplete: "off", maxLength: 20,
        style: { fontSize: 22, letterSpacing: 1 } } }} />
    <Box sx={{ mt: 1.5 }}><QrScanButton disabled={disabled} onCode={code => { entry.setCode(code); onScanned?.(code); }} /></Box>
    {entry.problem && <Alert severity="warning" role="alert" sx={{ mt: 1.5 }}>{entry.problem}</Alert>}
    {entry.suggestions.length > 0 && <Box sx={{ mt: 1, display: "flex", gap: 1, flexWrap: "wrap", alignItems: "center" }}>
      <span>Quis dizer:</span>
      {entry.suggestions.map(suggestion => <Button key={suggestion} variant="outlined" sx={{ minHeight: 48 }}
        onClick={() => entry.setCode(suggestion)}>{suggestion}</Button>)}
    </Box>}
  </Box>;
}
