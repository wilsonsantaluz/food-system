import { useEffect, useRef, useState } from "react";
import {
  Box, Button, CircularProgress, IconButton, Stack, Typography,
} from "@mui/material";
import AddPhotoAlternateRounded from "@mui/icons-material/AddPhotoAlternateRounded";
import DeleteOutlineRounded from "@mui/icons-material/DeleteOutlineRounded";
import ImageOutlined from "@mui/icons-material/ImageOutlined";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { adminApi } from "./adminApi";

const MAX_IMAGE_BYTES = 5 * 1024 * 1024;
const ACCEPTED_TYPES = ["image/png", "image/jpeg", "image/webp"];

function fileToBase64(file: File): Promise<string> {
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
export function ProductImageField({ token, companyId, productId, canWrite }: {
  token: string; companyId: string; productId?: string; canWrite: boolean;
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

  async function choose(file: File | null | undefined) {
    if (!file || !productId) return;
    if (!ACCEPTED_TYPES.includes(file.type)) {
      setError("Formato inválido. Envie PNG, JPEG ou WebP.");
      return;
    }
    if (file.size > MAX_IMAGE_BYTES) {
      setError("A imagem deve ter no máximo 5 MB.");
      return;
    }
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
        {primary && token && companyId
          ? <ImagePreview token={token} companyId={companyId} imageId={primary.id} />
          : <ImageOutlined fontSize="small" />}
      </Box>
      <Box sx={{ minWidth: 0, flex: 1 }}>
        {!productId
          ? <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>
              Salve o produto para enviar a foto exibida no cardápio e no tablet.
            </Typography>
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
