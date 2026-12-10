import { useState } from "react";
import QRCode from "qrcode";
import { Alert, Button, Snackbar } from "@mui/material";
import PrintRounded from "@mui/icons-material/PrintRounded";
import { adminApi } from "./adminApi";
import { QrPrintSheet } from "./QrPrintSheet";
import type { QrSheet } from "./QrPrintSheet";
import { ResourcePage } from "./ResourcePage";
import { findResource } from "./resources";
import { useOperationsAuth } from "../operations/AuthContext";

/** Mesas: cadastro e impressão das placas com o QR Code do código da mesa (lido pelo tablet ao iniciar). */
export function TablesPage() {
  const auth = useOperationsAuth();
  const canRead = (auth.contexts?.permissions ?? []).includes("floor.read");
  const [sheet, setSheet] = useState<QrSheet | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  async function prepare() {
    if (!auth.token) return;
    setBusy(true); setError("");
    try {
      const codes: string[] = [];
      for (let page = 1; page <= 10; page++) {
        const result = await adminApi.list<{ id: string; identification?: string }>(auth.token, "establishment",
          auth.establishmentId, "tables", { page, pageSize: 100, active: "yes", sort: "identification" });
        for (const row of result.data) if (row.identification) codes.push(String(row.identification));
        if (result.data.length < 100) break;
      }
      if (codes.length === 0) { setError("Nenhuma mesa ativa para imprimir."); return; }
      const images: Record<string, string> = {};
      await Promise.all(codes.map(async code => {
        images[code] = await QRCode.toDataURL(code, { width: 320, margin: 1, errorCorrectionLevel: "M" });
      }));
      setSheet({ codes, images, perPage: 6, header: "Mesa", footer: "O garçom lê este QR no tablet",
        summary: `${codes.length} mesas` });
    } catch {
      setError("Não foi possível preparar os QR Codes das mesas.");
    } finally { setBusy(false); }
  }

  const printButton = canRead
    ? <Button variant="outlined" startIcon={<PrintRounded />} disabled={busy} onClick={() => void prepare()}>
      {busy ? "Preparando…" : "Imprimir QR das mesas"}</Button>
    : null;
  return <>
    <ResourcePage def={findResource("tables")} extraActions={printButton} />
    {sheet && <QrPrintSheet sheet={sheet} onClose={() => setSheet(null)} />}
    <Snackbar open={error !== ""} onClose={() => setError("")} autoHideDuration={6000}>
      <Alert severity="error" onClose={() => setError("")}>{error}</Alert>
    </Snackbar>
  </>;
}
