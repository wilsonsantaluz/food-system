import { useEffect, useState } from "react";
import { createPortal } from "react-dom";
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
import { findResource } from "./resources";
import { tabCardCodes, tabCardRangeError, maxTabCardBatch } from "./tabCardPrint";
import type { TabCardRange } from "./tabCardPrint";
import { useOperationsAuth } from "../operations/AuthContext";

type Sheet = { codes: string[]; images: Record<string, string>; perPage: number; title: string };

/** Cartões de comanda: cadastro e impressão de uma série numerada com QR Code (o QR carrega só o código). */
export function TabCardsPage() {
  const [open, setOpen] = useState(false);
  const [sheet, setSheet] = useState<Sheet | null>(null);
  const permissions = useOperationsAuth().contexts?.permissions ?? [];
  const printButton = permissions.includes("floor.read")
    ? <Button variant="outlined" startIcon={<PrintRounded />} onClick={() => setOpen(true)}>Imprimir série</Button>
    : null;
  return <>
    <ResourcePage def={findResource("tab-cards")} extraActions={printButton} />
    {open && <PrintSeriesDialog onClose={() => setOpen(false)} onReady={next => { setOpen(false); setSheet(next); }} />}
    {sheet && <PrintSheet sheet={sheet} onClose={() => setSheet(null)} />}
  </>;
}

function PrintSeriesDialog({ onClose, onReady }: { onClose: () => void; onReady: (sheet: Sheet) => void }) {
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
      onReady({ codes, images, perPage, title: "Cartão-comanda" });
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

/** Folha de impressão: tela cheia na prévia; ao imprimir, só ela sai (o resto da página é ocultado). */
function PrintSheet({ sheet, onClose }: { sheet: Sheet; onClose: () => void }) {
  const [root] = useState(() => document.createElement("div"));
  useEffect(() => {
    root.id = "tab-card-print-root";
    document.body.appendChild(root);
    return () => { document.body.removeChild(root); };
  }, [root]);
  const columns = sheet.perPage === 21 ? 3 : sheet.perPage === 12 ? 3 : 2;
  const rows = sheet.perPage / columns;
  return createPortal(<Box sx={{ position: "fixed", inset: 0, zIndex: 2000, bgcolor: "#e9e6dd", overflow: "auto" }}
    className="tab-card-sheet-overlay">
    <style>{`
      @page { size: A4 portrait; margin: 8mm; }
      @media print {
        body > *:not(#tab-card-print-root) { display: none !important; }
        #tab-card-print-root .tab-card-sheet-overlay { position: static !important; background: #fff !important; overflow: visible !important; }
        #tab-card-print-root .tab-card-toolbar { display: none !important; }
        #tab-card-print-root .tab-card-page { box-shadow: none !important; margin: 0 !important; break-after: page; }
      }
      .tab-card-page { width: 194mm; height: 281mm; background: #fff; margin: 12px auto; padding: 0;
        display: grid; box-shadow: 0 2px 10px rgba(0,0,0,.2); }
      .tab-card { border: 0.3mm dashed #888; display: flex; flex-direction: column; align-items: center;
        justify-content: center; gap: 2mm; color: #000; font-family: system-ui, sans-serif; overflow: hidden; }
      .tab-card img { width: 62%; max-height: 62%; object-fit: contain; image-rendering: pixelated; }
      .tab-card .code { font-weight: 800; letter-spacing: 1px; }
      .tab-card .hint { font-size: 8pt; color: #333; }
    `}</style>
    <Box className="tab-card-toolbar" sx={{ position: "sticky", top: 0, zIndex: 1, display: "flex", gap: 1, p: 1.5,
      bgcolor: "background.paper", borderBottom: 1, borderColor: "divider", alignItems: "center" }}>
      <Typography sx={{ flex: 1, fontWeight: 700 }}>
        {sheet.codes.length} cartões · {sheet.perPage} por folha · {Math.ceil(sheet.codes.length / sheet.perPage)} folha(s)
      </Typography>
      <Button variant="contained" startIcon={<PrintRounded />} onClick={() => window.print()}>Imprimir</Button>
      <Button onClick={onClose}>Fechar</Button>
    </Box>
    {Array.from({ length: Math.ceil(sheet.codes.length / sheet.perPage) }, (_, page) =>
      <div key={page} className="tab-card-page"
        style={{ gridTemplateColumns: `repeat(${columns}, 1fr)`, gridTemplateRows: `repeat(${rows}, 1fr)` }}>
        {sheet.codes.slice(page * sheet.perPage, (page + 1) * sheet.perPage).map(code =>
          <div key={code} className="tab-card">
            <div className="hint">{sheet.title}</div>
            <img src={sheet.images[code]} alt={`QR Code ${code}`} />
            <div className="code" style={{ fontSize: sheet.perPage <= 8 ? "26pt" : "18pt" }}>{code}</div>
            <div className="hint">Devolva ao caixa ao pagar</div>
          </div>)}
      </div>)}
  </Box>, root);
}
