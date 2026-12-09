import Alert from "@mui/material/Alert";
import Button from "@mui/material/Button";
import Dialog from "@mui/material/Dialog";
import DialogActions from "@mui/material/DialogActions";
import DialogContent from "@mui/material/DialogContent";
import DialogTitle from "@mui/material/DialogTitle";
import Stack from "@mui/material/Stack";
import TextField from "@mui/material/TextField";
import Typography from "@mui/material/Typography";
import CheckCircleIcon from "@mui/icons-material/CheckCircle";
import ReceiptIcon from "@mui/icons-material/Receipt";
import { useMutation, useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { tabLabel, tabsQueryKey } from "../../features/cart/api";
import { useCart } from "../../features/cart/CartContext";
import { ApiError } from "../../shared/api/client";
import { formatTableCodeInput } from "../../features/terminals/api";

const messages: Record<string, string> = {
  tab_name_taken: "Já existe uma comanda com esse nome nesta mesa.",
  tab_limit: "Esta mesa atingiu o limite de comandas.",
  invalid_credentials: "PIN ou código da mesa incorreto.",
  table_inactive: "Esta mesa está inativa.",
  attendance_closed: "A conta desta mesa está em fechamento.",
  attendance_temporarily_limited: "Muitas tentativas seguidas. Aguarde alguns minutos.",
  "invalid_field:pin": "Informe o PIN do garçom (6 dígitos).",
  "invalid_field:name": "Informe um nome com até 40 letras.",
};

const message = (error: unknown): string => error instanceof ApiError
  ? messages[error.code] ?? "Não foi possível concluir. Tente novamente ou chame o atendente." : "";

/** Comanda em uso e a troca entre as comandas da mesa: grupos diferentes no mesmo tablet. */
export function TabsButton({ switchTable }: { switchTable: (pin: string, tableCode: string) => Promise<unknown> }) {
  const cart = useCart();
  const [open, setOpen] = useState(false);
  const [name, setName] = useState("");
  const [pin, setPin] = useState("");
  const [moving, setMoving] = useState(false);
  const [newCode, setNewCode] = useState("");
  const [movePin, setMovePin] = useState("");
  const tabs = useQuery({
    queryKey: tabsQueryKey,
    queryFn: ({ signal }) => cart.api.tabs(signal),
    refetchInterval: 15_000,
  });
  const change = useMutation({
    mutationFn: (action: () => Promise<unknown>) => cart.switchTab(action),
    onSuccess: () => {
      setOpen(false); setName(""); setPin(""); setMoving(false); setNewCode(""); setMovePin("");
    },
  });
  const current = tabs.data?.data.find(tab => tab.current);
  if (!tabs.data || !current) return null;
  const needsPin = !tabs.data.self_open;
  const canMove = newCode.trim() !== "" && movePin.length === 6 && !change.isPending;
  const canCreate = name.trim() !== "" && (!needsPin || pin.length === 6) && !change.isPending;
  return <>
    <Button variant="contained" color="secondary" startIcon={<ReceiptIcon />} onClick={() => { change.reset(); setOpen(true); }}
      aria-label={`${tabLabel(current)}. Trocar de comanda`} sx={{ minHeight: 48, maxWidth: 220, flexShrink: 0 }}>
      <Typography noWrap component="span" sx={{ fontWeight: 700 }}>{tabLabel(current)}</Typography>
    </Button>
    {open && <Dialog open onClose={() => setOpen(false)} fullWidth maxWidth="xs" aria-labelledby="comandas-titulo">
      <DialogTitle id="comandas-titulo">Comandas desta mesa</DialogTitle>
      <DialogContent>
        <Stack spacing={1}>
          {tabs.data.data.map(tab => <Button key={tab.attendance_id} size="large" aria-pressed={tab.current}
            variant={tab.current ? "contained" : "outlined"} disabled={change.isPending}
            startIcon={tab.current ? <CheckCircleIcon /> : <ReceiptIcon />}
            onClick={() => tab.current ? setOpen(false) : change.mutate(() => cart.api.selectTab(tab.attendance_id))}
            sx={{ minHeight: 56, justifyContent: "flex-start", fontSize: 17 }}>
            {tabLabel(tab)}
          </Button>)}
          <Typography component="h3" sx={{ fontWeight: 600, pt: 2 }}>Nova comanda</Typography>
          <TextField label="Nome (ex.: João, Família)" value={name} autoComplete="off"
            onChange={event => setName(event.target.value.slice(0, 40))} />
          {needsPin && <TextField label="PIN do garçom" type="password" value={pin} autoComplete="off"
            slotProps={{ htmlInput: { inputMode: "numeric" } }}
            onChange={event => setPin(event.target.value.replace(/\D/g, "").slice(0, 6))} />}
          <Button variant="text" onClick={() => { change.reset(); setMoving(value => !value); }} sx={{ alignSelf: "flex-start", mt: 1 }}>
            Garçom: trocar de mesa
          </Button>
          {moving && <>
            <Typography variant="body2" color="text.secondary">
              Só o garçom muda a mesa deste tablet: informe a nova mesa e o seu PIN.
            </Typography>
            <TextField label="Código da nova mesa" value={newCode} autoComplete="off"
              onChange={event => setNewCode(formatTableCodeInput(event.target.value))}
              slotProps={{ htmlInput: { maxLength: 20, autoCapitalize: "characters", spellCheck: false } }} />
            <TextField label="PIN do garçom" type="password" value={movePin} autoComplete="off"
              slotProps={{ htmlInput: { inputMode: "numeric" } }}
              onChange={event => setMovePin(event.target.value.replace(/\D/g, "").slice(0, 6))} />
            <Button variant="contained" color="secondary" disabled={!canMove}
              onClick={() => change.mutate(() => switchTable(movePin, newCode.trim()))}>
              Trocar de mesa
            </Button>
          </>}
          {change.isError && <Alert severity="warning">{message(change.error)}</Alert>}
        </Stack>
      </DialogContent>
      <DialogActions sx={{ p: 2 }}>
        <Button size="large" onClick={() => setOpen(false)}>Fechar</Button>
        <Button size="large" variant="contained" disabled={!canCreate}
          onClick={() => change.mutate(() => cart.api.openTab(name.trim(), needsPin ? pin : undefined))}>
          Abrir comanda
        </Button>
      </DialogActions>
    </Dialog>}
  </>;
}
