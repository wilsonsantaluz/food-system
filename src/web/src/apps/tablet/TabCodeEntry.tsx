import Alert from "@mui/material/Alert";
import Box from "@mui/material/Box";
import { useState } from "react";
import type { CartApi } from "../../features/cart/api";
import { ApiError } from "../../shared/api/client";
import { QrScanButton } from "./QrScanButton";

// Cartão-comanda: ao confirmar um pedido ou pedir a conta, o tablet pergunta o código impresso no
// cartão. A conferência (POST /v1/tablet/tab-cards/check) acontece antes do envio: código inexistente
// ou inativo não segue.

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
      setProblem("Não consegui ler o cartão. Aponte a câmera para o QR Code do cartão-comanda.");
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

/**
 * O cliente não digita nada: só aponta a câmera para o QR Code do cartão-comanda. Ao ler, o código segue direto
 * para a operação (`onScanned`); o motivo de uma recusa fica em `entry.problem`.
 */
export function TabCodeField({ entry, disabled = false, onScanned }: {
  entry: TabCodeEntry; disabled?: boolean; onScanned: (code: string) => void;
}) {
  return <Box>
    <QrScanButton primary disabled={disabled} onCode={code => { entry.setCode(code); onScanned(code); }} />
    {entry.problem && <Alert severity="warning" role="alert" sx={{ mt: 1.5 }}>{entry.problem}</Alert>}
  </Box>;
}
