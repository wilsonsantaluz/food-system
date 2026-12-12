import { Close } from "@mui/icons-material";
import { Alert, Button, Dialog, DialogContent, DialogTitle, IconButton, useMediaQuery } from "@mui/material";
import { useTheme } from "@mui/material/styles";
import type { Api, MenuItem } from "../../../shared/api/client";
import { ProductGrid } from "./ProductGrid";

export function CatalogDialog({ open, orderLabel, items, categories, api, token, companyId, loading, error,
  onRetry, onClose, onPick }: {
  open: boolean; orderLabel: string; items: MenuItem[]; categories: string[]; api: Api; token: string;
  companyId: string; loading: boolean; error: string | null; onRetry: () => void;
  onClose: () => void; onPick: (item: MenuItem) => void;
}) {
  const theme = useTheme();
  const fullScreen = useMediaQuery(theme.breakpoints.down("sm"));

  return <Dialog open={open} onClose={onClose} fullWidth maxWidth="xl" fullScreen={fullScreen}
    aria-labelledby="pdv-catalog-title">
    <DialogTitle id="pdv-catalog-title" sx={{ pr: 6 }}>
      Adicionar produtos · {orderLabel}
      <IconButton aria-label="Fechar catálogo" onClick={onClose}
        sx={{ position: "absolute", right: 8, top: 8 }}>
        <Close />
      </IconButton>
    </DialogTitle>
    <DialogContent dividers sx={{ minHeight: 0 }}>
      {loading && <Alert severity="info" role="status">Carregando cardápio…</Alert>}
      {error && <Alert severity="error" action={<Button color="inherit" onClick={onRetry}>Tentar novamente</Button>}>
        {error}
      </Alert>}
      {!loading && !error && <ProductGrid items={items} categories={categories}
        api={api} token={token} companyId={companyId} onPick={onPick} />}
    </DialogContent>
  </Dialog>;
}
