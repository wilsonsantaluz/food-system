import { Alert, Button, Dialog, DialogActions, DialogContent, DialogTitle, ListSubheader, MenuItem, Stack,
  TextField, Typography } from "@mui/material";
import { useState } from "react";
import type { FormEvent } from "react";
import type { ApiError, DiningTable, Room } from "../../../shared/api/client";

/** Mensagem em português para a recusa do cartão-comanda na abertura da venda. */
export function comandaMessage(error: ApiError): string {
  if (error.status === 0) return "Sem conexão com o servidor. Tente novamente.";
  if (error.code === "tab_card_unknown") return "Não encontramos este cartão. Confira o código impresso.";
  if (error.code === "tab_card_inactive") return "Este cartão está inativo. Use outro ou reative-o em Salão > Cartões de comanda.";
  if (error.code === "required_field:table_id" || error.code === "invalid_reference:table_id")
    return "Escolha uma mesa válida.";
  if (error.status === 403) return "Seu perfil não pode abrir comandas.";
  return error.message || "Não foi possível abrir a comanda.";
}

/**
 * Toda venda do PDV é uma comanda: o código do cartão (digitado ou lido por leitor de QR/código de barras
 * que "digita") identifica a comanda. Cartão com comanda aberta traz essa comanda; cartão livre abre uma
 * nova. A mesa é opcional: sem ela é balcão. onConfirm devolve a mensagem de erro, ou "" quando deu certo.
 */
export function ComandaDialog({ open, initialTableId, rooms, tables, busy, onClose, onConfirm }: {
  open: boolean; initialTableId: string; rooms: Room[]; tables: DiningTable[]; busy: boolean;
  onClose: () => void; onConfirm: (code: string, tableId: string) => Promise<string>;
}) {
  const [code, setCode] = useState("");
  const [tableId, setTableId] = useState(initialTableId);
  const [error, setError] = useState("");
  const activeRooms = rooms.filter(room => room.active).sort((a, b) => a.position - b.position);

  async function submit(event: FormEvent) {
    event.preventDefault();
    if (!code.trim()) { setError("Informe o código do cartão-comanda."); return; }
    setError("");
    const failure = await onConfirm(code.trim(), tableId);
    if (failure) setError(failure);
  }

  return <Dialog open={open} onClose={busy ? undefined : onClose} fullWidth maxWidth="xs"
    slotProps={{ transition: { onEnter: () => { setCode(""); setError(""); setTableId(initialTableId); } } }}>
    <form onSubmit={event => void submit(event)}>
      <DialogTitle>Comanda da venda</DialogTitle>
      <DialogContent>
        <Stack spacing={2} sx={{ pt: 1 }}>
          <Typography variant="body2" color="text.secondary">
            Digite ou leia o código do cartão-comanda. Se a comanda já estiver aberta, ela é retomada.
          </Typography>
          <TextField autoFocus label="Código da comanda" value={code} placeholder="REST-001"
            onChange={event => setCode(event.target.value)} slotProps={{ htmlInput: { maxLength: 40, autoComplete: "off" } }}
            fullWidth />
          <TextField select label="Mesa (opcional)" value={tableId} onChange={event => setTableId(event.target.value)}
            helperText="Sem mesa, a venda é de balcão." fullWidth>
            <MenuItem value="">Sem mesa (balcão)</MenuItem>
            {activeRooms.flatMap(room => [
              <ListSubheader key={`room-${room.id}`}>{room.name}</ListSubheader>,
              ...tables.filter(table => table.active && table.room_id === room.id)
                .sort((a, b) => a.position - b.position)
                .map(table => <MenuItem key={table.id} value={table.id}>Mesa {table.identification}</MenuItem>),
            ])}
          </TextField>
          {error && <Alert severity="error" role="alert">{error}</Alert>}
        </Stack>
      </DialogContent>
      <DialogActions>
        <Button onClick={onClose} disabled={busy}>Cancelar</Button>
        <Button type="submit" variant="contained" disabled={busy}>Abrir comanda</Button>
      </DialogActions>
    </form>
  </Dialog>;
}
