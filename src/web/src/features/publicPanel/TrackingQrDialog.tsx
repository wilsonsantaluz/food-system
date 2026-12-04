import { ContentCopy, WarningAmber } from "@mui/icons-material";
import { Alert, Button, Dialog, DialogActions, DialogContent, DialogTitle, Stack, Typography } from "@mui/material";
import QRCode from "qrcode";
import { useEffect, useState } from "react";

// QR local, sem serviço externo. A credencial inicial vai no fragmento; o servidor a troca por
// cookie HttpOnly na primeira abertura.
export function TrackingQrDialog({ url, code, onClose, onPrint }: {
  url: string; code: string; onClose: () => void; onPrint?: () => Promise<{ url: string }>;
}) {
  const [image, setImage] = useState("");
  const [currentUrl, setCurrentUrl] = useState(url);
  const [printing, setPrinting] = useState(false);
  const [notice, setNotice] = useState("");
  useEffect(() => setCurrentUrl(url), [url]);
  const localHost = /^(localhost|127\.0\.0\.1|\[::1\])$/.test(window.location.hostname);
  useEffect(() => {
    let active = true;
    void QRCode.toDataURL(currentUrl, { width: 320, margin: 1, errorCorrectionLevel: "M" })
      .then(value => { if (active) setImage(value); })
      .catch(() => { if (active) setNotice("Não foi possível gerar o QR Code."); });
    return () => { active = false; };
  }, [currentUrl]);

  async function copy() {
    try {
      await navigator.clipboard.writeText(currentUrl);
      setNotice("Link copiado.");
    } catch {
      setNotice("Copie o endereço manualmente.");
    }
  }

  async function print() {
    if (!onPrint || printing) return;
    setPrinting(true);
    setNotice("");
    try {
      const result = await onPrint();
      setCurrentUrl(result.url);
      setNotice("Comprovante não fiscal enviado para a fila de impressão.");
    } catch {
      setNotice("Não foi possível enfileirar o comprovante. Tente novamente.");
    } finally {
      setPrinting(false);
    }
  }

  return <Dialog open onClose={onClose} fullWidth maxWidth="xs">
    <DialogTitle>Rastreio do pedido {code}</DialogTitle>
    <DialogContent dividers>
      <Stack spacing={2} alignItems="center">
        {image && <BoxImage src={image} alt={`QR Code do rastreio ${code}`} />}
        <Typography variant="body2" color="text.secondary" sx={{ wordBreak: "break-all", textAlign: "center" }}>
          {currentUrl}
        </Typography>
        {localHost && <Alert severity="warning" icon={<WarningAmber />}>
          O endereço atual é localhost. Para abrir em outro dispositivo, acesse o PDV pelo endereço
          de rede do servidor antes de gerar o QR Code.
        </Alert>}
        <Typography variant="caption" color="text.secondary">
          O comprovante impresso é opcional e não é documento fiscal.
        </Typography>
        {notice && <Alert severity="info">{notice}</Alert>}
      </Stack>
    </DialogContent>
    <DialogActions sx={{ p: 2, flexWrap: "wrap", gap: 1 }}>
      <Button onClick={onClose}>Fechar</Button>
      {onPrint && <Button variant="outlined" disabled={printing} onClick={() => void print()}>
        {printing ? "Enfileirando..." : "Imprimir comprovante"}</Button>}
      <Button variant="contained" startIcon={<ContentCopy />} onClick={() => void copy()}>Copiar link</Button>
    </DialogActions>
  </Dialog>;
}

function BoxImage({ src, alt }: { src: string; alt: string }) {
  return <img src={src} alt={alt} width={280} height={280} style={{ maxWidth: "100%", height: "auto" }} />;
}
