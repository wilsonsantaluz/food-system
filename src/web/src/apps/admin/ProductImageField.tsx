import { useEffect, useRef, useState } from "react";
import {
  Box, Button, CircularProgress, IconButton, Stack, Typography,
} from "@mui/material";
import AddPhotoAlternateRounded from "@mui/icons-material/AddPhotoAlternateRounded";
import DeleteOutlineRounded from "@mui/icons-material/DeleteOutlineRounded";
import ImageOutlined from "@mui/icons-material/ImageOutlined";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { adminApi } from "./adminApi";

export const MAX_IMAGE_BYTES = 5 * 1024 * 1024;
export const ACCEPTED_TYPES = ["image/png", "image/jpeg", "image/webp"];

export function fileToBase64(file: File): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => {
      const result = typeof reader.result === "string" ? reader.result : "";
      const comma = result.indexOf(",");
      resolve(comma >= 0 ? result.slice(comma + 1) : result);
    };
    reader.onerror = () => reject(reader.error ?? new Error("Falha ao ler o arquivo."));
    reader.readAsDataURL(file);
  });
}

/** Mensagem de erro para um arquivo inválido ou "" quando serve. */
export function imageFileProblem(file: File): string {
  if (!ACCEPTED_TYPES.includes(file.type)) return "Formato inválido. Envie PNG, JPEG ou WebP.";
  if (file.size > MAX_IMAGE_BYTES) return "A imagem deve ter no máximo 5 MB.";
  return "";
}

/** Envia a imagem principal de um produto já gravado. */
export async function uploadProductImage(token: string, companyId: string, productId: string, file: File) {
  const dataBase64 = await fileToBase64(file);
  return adminApi.addProductImage(token, companyId, productId, { mediaType: file.type, dataBase64 });
}

/** Miniatura do produto (primeira imagem) ou um placeholder; busca só quando montada. */
export function ProductThumb({ token, companyId, productId, size = 48, pending }: {
  token: string; companyId: string; productId?: string; size?: number; pending?: File | null;
}) {
  const images = useQuery({
    queryKey: ["admin-product-images", companyId, productId],
    queryFn: () => adminApi.productImages(token, companyId, productId!),
    enabled: Boolean(token) && Boolean(companyId) && Boolean(productId) && !pending,
    staleTime: 5 * 60_000,
  });
  const [pendingUrl, setPendingUrl] = useState<string | null>(null);
  useEffect(() => {
    if (!pending) { setPendingUrl(null); return; }
    const url = URL.createObjectURL(pending);
    setPendingUrl(url);
    return () => URL.revokeObjectURL(url);
  }, [pending]);
  const primary = images.data?.[0];
  return <Box sx={{ width: size, height: size, borderRadius: 1.5, border: 1, borderColor: "divider", flex: "none",
    backgroundColor: "action.hover", display: "grid", placeItems: "center", overflow: "hidden", color: "text.secondary" }}>
    {pendingUrl
      ? <Box component="img" src={pendingUrl} alt="Imagem selecionada" sx={{ width: "100%", height: "100%", objectFit: "cover" }} />
      : primary
        ? <ImagePreview token={token} companyId={companyId} imageId={primary.id} />
        : <ImageOutlined fontSize="small" aria-label="Sem imagem" />}
  </Box>;
}

/** Miniatura autenticada: o conteúdo exige Bearer, então lê como blob e revoga a URL. */
function ImagePreview({ token, companyId, imageId }: {
  token: string; companyId: string; imageId: string;
}) {
  const [url, setUrl] = useState<string | null>(null);
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    let active = true;
    let objectUrl: string | null = null;
    setUrl(null);
    setFailed(false);
    adminApi.productImageContent(token, companyId, imageId).then(blob => {
      if (!active) return;
      objectUrl = URL.createObjectURL(blob);
      setUrl(objectUrl);
    }).catch(() => { if (active) setFailed(true); });
    return () => {
      active = false;
      if (objectUrl) URL.revokeObjectURL(objectUrl);
    };
  }, [token, companyId, imageId]);

  if (failed) return <Typography sx={{ fontSize: 11.5, color: "text.secondary" }}>
    Falha ao carregar
  </Typography>;
  if (!url) return <CircularProgress size={18} />;
  return <Box component="img" src={url} alt="Imagem principal do produto"
    sx={{ width: "100%", height: "100%", objectFit: "cover" }} />;
}

/**
 * Campo "Imagem do produto" do editor de produtos, equivalente ao TRhemImagePicker do
 * Desktop: mostra a imagem principal, permite enviar/trocar e remover. A API exige o id do
 * produto, então em um cadastro novo o envio fica disponível depois de salvar.
 */
