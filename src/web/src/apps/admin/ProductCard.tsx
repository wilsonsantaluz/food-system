import { Box, Chip, Stack, Typography } from "@mui/material";
import type { ResourceRow } from "../../shared/api/admin";
import { formatCents } from "../../shared/api/client";
import { menusOfProduct, pendencies, priceSummary } from "./montarCardapio";
import type { Channel } from "./montarCardapio";

const text = (row: ResourceRow, field: string) => (typeof row[field] === "string" ? (row[field] as string) : "");

/** Cartão do produto na grade de "Montar cardápio": descrição, composição, preço e o que falta. */
export function ProductCard({ product, channel, now, sizes, prices, menus, menuItems, onOpen }: {
  product: ResourceRow; channel: Channel; now: string; sizes: ResourceRow[]; prices: ResourceRow[];
  menus: ResourceRow[]; menuItems: ResourceRow[];
  /** Sem `onOpen` o cartão é só visual (prévia do cardápio). */
  onOpen?: () => void;
}) {
  const summary = priceSummary(sizes, prices, product.id, channel, now);
  const menusCount = menusOfProduct(menus, menuItems, product.id).length;
  const missing = pendencies(summary, menusCount);
  return <Box component={onOpen ? "button" : "div"} type={onOpen ? "button" : undefined} onClick={onOpen}
    aria-label={onOpen ? `Abrir ${text(product, "description")}` : undefined}
    sx={theme => ({ textAlign: "left", cursor: "pointer", p: 1.5, borderRadius: 1.5, border: `1px solid ${theme.palette.divider}`,
      background: theme.palette.background.paper, color: "inherit", font: "inherit",
      "&:hover": { borderColor: theme.palette.primary.main } })}>
    <Typography sx={{ fontWeight: 600 }}>{text(product, "description")}</Typography>
    {text(product, "composition") && <Typography color="text.secondary" sx={{ fontSize: 13, display: "-webkit-box",
      WebkitLineClamp: 2, WebkitBoxOrient: "vertical", overflow: "hidden" }}>{text(product, "composition")}</Typography>}
    <Typography sx={{ mt: 0.75, fontWeight: 700 }} color={summary.cents === null ? "text.secondary" : "primary"}>
      {summary.cents === null ? "Sem preço"
        : `${summary.fromPrice ? "A partir de " : ""}${formatCents(summary.cents)}`}
    </Typography>
    <Stack direction="row" spacing={0.5} useFlexGap flexWrap="wrap" sx={{ mt: 0.75 }}>
      {summary.sizeCount > 0 && <Chip size="small" label={`${summary.sizeCount} tamanho${summary.sizeCount > 1 ? "s" : ""}`} />}
      {missing.map(item => <Chip key={item} size="small" color="warning" variant="outlined" label={item} />)}
    </Stack>
  </Box>;
}
