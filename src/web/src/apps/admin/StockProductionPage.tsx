import { useMemo, useState } from "react";
import { Box, Button, Stack, Typography } from "@mui/material";
import AddRounded from "@mui/icons-material/AddRounded";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { ApiError, formatCents } from "../../shared/api/client";
import { newIdempotencyKey } from "../../shared/api/admin";
import type { StockProduction } from "../../shared/api/admin";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import {
  EntityModal, FormField, QuantityField, SelectField,
} from "../../shared/components/admin/forms";
import {
  GridToolbar, PageHeader, PermissionGuard,
} from "../../shared/components/admin/primitives";
import { formatDateTime, formatMilli } from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";
import { useStockLookups } from "./StockLookups";

export function StockProductionPage() {
  const auth = useOperationsAuth();
  const lookups = useStockLookups();
  const queryClient = useQueryClient();
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("stock.read");

  const [open, setOpen] = useState(false);
  const [warehouseId, setWarehouseId] = useState("");
  const [productId, setProductId] = useState("");
  const [quantity, setQuantity] = useState<number | null>(null);
  const [recipeId, setRecipeId] = useState("");
  const [notes, setNotes] = useState("");
  const [idempotencyKey, setIdempotencyKey] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");

  const warehouseById = useMemo(() => new Map(
    lookups.warehouseOptions.map(option => [option.value, option.label])),
  [lookups.warehouseOptions]);

  const recipes = useQuery({
    queryKey: ["admin-ref", "establishment", lookups.establishmentId, "stock-recipes"],
    queryFn: () => adminApi.lookup(auth.token!, "establishment",
      lookups.establishmentId, "stock-recipes"),
    enabled: canRead && Boolean(auth.token) && Boolean(lookups.establishmentId),
    staleTime: 60_000,
  });
  const recipeOptions = useMemo(() => (recipes.data ?? []).map(row => ({
    value: row.id,
    label: [row.code, row.name ?? row.description].filter(Boolean).join(" · ") || row.id,
  })), [recipes.data]);

  const productions = useQuery({
    queryKey: ["stock-productions", lookups.establishmentId],
    queryFn: () => adminApi.productions(auth.token!, lookups.establishmentId, { limit: 100 }),
    enabled: canRead && Boolean(auth.token) && Boolean(lookups.establishmentId),
  });

  const explosion = useQuery({
    queryKey: ["stock-explosion", lookups.establishmentId, recipeId, quantity],
    queryFn: () => adminApi.recipeExplosion(auth.token!, lookups.establishmentId,
      recipeId, quantity!),
    enabled: open && Boolean(recipeId) && quantity !== null && quantity > 0,
  });

  function productName(id: string): string {
    const product = lookups.productById.get(id);
    if (typeof product?.description === "string") return product.description;
    if (typeof product?.name === "string") return product.name;
    return id;
  }

  function openCreate() {
    setWarehouseId(lookups.defaultWarehouseId);
    setProductId(""); setQuantity(null); setRecipeId(""); setNotes("");
    setIdempotencyKey(newIdempotencyKey());
    setError(""); setOpen(true);
  }

  async function submit() {
    if (!warehouseId) { setError("Escolha o depósito da produção."); return; }
    if (!productId) { setError("Escolha o produto produzido."); return; }
    if (quantity === null || quantity <= 0) {
      setError("Informe uma quantidade produzida maior que zero."); return;
    }
    setBusy(true); setError("");
    try {
      const production = await adminApi.produce(auth.token!, lookups.establishmentId, {
        warehouseId, productId, quantityMilli: quantity,
        notes: notes.trim() || undefined, idempotencyKey,
      });
      setOpen(false);
      setNotice(`Produção registrada com ${production.lines.length} `
        + `${production.lines.length === 1 ? "componente consumido" : "componentes consumidos"}.`);
      await queryClient.invalidateQueries({ queryKey: ["stock-productions"] });
      await queryClient.invalidateQueries({ queryKey: ["stock-balances"] });
      await queryClient.invalidateQueries({ queryKey: ["stock-movements"] });
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message
        : "Não foi possível registrar a produção.");
    } finally { setBusy(false); }
  }

  const rows = productions.data ?? [];
  const columns: Column<StockProduction>[] = [
    { key: "produced_at", header: "Data", width: 150,
      render: row => formatDateTime(row.produced_at) },
    { key: "product", header: "Produto", render: row => <Box>
      <Typography sx={{ fontSize: 14, fontWeight: 600 }}>
        {row.product_description ?? row.product_id}</Typography>
      <Typography sx={{ fontSize: 12, color: "text.secondary" }}>{row.product_code ?? "—"}</Typography>
    </Box> },
    { key: "quantity", header: "Quantidade", align: "right", width: 120,
      render: row => <Box component="span" sx={{ fontFamily: "monospace", fontWeight: 600 }}>
        {formatMilli(row.quantity_milli)}</Box> },
    ...(canRead ? [{ key: "cost", header: "Custo unitário", align: "right" as const, width: 140,
      render: (row: StockProduction) => formatCents(row.unit_cost_cents) }] : []),
    { key: "warehouse", header: "Depósito",
      render: row => warehouseById.get(row.warehouse_id) ?? row.warehouse_id },
    { key: "components", header: "Componentes", align: "right", width: 120,
      render: row => row.lines.length },
    { key: "notes", header: "Observações", render: row => row.notes || "—" },
  ];

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Produção"
      description="Produz itens a partir da ficha técnica: os componentes saem do depósito e o produto
        acabado entra, com custo calculado pelo servidor."
      actions={<PermissionGuard permissions={permissions} required="stock.write">
        <Button variant="contained" startIcon={<AddRounded />} onClick={openCreate}
          disabled={lookups.loading}>Produzir</Button>
      </PermissionGuard>} />

    {notice && <Box sx={{ mb: 2 }}><Typography role="status"
      sx={{ fontSize: 14, color: "success.main" }}>{notice}</Typography></Box>}

    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 2, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <GridToolbar />
      <DataGrid columns={columns} rows={rows} getKey={row => row.id}
        loading={productions.isLoading}
        error={productions.error instanceof Error ? productions.error.message : null}
        onRetry={() => void productions.refetch()}
        emptyTitle="Nenhuma produção registrada"
        emptyDescription="Use “Produzir” para baixar os insumos da ficha e dar entrada no produto."
        footer={<Typography sx={{ fontSize: 13, color: "text.secondary" }}>
          {rows.length} {rows.length === 1 ? "produção" : "produções"} · últimas 100
        </Typography>} />
    </Box>

    <EntityModal open={open} title="Produzir item" maxWidth="md"
      description="A produção consome os componentes da ficha técnica e dá entrada do produto
        acabado no depósito escolhido."
      submitLabel="Produzir" busy={busy} error={error}
      onClose={() => setOpen(false)} onSubmit={() => void submit()}>
      <SelectField label="Depósito" value={warehouseId} onChange={setWarehouseId}
        options={lookups.warehouseOptions} required />
      <SelectField label="Produto produzido" value={productId} onChange={setProductId}
        options={lookups.productOptions} required />
      <Stack direction={{ xs: "column", sm: "row" }} spacing={2}>
        <Box sx={{ flex: 1 }}>
          <QuantityField label="Quantidade" value={quantity} onChange={setQuantity} required />
        </Box>
        <Box sx={{ flex: 1 }}>
          <SelectField label="Ficha técnica (prévia)" value={recipeId}
            onChange={setRecipeId} options={recipeOptions}
            helperText="Opcional; não altera o que é enviado ao servidor." />
        </Box>
      </Stack>
      <FormField label="Observações" value={notes} onChange={setNotes} maxLength={255}
        helperText="Opcional; fica visível no histórico da produção." />

      {recipeId && <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2, p: 2 }}>
        <Typography sx={{ fontWeight: 600, fontSize: 15, mb: 1 }}>Prévia da ficha</Typography>
        {quantity === null || quantity <= 0
          ? <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
              Informe a quantidade produzida para ver os componentes consumidos.
            </Typography>
          : explosion.isLoading
            ? <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
                Calculando componentes…
              </Typography>
            : explosion.error instanceof Error
              ? <Typography sx={{ fontSize: 13, color: "error.main" }}>
                  {explosion.error.message}
                </Typography>
              : (explosion.data ?? []).length === 0
                ? <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
                    A ficha não tem componentes cadastrados.
                  </Typography>
                : <Stack spacing={0.75}>
                    {(explosion.data ?? []).map(line => <Stack key={line.product_id}
                      direction="row" spacing={2} justifyContent="space-between">
                      <Typography sx={{ fontSize: 13.5 }}>
                        {productName(line.product_id)}</Typography>
                      <Typography sx={{ fontSize: 13.5, fontFamily: "monospace",
                        color: "text.secondary" }}>
                        {formatMilli(line.quantity_milli)}</Typography>
                    </Stack>)}
                  </Stack>}
        <Typography sx={{ mt: 1.5, fontSize: 12.5, color: "text.secondary" }}>
          Prévia apenas informativa; a baixa dos componentes acontece ao confirmar.
        </Typography>
      </Box>}
      <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>
        Chave de idempotência: {idempotencyKey.slice(0, 12)}…
      </Typography>
    </EntityModal>
  </Box>;
}
