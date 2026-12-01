import Box from "@mui/material/Box";
import RestaurantIcon from "@mui/icons-material/Restaurant";
import { useState } from "react";

/** Foto do produto pela credencial do terminal; sem foto (ou falha), um ícone neutro. */
export function ProductPhoto({ url, height, width }: { url: string | null; height: number; width?: number | string }) {
  const [failed, setFailed] = useState(false);
  if (!url || failed)
    return <Box aria-hidden sx={{ height, width: width ?? "100%", flexShrink: 0, display: "grid", placeItems: "center",
      bgcolor: "action.hover", borderRadius: width ? 2 : 0 }}>
      <RestaurantIcon sx={{ fontSize: Math.min(48, height / 2), color: "text.disabled" }} />
    </Box>;
  return <Box component="img" src={url} alt="" loading="lazy" decoding="async" onError={() => setFailed(true)}
    sx={{ display: "block", width: width ?? "100%", height, objectFit: "cover", flexShrink: 0,
      borderRadius: width ? 2 : 0 }} />;
}
