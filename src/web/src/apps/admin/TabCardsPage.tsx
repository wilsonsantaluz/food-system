import { useState } from "react";
import QRCode from "qrcode";
import {
  Alert, Box, Button, Dialog, DialogActions, DialogContent, DialogTitle, FormControlLabel, MenuItem, Stack,
  Switch, TextField, Typography,
} from "@mui/material";
import PrintRounded from "@mui/icons-material/PrintRounded";
import { useQueryClient } from "@tanstack/react-query";
import { ApiError } from "../../shared/api/client";
import { adminApi } from "./adminApi";
import { ResourcePage } from "./ResourcePage";
import { QrPrintSheet } from "./QrPrintSheet";
import type { QrSheet } from "./QrPrintSheet";
import { findResource } from "./resources";
import { tabCardCodes, tabCardRangeError, maxTabCardBatch } from "./tabCardPrint";
import type { TabCardRange } from "./tabCardPrint";
import { useOperationsAuth } from "../operations/AuthContext";


/** Cartões de comanda: cadastro e impressão de uma série numerada com QR Code (o QR carrega só o código). */
export function TabCardsPage() {
  const [open, setOpen] = useState(false);
  const [sheet, setSheet] = useState<QrSheet | null>(null);
  const permissions = useOperationsAuth().contexts?.permissions ?? [];
  const printButton = permissions.includes("floor.read")
    ? <Button variant="outlined" startIcon={<PrintRounded />} onClick={() => setOpen(true)}>Imprimir série</Button>
    : null;
  return <>
    <ResourcePage def={findResource("tab-cards")} extraActions={printButton} />
    {open && <PrintSeriesDialog onClose={() => setOpen(false)} onReady={next => { setOpen(false); setSheet(next); }} />}
    {sheet && <QrPrintSheet sheet={sheet} onClose={() => setSheet(null)} />}
  </>;
}

function PrintSeriesDialog({ onClose, onReady }: { onClose: () => void; onReady: (sheet: QrSheet) => void }) {
  const auth = useOperationsAuth();
  const queryClient = useQueryClient();
  const canWrite = (auth.contexts?.permissions ?? []).includes("floor.write");
  const [prefix, setPrefix] = useState("REST-");
  const [from, setFrom] = useState("1");
  const [to, setTo] = useState("20");
  const [width, setWidth] = useState("3");
  const [perPage, setPerPage] = useState(8);
  const [register, setRegister] = useState(canWrite);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const range: TabCardRange = { prefix, from: Number(from), to: Number(to), width: Number(width) };
  const rangeError = tabCardRangeError(range);

  async function prepare() {
    if (rangeError) { setError(rangeError); return; }
    setBusy(true); setError("");
    try {
      if (register && auth.token) {
        await adminApi.generateTabCards(auth.token, auth.establishmentId, {
          prefix: range.prefix.trim(), from_number: range.from, to_number: range.to, width: range.width });
        await queryClient.invalidateQueries();
      }
      const codes = tabCardCodes(range);
      const images: Record<string, string> = {};
      await Promise.all(codes.map(async code => {
        images[code] = await QRCode.toDataURL(code, { width: 320, margin: 1, errorCorrectionLevel: "M" });
      }));
      onReady({ codes, images, perPage, header: "Cartão-comanda", footer: "Devolva ao caixa ao pagar",
        summary: `${codes.length} cartões` });
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : "Não foi possível preparar os cartões.");
    } finally { setBusy(false); }
  }

  return <Dialog open onClose={busy ? undefined : onClose} fullWidth maxWidth="sm">
    <DialogTitle>Imprimir série de cartões-comanda</DialogTitle>
    <DialogContent>
      <Stack spacing={2} sx={{ pt: 1 }}>
        <Typography variant="body2" color="text.secondary">
          Escolha a faixa. Cada cartão sai com o código em destaque e um QR Code que leva esse código
          (leitor de QR/código de barras que digita, ou a câmera do tablet, preenchem a comanda).
        </Typography>
        <Stack direction={{ xs: "column", sm: "row" }} spacing={2}>
          <TextField label="Prefixo" value={prefix} onChange={event => setPrefix(event.target.value)}
            inputProps={{ maxLength: 19 }} helperText="Ex.: REST-" fullWidth />
          <TextField label="Dígitos" type="number" value={width} onChange={event => setWidth(event.target.value)}
            inputProps={{ min: 0, max: 8 }} sx={{ minWidth: 110 }} />
        </Stack>
        <Stack direction={{ xs: "column", sm: "row" }} spacing={2}>
          <TextField label="Do número" type="number" value={from} onChange={event => setFrom(event.target.value)}
            inputProps={{ min: 0 }} fullWidth />
          <TextField label="Até o número" type="number" value={to} onChange={event => setTo(event.target.value)}
            inputProps={{ min: 0 }} fullWidth helperText={`Até ${maxTabCardBatch} por vez`} />
        </Stack>
        <TextField select label="Cartões por folha (A4)" value={perPage}
          onChange={event => setPerPage(Number(event.target.value))}>
          <MenuItem value={6}>6 (grandes)</MenuItem>
          <MenuItem value={8}>8</MenuItem>
          <MenuItem value={12}>12</MenuItem>
          <MenuItem value={21}>21 (pequenos)</MenuItem>
        </TextField>
        {canWrite && <FormControlLabel control={<Switch checked={register}
          onChange={event => setRegister(event.target.checked)} />}
          label="Cadastrar os códigos que ainda não existem" />}
        {!rangeError && <Typography variant="body2">
          Exemplo: {tabCardCodes(range)[0]}{range.to > range.from ? ` … ${tabCardCodes(range).at(-1)}` : ""}
          {" "}({range.to - range.from + 1} cartões)
        </Typography>}
        {error && <Alert severity="error">{error}</Alert>}
        {!error && rangeError && <Alert severity="info">{rangeError}</Alert>}
      </Stack>
    </DialogContent>
    <DialogActions>
      <Button onClick={onClose} disabled={busy}>Cancelar</Button>
      <Button variant="contained" onClick={() => void prepare()} disabled={busy || Boolean(rangeError)}>
        {busy ? "Preparando…" : "Visualizar e imprimir"}
      </Button>
    </DialogActions>
  </Dialog>;
}
