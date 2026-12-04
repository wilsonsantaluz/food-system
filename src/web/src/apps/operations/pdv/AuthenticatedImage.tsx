import { Restaurant } from "@mui/icons-material";
import { Box } from "@mui/material";
import { useEffect, useState } from "react";
import type { Api } from "../../../shared/api/client";

/** Foto do catálogo pela URL autenticada; falha ou ausência mantém um marcador neutro. */
export function AuthenticatedImage({ api, token, companyId, imageId, alt, height = 150 }: {
  api: Api; token: string; companyId: string; imageId: string | null; alt: string; height?: number;
}) {
  const [url, setUrl] = useState("");
  useEffect(() => {
    let alive = true;
    let created = "";
    setUrl("");
    if (!imageId) return;
    api.imageUrl(token, companyId, imageId).then(value => {
      created = value;
      if (alive) setUrl(value); else URL.revokeObjectURL(value);
    }).catch(() => { /* imagem opcional */ });
    return () => { alive = false; if (created) URL.revokeObjectURL(created); };
  }, [api, token, companyId, imageId]);

  if (!url) {
    return <Box aria-hidden sx={{ height, display: "grid", placeItems: "center", bgcolor: "action.hover" }}>
      <Restaurant sx={{ fontSize: Math.min(48, height / 2), color: "text.disabled" }} />
    </Box>;
  }
  return <Box component="img" src={url} alt={alt} loading="lazy" decoding="async"
    sx={{ width: "100%", height, objectFit: "cover", display: "block" }} />;
}
