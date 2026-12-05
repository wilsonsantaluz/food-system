import { useEffect, useMemo, useState } from "react";
import {
  Box, Button, CircularProgress, IconButton, Stack, TextField, Typography, MenuItem,
} from "@mui/material";
import AddPhotoAlternateRounded from "@mui/icons-material/AddPhotoAlternateRounded";
import DeleteOutlineRounded from "@mui/icons-material/DeleteOutlineRounded";
import BrokenImageRounded from "@mui/icons-material/BrokenImageRounded";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import type { ProductImage, ResourceRow } from "../../shared/api/admin";
import { adminApi } from "./adminApi";
import {
  ConfirmDialog, EntityModal, ImageUpload,
} from "../../shared/components/admin/forms";
import {
  EmptyState, ErrorState, LoadingState, PageHeader, PermissionGuard,
  StatusBadge,
} from "../../shared/components/admin/primitives";
import { formatDateTime } from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";

const MAX_IMAGE_BYTES = 5 * 1024 * 1024;
const ACCEPTED_TYPES = ["image/png", "image/jpeg", "image/webp"];

function formatBytes(bytes: number | undefined) {
  if (!bytes) return "—";
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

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
function Thumbnail({ token, companyId, imageId, mediaType }: {
  token: string; companyId: string; imageId: string; mediaType: string;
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

  return <Box sx={{ width: "100%", aspectRatio: "4 / 3", borderRadius: 1.5,
    backgroundColor: "background.default", border: 1, borderColor: "divider",
    display: "grid", placeItems: "center", overflow: "hidden", color: "text.secondary" }}>
    {failed
      ? <Stack alignItems="center" spacing={0.5}>
          <BrokenImageRounded fontSize="small" />
          <Typography sx={{ fontSize: 11.5 }}>Falha ao carregar</Typography>
        </Stack>
      : url
        ? <Box component="img" src={url} alt={`Imagem ${mediaType}`}
            sx={{ width: "100%", height: "100%", objectFit: "cover" }} />
        : <CircularProgress size={20} />}
  </Box>;
}

function ImageCard({ image, token, companyId, canWrite, onDelete }: {
  image: ProductImage; token: string; companyId: string; canWrite: boolean;
  onDelete: (image: ProductImage) => void;
}) {
  return <Box sx={{ border: 1, borderColor: "divider", borderRadius: 1.5, overflow: "hidden",
    backgroundColor: "background.paper", display: "flex", flexDirection: "column" }}>
    <Box sx={{ p: 1.25, pb: 0 }}>
      <Thumbnail token={token} companyId={companyId} imageId={image.id}
        mediaType={image.media_type} />
    </Box>
    <Stack direction="row" spacing={1} alignItems="flex-start" justifyContent="space-between"
      sx={{ p: 1.5, flex: 1 }}>
      <Box sx={{ minWidth: 0 }}>
        <StatusBadge label={image.media_type.replace("image/", "").toUpperCase()} tone="info" />
        <Typography sx={{ fontSize: 12.5, color: "text.secondary", mt: 0.75 }}>
          {formatBytes(image.byte_size)}
          {image.width && image.height ? ` · ${image.width}×${image.height}` : ""}
        </Typography>
        <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>
          {formatDateTime(image.created_at)}
        </Typography>
      </Box>
      {canWrite && <IconButton size="small" aria-label="Remover imagem" color="error"
        onClick={() => onDelete(image)}>
        <DeleteOutlineRounded fontSize="small" />
      </IconButton>}
    </Stack>
  </Box>;
}

export function ProductImagesPage() {
  const auth = useOperationsAuth();
  const client = useQueryClient();
  const token = auth.token;
  const companyId = auth.selected?.company.id ?? "";
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("catalog.read") || permissions.includes("catalog.write");
  const canWrite = permissions.includes("catalog.write");

  const [productId, setProductId] = useState("");
  const [uploadOpen, setUploadOpen] = useState(false);
  const [file, setFile] = useState<File | null>(null);
  const [preview, setPreview] = useState<string | null>(null);
  const [uploading, setUploading] = useState(false);
  const [uploadError, setUploadError] = useState("");
  const [selected, setSelected] = useState<ProductImage | null>(null);
  const [deleting, setDeleting] = useState(false);
  const [deleteError, setDeleteError] = useState("");

  const products = useQuery({
    queryKey: ["admin-images-products", companyId],
    queryFn: () => adminApi.lookup(token!, "company", companyId, "products"),
    enabled: canRead && Boolean(token) && Boolean(companyId),
    staleTime: 60_000,
  });

  const images = useQuery({
    queryKey: ["admin-product-images", companyId, productId],
    queryFn: () => adminApi.productImages(token!, companyId, productId),
    enabled: canRead && Boolean(token) && Boolean(companyId) && Boolean(productId),
  });

  const productOptions = useMemo(() => (products.data ?? []).map((row: ResourceRow) => ({
    value: row.id,
    label: [row.code, row.description ?? row.name].filter(Boolean).join(" · ") || row.id,
  })), [products.data]);

  const selectedProduct = productOptions.find(option => option.value === productId);

  useEffect(() => {
    if (!file) { setPreview(null); return; }
    const url = URL.createObjectURL(file);
    setPreview(url);
    return () => URL.revokeObjectURL(url);
  }, [file]);

  function openUpload() {
    setFile(null);
    setUploadError("");
    setUploadOpen(true);
  }

  function chooseFile(next: File | null) {
    setUploadError("");
    if (!next) { setFile(null); return; }
    if (!ACCEPTED_TYPES.includes(next.type)) {
      setFile(null);
      setUploadError("Formato inválido. Envie PNG, JPEG ou WebP.");
      return;
    }
    if (next.size > MAX_IMAGE_BYTES) {
      setFile(null);
      setUploadError("A imagem deve ter no máximo 5 MB.");
      return;
    }
    setFile(next);
  }

  async function upload() {
    if (!token || !file || !productId) return;
    setUploading(true);
    setUploadError("");
    try {
      const dataBase64 = await fileToBase64(file);
      await adminApi.addProductImage(token, companyId, productId, {
        mediaType: file.type, dataBase64,
      });
      await client.invalidateQueries({ queryKey: ["admin-product-images", companyId, productId] });
      setUploadOpen(false);
      setFile(null);
    } catch (cause) {
      setUploadError(cause instanceof Error ? cause.message : "Não foi possível enviar a imagem.");
    } finally {
      setUploading(false);
    }
  }

  async function remove() {
    if (!token || !selected) return;
    setDeleting(true);
    setDeleteError("");
    try {
      await adminApi.removeProductImage(token, companyId, selected.id);
      await client.invalidateQueries({ queryKey: ["admin-product-images", companyId, productId] });
      setSelected(null);
    } catch (cause) {
      setDeleteError(cause instanceof Error ? cause.message : "Não foi possível remover a imagem.");
    } finally {
      setDeleting(false);
    }
  }

  let content;
  if (!canRead) {
    content = <EmptyState title="Sem acesso ao catálogo"
      description="Seu perfil não tem permissão para consultar produtos e imagens." />;
  } else if (!productId) {
    content = <EmptyState title="Selecione um produto"
      description="Escolha um produto no topo da tela para ver e gerenciar as imagens." />;
  } else if (images.isLoading) {
    content = <LoadingState rows={4} />;
  } else if (images.isError) {
    content = <ErrorState message={images.error instanceof Error ? images.error.message
      : "Não foi possível carregar as imagens do produto."}
      onRetry={() => void images.refetch()} />;
  } else if (!images.data?.length) {
    content = <EmptyState title="Nenhuma imagem cadastrada"
      description="Envie a primeira foto deste produto para exibi-la no cardápio e no tablet."
      action={canWrite
        ? <Button variant="contained" startIcon={<AddPhotoAlternateRounded />}
            onClick={openUpload}>Enviar imagem</Button>
        : undefined} />;
  } else {
    content = <Box sx={{ p: 2 }}>
      <Box sx={{ display: "grid", gap: 2,
        gridTemplateColumns: { xs: "1fr", sm: "repeat(2, 1fr)", lg: "repeat(3, 1fr)",
          xl: "repeat(4, 1fr)" } }}>
        {images.data.map(image => <ImageCard key={image.id} image={image} token={token!}
          companyId={companyId} canWrite={canWrite}
          onDelete={value => { setDeleteError(""); setSelected(value); }} />)}
      </Box>
    </Box>;
  }

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Imagens do produto"
      description="Fotos usadas no cardápio, no tablet e nos canais de autoatendimento."
      actions={<>
        <TextField select size="small" label="Produto" value={productId}
          onChange={event => setProductId(event.target.value)}
          sx={{ minWidth: 260 }} disabled={products.isLoading}>
          <MenuItem value="">Selecione…</MenuItem>
          {productOptions.map(option =>
            <MenuItem key={option.value} value={option.value}>{option.label}</MenuItem>)}
        </TextField>
        <PermissionGuard permissions={permissions} required="catalog.write">
          <Button variant="contained" startIcon={<AddPhotoAlternateRounded />}
            disabled={!productId} onClick={openUpload}>Enviar imagem</Button>
        </PermissionGuard>
      </>} />

    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 1.5, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <Stack direction="row" spacing={1.5} alignItems="center"
        sx={{ px: 2, py: 1.25, borderBottom: 1, borderColor: "divider" }}>
        <Typography sx={{ fontWeight: 600, fontSize: 14, minWidth: 0, overflow: "hidden",
          textOverflow: "ellipsis", whiteSpace: "nowrap" }}>
          {selectedProduct ? selectedProduct.label : "Imagens"}
        </Typography>
        <Box sx={{ flex: 1 }} />
        {images.data && <Typography sx={{ fontSize: 13, color: "text.secondary", flex: "none" }}>
          {images.data.length} {images.data.length === 1 ? "imagem" : "imagens"}
        </Typography>}
      </Stack>
      {products.isError && <ErrorState message={products.error instanceof Error
        ? products.error.message : "Não foi possível carregar os produtos."}
        onRetry={() => void products.refetch()} />}
      {products.isLoading ? <LoadingState rows={2} /> : content}
    </Box>

    <EntityModal open={uploadOpen} title="Enviar imagem do produto"
      description="A imagem é enviada como base64 no corpo JSON, conforme o contrato da API."
      onClose={() => setUploadOpen(false)} onSubmit={() => void upload()}
      submitLabel="Enviar" busy={uploading} error={uploadError}>
      <ImageUpload value={preview} onSelect={chooseFile} label="Arquivo da imagem" />
      {file && <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>
        {file.name} · {formatBytes(file.size)}
      </Typography>}
    </EntityModal>

    <ConfirmDialog open={selected !== null} title="Remover imagem"
      message={<>A imagem será removida do produto <strong>{selectedProduct?.label}</strong>.
        Esta ação não pode ser desfeita.</>}
      confirmLabel="Remover" busy={deleting} error={deleteError}
      onClose={() => setSelected(null)} onConfirm={() => void remove()} />
  </Box>;
}
