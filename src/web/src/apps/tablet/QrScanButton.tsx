import Alert from "@mui/material/Alert";
import Box from "@mui/material/Box";
import Button from "@mui/material/Button";
import Dialog from "@mui/material/Dialog";
import DialogActions from "@mui/material/DialogActions";
import DialogContent from "@mui/material/DialogContent";
import DialogTitle from "@mui/material/DialogTitle";
import QrCodeScannerIcon from "@mui/icons-material/QrCodeScanner";
import { useEffect, useRef, useState } from "react";

// Leitura do QR Code do cartão-comanda pela câmera do tablet. Depende do BarcodeDetector do navegador
// (Chrome/Android) e de HTTPS; sem eles o botão nem aparece e o cliente digita o código.
type Detector = { detect: (source: CanvasImageSource) => Promise<{ rawValue: string }[]> };
type DetectorCtor = new (options: { formats: string[] }) => Detector;

export function qrScanSupported(): boolean {
  if (typeof window === "undefined" || typeof navigator === "undefined") return false;
  const scope = window as unknown as { BarcodeDetector?: DetectorCtor };
  return typeof scope.BarcodeDetector === "function" && Boolean(navigator.mediaDevices?.getUserMedia);
}

export function QrScanButton({ onCode, disabled = false, label = "Ler QR Code do cartão" }: {
  onCode: (code: string) => void; disabled?: boolean; label?: string;
}) {
  const [open, setOpen] = useState(false);
  if (!qrScanSupported()) return null;
  return <>
    <Button variant="outlined" startIcon={<QrCodeScannerIcon />} disabled={disabled} onClick={() => setOpen(true)}
      sx={{ minHeight: 56 }}>{label}</Button>
    {open && <ScanDialog onClose={() => setOpen(false)} onCode={code => { setOpen(false); onCode(code); }} />}
  </>;
}

function ScanDialog({ onClose, onCode }: { onClose: () => void; onCode: (code: string) => void }) {
  const video = useRef<HTMLVideoElement>(null);
  const [problem, setProblem] = useState("");
  useEffect(() => {
    let stopped = false;
    let stream: MediaStream | null = null;
    let timer = 0;
    async function start() {
      try {
        const Ctor = (window as unknown as { BarcodeDetector: DetectorCtor }).BarcodeDetector;
        const detector = new Ctor({ formats: ["qr_code"] });
        stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: "environment" }, audio: false });
        if (stopped || !video.current) { stream.getTracks().forEach(track => track.stop()); return; }
        video.current.srcObject = stream;
        await video.current.play();
        const tick = async () => {
          if (stopped || !video.current) return;
          try {
            const found = await detector.detect(video.current);
            const value = found[0]?.rawValue?.trim();
            if (value) { onCode(value.slice(0, 20)); return; }
          } catch { /* quadro sem leitura: tenta de novo */ }
          timer = window.setTimeout(() => void tick(), 250);
        };
        void tick();
      } catch {
        setProblem("Não foi possível usar a câmera. Permita o acesso ou digite o código do cartão.");
      }
    }
    void start();
    return () => { stopped = true; window.clearTimeout(timer); stream?.getTracks().forEach(track => track.stop()); };
  }, [onCode]);
  return <Dialog open onClose={onClose} fullWidth maxWidth="sm">
    <DialogTitle>Aponte a câmera para o QR Code</DialogTitle>
    <DialogContent>
      {problem
        ? <Alert severity="warning" role="alert">{problem}</Alert>
        : <Box component="video" ref={video} muted playsInline aria-label="Câmera"
            sx={{ width: "100%", borderRadius: 2, bgcolor: "common.black", maxHeight: "60vh" }} />}
    </DialogContent>
    <DialogActions><Button onClick={onClose} sx={{ minHeight: 48 }}>Cancelar</Button></DialogActions>
  </Dialog>;
}
