import Alert from "@mui/material/Alert";
import Button from "@mui/material/Button";
import Dialog from "@mui/material/Dialog";
import DialogActions from "@mui/material/DialogActions";
import DialogContent from "@mui/material/DialogContent";
import DialogTitle from "@mui/material/DialogTitle";
import IconButton from "@mui/material/IconButton";
import Stack from "@mui/material/Stack";
import Tooltip from "@mui/material/Tooltip";
import TextField from "@mui/material/TextField";
import Typography from "@mui/material/Typography";
import SwapHorizIcon from "@mui/icons-material/SwapHoriz";
import { useMutation } from "@tanstack/react-query";
import { useState } from "react";
import { useCart } from "../../features/cart/CartContext";
import { ApiError } from "../../shared/api/client";
import { formatTableCodeInput } from "../../features/terminals/api";

const messages: Record<string, string> = {
  invalid_credentials: "PIN ou código da mesa incorreto.",
  table_inactive: "Esta mesa está inativa.",
  attendance_closed: "A conta desta mesa está em fechamento.",
  attendance_temporarily_limited: "Muitas tentativas seguidas. Aguarde alguns minutos.",
};

const message = (error: unknown): string => error instanceof ApiError
  ? messages[error.code] ?? "Não foi possível concluir. Tente novamente ou chame o atendente." : "";

/**
 * Troca de mesa do tablet pelo garçom (PIN + código da nova mesa). A comanda do cliente não depende da
 * mesa: ela é a do cartão informado ao enviar o pedido, então o cliente não escolhe comanda aqui.
 */
export function TableMoveButton({ switchTable }: { switchTable: (pin: string, tableCode: string) => Promise<unknown> }) {
  const cart = useCart();
  const [open, setOpen] = useState(false);
  const [newCode, setNewCode] = useState("");
  const [pin, setPin] = useState("");
  const move = useMutation({
    mutationFn: () => cart.switchTab(() => switchTable(pin, newCode.trim())),
    onSuccess: () => { setOpen(false); setNewCode(""); setPin(""); },
  });
  const canMove = newCode.trim() !== "" && pin.length === 6 && !move.isPending;
  return <>
    <Tooltip title="Garçom: trocar de mesa">
      <IconButton onClick={() => { move.reset(); setOpen(true); }} aria-label="Garçom: trocar de mesa"
        sx={{ flexShrink: 0, width: 44, height: 44, color: "text.secondary" }}>
        <SwapHorizIcon />
      </IconButton>
    </Tooltip>
    {open && <Dialog open onClose={() => setOpen(false)} fullWidth maxWidth="xs" aria-labelledby="trocar-mesa-titulo">
      <DialogTitle id="trocar-mesa-titulo">Trocar de mesa</DialogTitle>
      <DialogContent>
        <Stack spacing={1.5} sx={{ pt: 1 }}>
          <Typography variant="body2" color="text.secondary">
            Só o garçom muda a mesa deste tablet: informe a nova mesa e o seu PIN.
          </Typography>
          <TextField label="Código da nova mesa" value={newCode} autoComplete="off"
            onChange={event => setNewCode(formatTableCodeInput(event.target.value))}
            slotProps={{ htmlInput: { maxLength: 20, autoCapitalize: "characters", spellCheck: false } }} />
          <TextField label="PIN do garçom" type="password" value={pin} autoComplete="off"
            slotProps={{ htmlInput: { inputMode: "numeric" } }}
            onChange={event => setPin(event.target.value.replace(/\D/g, "").slice(0, 6))} />
          {move.isError && <Alert severity="warning">{message(move.error)}</Alert>}
        </Stack>
      </DialogContent>
      <DialogActions sx={{ p: 2 }}>
        <Button size="large" onClick={() => setOpen(false)}>Fechar</Button>
        <Button size="large" variant="contained" disabled={!canMove} onClick={() => move.mutate()}>
          Trocar de mesa
        </Button>
      </DialogActions>
    </Dialog>}
  </>;
}
