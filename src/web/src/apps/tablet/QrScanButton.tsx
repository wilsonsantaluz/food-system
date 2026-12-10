import Alert from "@mui/material/Alert";
import Box from "@mui/material/Box";
import Button from "@mui/material/Button";
import Dialog from "@mui/material/Dialog";
import DialogActions from "@mui/material/DialogActions";
import DialogContent from "@mui/material/DialogContent";
import DialogTitle from "@mui/material/DialogTitle";
import QrCodeScannerIcon from "@mui/icons-material/QrCodeScanner";
import jsQR from "jsqr";
import { useEffect, useRef, useState } from "react";

// Leitura do QR Code do cartão-comanda. Câmera ao vivo quando a página é segura (HTTPS) e o navegador deixa;
// usa o BarcodeDetector do navegador se existir e, senão, a biblioteca jsQR. Sem câmera ao vivo (HTTP, ou
// permissão negada), "Fotografar o QR Code" abre a câmera do aparelho e lê a foto. O botão sempre aparece.
type Detector = { detect: (source: CanvasImageSource) => Promise<{ rawValue: string }[]> };
type DetectorCtor = new (options: { formats: string[] }) => Detector;

const maxCodeLength = 20;

export function liveCameraAvailable(): boolean {
  return typeof navigator !== "undefined" && typeof window !== "undefined" && window.isSecureContext !== false &&
    Boolean(navigator.mediaDevices?.getUserMedia);
}

function nativeDetector(): Detector | null {
  if (typeof window === "undefined") return null;
  const Ctor = (window as unknown as { BarcodeDetector?: DetectorCtor }).BarcodeDetector;
  if (typeof Ctor !== "function") return null;
  try { return new Ctor({ formats: ["qr_code"] }); } catch { return null; }
}

/** Texto do QR em um quadro (vídeo ou imagem), ou null. Reduz o quadro para agilizar o jsQR. */
async function readFrame(source: HTMLVideoElement | HTMLImageElement, detector: Detector | null): Promise<string | null> {
  if (detector) {
    try {
      const found = await detector.detect(source);
      const value = found[0]?.rawValue?.trim();
      if (value) return value;
    } catch { /* cai para o jsQR */ }
  }
  const width = source instanceof HTMLVideoElement ? source.videoWidth : source.naturalWidth;
  const height = source instanceof HTMLVideoElement ? source.videoHeight : source.naturalHeight;
  if (!width || !height) return null;
  const scale = Math.min(1, 800 / Math.max(width, height));
  const canvas = document.createElement("canvas");
  canvas.width = Math.round(width * scale);
  canvas.height = Math.round(height * scale);
  const context = canvas.getContext("2d", { willReadFrequently: true });
  if (!context) return null;
  context.drawImage(source, 0, 0, canvas.width, canvas.height);
  const image = context.getImageData(0, 0, canvas.width, canvas.height);
  return jsQR(image.data, image.width, image.height, { inversionAttempts: "attemptBoth" })?.data.trim() || null;
}

export function QrScanButton({ onCode, disabled = false, primary = false, label = "Ler QR Code do cartão" }: {
  onCode: (code: string) => void; disabled?: boolean; primary?: boolean; label?: string;
}) {
  const [live, setLive] = useState(false);
  const [problem, setProblem] = useState("");
  const photo = useRef<HTMLInputElement>(null);

  function deliver(value: string) {
    setLive(false);
    setProblem("");
    onCode(value.slice(0, maxCodeLength));
  }

  async function readPhoto(file: File | undefined) {
    if (!file) return;
    setProblem("");
    const url = URL.createObjectURL(file);
    try {
      const image = new Image();
      image.src = url;
      await image.decode();
      const value = await readFrame(image, nativeDetector());
      if (value) deliver(value);
      else setProblem("Não encontrei um QR Code na foto. Tente de novo, mais perto e com boa luz, ou digite o código.");
    } catch {
      setProblem("Não foi possível ler a foto. Digite o código do cartão.");
    } finally {
      URL.revokeObjectURL(url);
      if (photo.current) photo.current.value = "";
    }
  }

  return <>
    <Button variant={primary ? "contained" : "outlined"} size={primary ? "large" : "medium"}
      startIcon={<QrCodeScannerIcon />} disabled={disabled} fullWidth={primary}
      onClick={() => liveCameraAvailable() ? setLive(true) : photo.current?.click()} sx={{ minHeight: primary ? 64 : 56 }}>
      {label}</Button>
    <input ref={photo} type="file" accept="image/*" capture="environment" hidden aria-hidden tabIndex={-1}
      onChange={event => void readPhoto(event.target.files?.[0])} />
    {problem && <Alert severity="warning" role="alert" sx={{ mt: 1 }}>{problem}</Alert>}
    {live && <ScanDialog onClose={() => setLive(false)} onCode={deliver}
      onPhoto={() => { setLive(false); photo.current?.click(); }} />}
  </>;
}

function ScanDialog({ onClose, onCode, onPhoto }: {
  onClose: () => void; onCode: (code: string) => void; onPhoto: () => void;
}) {
  const video = useRef<HTMLVideoElement>(null);
  const [problem, setProblem] = useState("");
  useEffect(() => {
    let stopped = false;
    let stream: MediaStream | null = null;
    let timer = 0;
    async function start() {
      try {
        const detector = nativeDetector();
        stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: "environment" }, audio: false });
        if (stopped || !video.current) { stream.getTracks().forEach(track => track.stop()); return; }
        video.current.srcObject = stream;
        await video.current.play();
        const tick = async () => {
          if (stopped || !video.current) return;
          const value = await readFrame(video.current, detector);
          if (value) { onCode(value); return; }
          timer = window.setTimeout(() => void tick(), 200);
        };
        void tick();
      } catch {
        setProblem("Não foi possível usar a câmera ao vivo. Permita o acesso ou fotografe o QR Code.");
      }
    }
    void start();
    return () => { stopped = true; window.clearTimeout(timer); stream?.getTracks().forEach(track => track.stop()); };
  }, [onCode]);
  return <Dialog open onClose={onClose} fullWidth maxWidth="sm">
    <DialogTitle sx={{ fontSize: { xs: 18, sm: 22 } }}>Aponte a câmera para o QR Code do cartão</DialogTitle>
    <DialogContent>
      {problem
        ? <Alert severity="warning" role="alert">{problem}</Alert>
        : <Box component="video" ref={video} muted playsInline aria-label="Câmera"
            sx={{ width: "100%", borderRadius: 2, bgcolor: "common.black", maxHeight: "55dvh", objectFit: "cover" }} />}
    </DialogContent>
    <DialogActions>
      <Button onClick={onPhoto} sx={{ minHeight: 48 }}>Fotografar o QR Code</Button>
      <Button onClick={onClose} sx={{ minHeight: 48 }}>Cancelar</Button>
    </DialogActions>
  </Dialog>;
}
