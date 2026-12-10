import { useEffect, useState } from "react";
import { createPortal } from "react-dom";
import { Box, Button, Typography } from "@mui/material";
import PrintRounded from "@mui/icons-material/PrintRounded";

/** Folha de QR Codes para imprimir: cada item é um cartão/placa com o QR (que carrega só o texto de `code`). */
export type QrSheet = {
  codes: string[]; images: Record<string, string>; perPage: number;
  /** Linha pequena acima do QR (ex.: "Cartão-comanda") e abaixo do código (ex.: "Devolva ao caixa ao pagar"). */
  header: string; footer: string; summary: string;
};

/** Folha de impressão: tela cheia na prévia; ao imprimir, só ela sai (o resto da página é ocultado). */
export function QrPrintSheet({ sheet, onClose }: { sheet: QrSheet; onClose: () => void }) {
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
        {sheet.summary} · {sheet.perPage} por folha · {Math.ceil(sheet.codes.length / sheet.perPage)} folha(s)
      </Typography>
      <Button variant="contained" startIcon={<PrintRounded />} onClick={() => window.print()}>Imprimir</Button>
      <Button onClick={onClose}>Fechar</Button>
    </Box>
    {Array.from({ length: Math.ceil(sheet.codes.length / sheet.perPage) }, (_, page) =>
      <div key={page} className="tab-card-page"
        style={{ gridTemplateColumns: `repeat(${columns}, 1fr)`, gridTemplateRows: `repeat(${rows}, 1fr)` }}>
        {sheet.codes.slice(page * sheet.perPage, (page + 1) * sheet.perPage).map(code =>
          <div key={code} className="tab-card">
            <div className="hint">{sheet.header}</div>
            <img src={sheet.images[code]} alt={`QR Code ${code}`} />
            <div className="code" style={{ fontSize: sheet.perPage <= 8 ? "26pt" : "18pt" }}>{code}</div>
            <div className="hint">{sheet.footer}</div>
          </div>)}
      </div>)}
  </Box>, root);
}
