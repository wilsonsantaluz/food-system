import { useState } from "react";
import { Box, Button, Stack, Typography } from "@mui/material";
import AddRounded from "@mui/icons-material/AddRounded";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { ApiError, formatCents } from "../../shared/api/client";
import { newIdempotencyKey } from "../../shared/api/admin";
import type { StockMovement } from "../../shared/api/admin";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import {
  CurrencyField, EntityModal, FormField, QuantityField, SelectField,
} from "../../shared/components/admin/forms";
import {
  GridToolbar, PageHeader, PermissionGuard, StatusBadge,
} from "../../shared/components/admin/primitives";
import { formatDateTime, formatMilli, movementKindLabel, movementTone } from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";
import { useStockLookups } from "./StockLookups";

export function StockIssuesPage() {
  const auth = useOperationsAuth();
  const lookups = useStockLookups();
  const queryClient = useQueryClient();
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("stock.read");

  const [open, setOpen] = useState(false);
  const [warehouseId, setWarehouseId] = useState("");
  const [productId, setProductId] = useState("");
  const [quantity, setQuantity] = useState<number | null>(null);
  const [cost, setCost] = useState<number | null>(0);
  const [reason, setReason] = useState("");
  const [idempotencyKey, setIdempotencyKey] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");

  const issues = useQuery({
    queryKey: ["stock-movements", lookups.establishmentId, "issue"],
    queryFn: () => adminApi.movements(auth.token!, lookups.establishmentId,
      { kind: "issue", limit: 100 }),
    enabled: canRead && Boolean(auth.token) && Boolean(lookups.establishmentId),
  });

  function openCreate() {
    setWarehouseId(lookups.defaultWarehouseId);
    setProductId(""); setQuantity(null); setCost(0); setReason("");
    setIdempotencyKey(newIdempotencyKey()); setError(""); setOpen(true);
  }

  async function submit() {
    if (!warehouseId) { setError("Escolha o depósito."); return; }
    if (!productId) { setError("Escolha o produto."); return; }
    if (!quantity || quantity <= 0) { setError("Informe uma quantidade maior que zero."); return; }
    if (!reason.trim()) { setError("Descreva o motivo da saída."); return; }
    setBusy(true); setError("");
    try {
      await adminApi.issue(auth.token!, lookups.establishmentId, {
        warehouseId, productId, reason: reason.trim(), idempotencyKey,
        quantityMilli: quantity, unitCostCents: cost ?? 0,
      });
      setOpen(false);
      setNotice("Saída registrada no estoque.");
      await queryClient.invalidateQueries({ queryKey: ["stock-movements"] });
      await queryClient.invalidateQueries({ queryKey: ["stock-balances"] });
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : "Não foi possível registrar a saída.");
    } finally { setBusy(false); }
  }

  const rows = issues.data ?? [];
  const columns: Column<StockMovement>[] = [
    { key: "occurred_at", header: "Data", width: 150,
      render: row => formatDateTime(row.occurred_at) },
    { key: "product", header: "Produto", render: row => <Box>
      <Typography sx={{ fontSize: 14, fontWeight: 600 }}>
        {row.product_description ?? row.product_id}</Typography>
      <Typography sx={{ fontSize: 12, color: "text.secondary" }}>{row.product_code}</Typography>
    </Box> },
    { key: "warehouse", header: "Depósito", render: row => row.warehouse_name ?? "—" },
    { key: "quantity", header: "Quantidade", align: "right", width: 120,
      render: row => formatMilli(row.quantity_milli) },
    { key: "cost", header: "Custo", align: "right", width: 120,
      render: row => formatCents(row.unit_cost_cents) },
    { key: "reason", header: "Motivo", render: row => row.reason || "—" },
    { key: "actor", header: "Responsável", render: row => row.actor_name ?? "—" },
    { key: "kind", header: "Tipo", width: 100, render: row =>
      <StatusBadge label={movementKindLabel(row.kind)} tone={movementTone(row.kind)} /> },
  ];

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Perdas e ajustes"
      description="Saídas manuais por perda, quebra ou divergência. Cada lançamento exige motivo e
        fica no histórico imutável; correções usam estorno."
      actions={<PermissionGuard permissions={permissions} required="stock.adjust">
        <Button variant="contained" startIcon={<AddRounded />} onClick={openCreate}
          disabled={lookups.loading}>Registrar saída</Button>
      </PermissionGuard>} />

    {notice && <Box sx={{ mb: 2 }}><Typography role="status"
      sx={{ fontSize: 14, color: "success.main" }}>{notice}</Typography></Box>}

    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 2, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <GridToolbar />
      <DataGrid columns={columns} rows={rows} getKey={row => row.id}
        loading={issues.isLoading}
        error={issues.error instanceof Error ? issues.error.message : null}
        onRetry={() => void issues.refetch()}
        emptyTitle="Nenhuma saída registrada"
        emptyDescription="Perdas e ajustes aparecem aqui com o motivo informado."
        footer={<Typography sx={{ fontSize: 13, color: "text.secondary" }}>
          {rows.length} {rows.length === 1 ? "saída" : "saídas"} · últimas 100
        </Typography>} />
    </Box>

    <EntityModal open={open} title="Registrar saída de estoque"
      description="A saída reduz o saldo disponível. O motivo é obrigatório e fica visível na
        auditoria."
      submitLabel="Registrar" busy={busy} error={error}
      onClose={() => setOpen(false)} onSubmit={() => void submit()}>
      <SelectField label="Depósito" value={warehouseId} onChange={setWarehouseId}
        options={lookups.warehouseOptions} required />
      <SelectField label="Produto" value={productId} onChange={setProductId}
        options={lookups.productOptions} required />
      <Stack direction={{ xs: "column", sm: "row" }} spacing={2}>
        <Box sx={{ flex: 1 }}>
          <QuantityField label="Quantidade" value={quantity} onChange={setQuantity} required />
        </Box>
        <Box sx={{ flex: 1 }}>
          <CurrencyField label="Custo unitário" value={cost} onChange={setCost}
            helperText="Opcional; zero quando não informado." />
        </Box>
      </Stack>
      <FormField label="Motivo" value={reason} onChange={setReason} required maxLength={250}
        multiline placeholder="Perda por vencimento…" />
      <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>
        Chave de idempotência: {idempotencyKey.slice(0, 12)}…
      </Typography>
    </EntityModal>
  </Box>;
}
