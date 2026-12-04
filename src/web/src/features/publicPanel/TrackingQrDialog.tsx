import { ContentCopy, WarningAmber } from "@mui/icons-material";
import { Alert, Button, Dialog, DialogActions, DialogContent, DialogTitle, Stack, Typography } from "@mui/material";
import QRCode from "qrcode";
import { useEffect, useState } from "react";

// QR local, sem serviço externo. A credencial inicial vai no fragmento; o servidor a troca por
// cookie HttpOnly na primeira abertura.
export function TrackingQrDialog({ url, code, onClose }: {
  url: string; code: string; onClose: () => void;
}) {
  const [image, setImage] = useState("");
  const [notice, setNotice] = useState("");
  const localHost = /^(localhost|127\.0\.0\.1|\[::1\])$/.test(window.location.hostname);
  useEffect(() => {
    let active = true;
    void QRCode.toDataURL(url, { width: 320, margin: 1, errorCorrectionLevel: "M" })
      .then(value => { if (active) setImage(value); })
      .catch(() => { if (active) setNotice("Não foi possível gerar o QR Code."); });
    return () => { active = false; };
  }, [url]);

  async function copy() {
    try {
      await navigator.clipboard.writeText(url);
      setNotice("Link copiado.");
    } catch {
      setNotice("Copie o endereço manualmente.");
    }
  }

  return <Dialog open onClose={onClose} fullWidth maxWidth="xs">
    <DialogTitle>Rastreio do pedido {code}</DialogTitle>
    <DialogContent dividers>
      <Stack spacing={2} alignItems="center">
        {image && <BoxImage src={image} alt={`QR Code do rastreio ${code}`} />}
        <Typography variant="body2" color="text.secondary" sx={{ wordBreak: "break-all", textAlign: "center" }}>
          {url}
        </Typography>
        {localHost && <Alert severity="warning" icon={<WarningAmber />}>
          O endereço atual é localhost. Para abrir em outro dispositivo, acesse o PDV pelo endereço
          de rede do servidor antes de gerar o QR Code.
        </Alert>}
        {notice && <Alert severity="info">{notice}</Alert>}
      </Stack>
    </DialogContent>
    <DialogActions sx={{ p: 2 }}>
      <Button onClick={onClose}>Fechar</Button>
      <Button variant="contained" startIcon={<ContentCopy />} onClick={() => void copy()}>Copiar link</Button>
    </DialogActions>
  </Dialog>;
}

function BoxImage({ src, alt }: { src: string; alt: string }) {
  return <img src={src} alt={alt} width={280} height={280} style={{ maxWidth: "100%", height: "auto" }} />;
}