export function ProductImageField({ token, companyId, productId, canWrite, pending, onPending }: {
  token: string; companyId: string; productId?: string; canWrite: boolean;
  /** Produto ainda não gravado: a imagem escolhida fica no rascunho e é enviada após a criação. */
  pending?: File | null; onPending?: (file: File | null) => void;
}) {
  const client = useQueryClient();
  const inputRef = useRef<HTMLInputElement>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  const images = useQuery({
    queryKey: ["admin-product-images", companyId, productId],
    queryFn: () => adminApi.productImages(token, companyId, productId!),
    enabled: Boolean(token) && Boolean(companyId) && Boolean(productId),
  });

  const primary = images.data?.[0];
  const [pendingUrl, setPendingUrl] = useState<string | null>(null);
  useEffect(() => {
    if (!pending) { setPendingUrl(null); return; }
    const url = URL.createObjectURL(pending);
    setPendingUrl(url);
    return () => URL.revokeObjectURL(url);
  }, [pending]);

  async function choose(file: File | null | undefined) {
    if (!file) return;
    const problem = imageFileProblem(file);
    if (problem) { setError(problem); return; }
    if (!productId) { setError(""); onPending?.(file); if (inputRef.current) inputRef.current.value = ""; return; }
    setBusy(true);
    setError("");
    try {
      const dataBase64 = await fileToBase64(file);
      await adminApi.addProductImage(token, companyId, productId, {
        mediaType: file.type, dataBase64,
      });
      await client.invalidateQueries({ queryKey: ["admin-product-images", companyId, productId] });
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "Não foi possível enviar a imagem.");
    } finally {
      setBusy(false);
      if (inputRef.current) inputRef.current.value = "";
    }
  }

  async function remove() {
    if (!primary) return;
    setBusy(true);
    setError("");
    try {
      await adminApi.removeProductImage(token, companyId, primary.id);
      await client.invalidateQueries({ queryKey: ["admin-product-images", companyId, productId] });
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "Não foi possível remover a imagem.");
    } finally {
      setBusy(false);
    }
  }

  return <Box sx={{ border: 1, borderColor: "divider", borderRadius: 1.5, p: 1.5,
    backgroundColor: "background.default" }}>
    <Typography sx={{ fontSize: 12.5, fontWeight: 600, color: "text.secondary",
      textTransform: "uppercase", letterSpacing: "0.03em", mb: 1 }}>
      Imagem do produto
    </Typography>
    <Stack direction="row" spacing={1.5} alignItems="center">
      <Box sx={{ width: 96, height: 72, borderRadius: 1.5, border: 1, borderColor: "divider",
        backgroundColor: "background.paper", display: "grid", placeItems: "center",
        overflow: "hidden", flex: "none", color: "text.secondary" }}>
        {pendingUrl
          ? <Box component="img" src={pendingUrl} alt="Imagem selecionada"
            sx={{ width: "100%", height: "100%", objectFit: "cover" }} />
          : primary && token && companyId
            ? <ImagePreview token={token} companyId={companyId} imageId={primary.id} />
            : <ImageOutlined fontSize="small" />}
      </Box>
      <Box sx={{ minWidth: 0, flex: 1 }}>
        {!productId && !onPending
          ? <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>
              Salve o produto para enviar a foto exibida no cardápio e no tablet.
            </Typography>
          : !productId
            ? <>
              <Typography sx={{ fontSize: 12.5, color: "text.secondary", mb: 0.75 }}>
                {pending ? `${pending.name} — será enviada ao salvar o produto.` : "A foto é enviada ao salvar o produto."}
              </Typography>
              <Stack direction="row" spacing={0.5} alignItems="center">
                <Button size="small" variant="outlined" startIcon={<AddPhotoAlternateRounded />}
                  disabled={!canWrite} onClick={() => inputRef.current?.click()}>
                  {pending ? "Trocar" : "Escolher imagem"}</Button>
                {pending && <IconButton size="small" aria-label="Remover imagem selecionada" color="error"
                  onClick={() => onPending?.(null)}><DeleteOutlineRounded fontSize="small" /></IconButton>}
              </Stack>
            </>
          : <>
              <Typography sx={{ fontSize: 12.5, color: "text.secondary", mb: 0.75 }}>
                {primary ? "Imagem principal do cardápio."
                  : "Nenhuma imagem cadastrada para este produto."}
              </Typography>
              <Stack direction="row" spacing={0.5} alignItems="center">
                <Button size="small" variant="outlined" startIcon={<AddPhotoAlternateRounded />}
                  disabled={!canWrite || busy} onClick={() => inputRef.current?.click()}>
                  {primary ? "Trocar" : "Enviar imagem"}
                </Button>
                {primary && canWrite && <IconButton size="small" aria-label="Remover imagem"
                  color="error" disabled={busy} onClick={() => void remove()}>
                  <DeleteOutlineRounded fontSize="small" />
                </IconButton>}
                {busy && <CircularProgress size={16} />}
              </Stack>
            </>}
        {error && <Typography sx={{ fontSize: 12, color: "error.main", mt: 0.5 }}>
          {error}
        </Typography>}
      </Box>
      <Box component="input" ref={inputRef} type="file" hidden
        accept={ACCEPTED_TYPES.join(",")}
        onChange={event => void choose(event.target.files?.[0])} />
    </Stack>
  </Box>;
}
