import { Add, GridView, Search, ViewList } from "@mui/icons-material";
import { Box, ButtonBase, Card, Chip, IconButton, InputAdornment, List, ListItemButton, Stack, TextField,
  ToggleButton, ToggleButtonGroup, Typography } from "@mui/material";
import { useMemo, useState } from "react";
import { formatCents } from "../../../shared/api/client";
import type { Api, MenuItem } from "../../../shared/api/client";
import { StateView } from "../components/StateView";
import { AuthenticatedImage } from "./AuthenticatedImage";

const normalize = (text: string) => text.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().trim();

/** "A partir de R$ 30,00" quando o produto tem mais de um tamanho; o preço comum nos demais. */
function fromPrice(item: MenuItem): string {
  const prefix = item.has_sizes && (item.sizes?.length ?? 0) > 1 ? "A partir de " : "";
  return `${prefix}${formatCents(item.amount_cents)}`;
}

export function ProductGrid({ items, categories, api, token, companyId, onPick }: {
  items: MenuItem[]; categories: string[]; api: Api; token: string; companyId: string;
  onPick: (item: MenuItem) => void;
}) {
  const [search, setSearch] = useState("");
  const [category, setCategory] = useState<string | null>(null);
  const [compact, setCompact] = useState(false);
  const terms = normalize(search).split(/\s+/).filter(Boolean);
  const filtered = useMemo(() => items.filter(item => {
    if (category && item.category !== category) return false;
    const text = normalize(`${item.description} ${item.code} ${item.category}`);
    return terms.every(term => text.includes(term));
  }), [items, category, terms.join(" ")]);

  return <Stack spacing={1.25}>
    <Stack direction={{ xs: "column", sm: "row" }} spacing={1} alignItems={{ sm: "center" }}>
      <TextField value={search} onChange={event => setSearch(event.target.value)} fullWidth
        label="Buscar produto" placeholder="Nome ou código" autoFocus
        InputProps={{ startAdornment: <InputAdornment position="start"><Search /></InputAdornment> }} />
      <ToggleButtonGroup size="small" exclusive value={compact ? "list" : "grid"}
        onChange={(_, value) => { if (value) setCompact(value === "list"); }}
        aria-label="Visualização do catálogo">
        <ToggleButton value="grid" aria-label="Cartões"><GridView /></ToggleButton>
        <ToggleButton value="list" aria-label="Lista compacta"><ViewList /></ToggleButton>
      </ToggleButtonGroup>
    </Stack>
    <Stack direction="row" spacing={1} sx={{ overflowX: "auto", pb: 1 }} role="group" aria-label="Categorias">
      <Chip label="Todos" clickable color={category === null ? "primary" : "default"}
        onClick={() => setCategory(null)} />
      {categories.map(name => <Chip key={name} label={name} clickable
        color={category === name ? "primary" : "default"} onClick={() => setCategory(name)} />)}
    </Stack>
    {filtered.length === 0
      ? <StateView state="empty" title="Nenhum produto encontrado">
        Ajuste a busca ou escolha outra categoria.
      </StateView>
      : compact
        ? <List aria-label="Produtos">
          {filtered.map(item => <ListItemButton key={item.product_id} onClick={() => onPick(item)}
            disabled={item.amount_cents === null} sx={{ gap: 1.5, borderBottom: 1, borderColor: "divider" }}>
            <Box sx={{ width: 56, flex: "none", borderRadius: 1, overflow: "hidden" }}>
              <AuthenticatedImage api={api} token={token} companyId={companyId} imageId={item.image_id}
                alt="" height={56} />
            </Box>
            <Box sx={{ flex: 1, minWidth: 0 }}>
              <Typography sx={{ fontWeight: 700 }} noWrap>{item.description}</Typography>
              <Typography variant="body2" color="text.secondary">{item.code} · {item.category}</Typography>
            </Box>
            <Typography sx={{ fontWeight: 700, whiteSpace: "nowrap" }}>
              {item.amount_cents === null ? "Sem preço" : fromPrice(item)}
            </Typography>
            <Add aria-hidden />
          </ListItemButton>)}
        </List>
        : <Box sx={{ display: "grid", gap: 1.5,
          gridTemplateColumns: "repeat(auto-fill,minmax(min(150px,100%),1fr))" }}>
          {filtered.map(item => <Card key={item.product_id} variant="outlined" sx={{ overflow: "hidden",
            display: "flex", flexDirection: "column", borderRadius: 2, boxShadow: "none" }}>
            <ButtonBase onClick={() => onPick(item)} disabled={item.amount_cents === null}
              sx={{ display: "block", textAlign: "left" }} aria-label={`${item.description}, ${item.amount_cents === null
                ? "sem preço" : formatCents(item.amount_cents)}`}>
              <AuthenticatedImage api={api} token={token} companyId={companyId} imageId={item.image_id}
                alt="" height={112} />
            </ButtonBase>
            <Stack spacing={0.25} sx={{ p: 1.25, flex: 1 }}>
              <Typography sx={{ fontWeight: 700, lineHeight: 1.2,
                display: "-webkit-box", WebkitBoxOrient: "vertical", WebkitLineClamp: 2, overflow: "hidden" }}>
                {item.description}
              </Typography>
              <Typography variant="body2" color="text.secondary" noWrap>{item.code} · {item.category}</Typography>
              <Stack direction="row" alignItems="center" justifyContent="space-between" sx={{ mt: "auto" }}>
                <Typography sx={{ fontWeight: 800, fontSize: 16 }}>
                  {item.amount_cents === null ? "Sem preço" : fromPrice(item)}
                </Typography>
                <IconButton size="small" aria-label={`Adicionar ${item.description}`} color="primary"
                  disabled={item.amount_cents === null} onClick={() => onPick(item)}>
                  <Add />
                </IconButton>
              </Stack>
            </Stack>
          </Card>)}
        </Box>}
  </Stack>;
}
