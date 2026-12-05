import { useState } from "react";
import { Box, Button, MenuItem, Stack, TextField, Typography } from "@mui/material";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { ApiError, formatCents } from "../../shared/api/client";
import { newIdempotencyKey } from "../../shared/api/admin";
import type { StockMovement } from "../../shared/api/admin";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import { EntityModal, FormField } from "../../shared/components/admin/forms";
import {
  PageHeader, StatusBadge,
} from "../../shared/components/admin/primitives";
import {
  formatDateTime, formatMilli, movementKindLabel, movementTone,
} from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";
import { useStockLookups } from "./StockLookups";

const kindOptions = [
  "receipt", "issue", "loss", "sale", "transfer_in", "transfer_out", "production_in",
  "production_out", "adjustment", "reversal",
];

export function StockMovementsPage() {
  const auth = useOperationsAuth();
  const lookups = useStockLookups();
  const queryClient = useQueryClient();
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("stock.read");
  const canCost = permissions.includes("stock.cost");
  const canReverse = permissions.includes("stock.reverse");

  const [warehouseId, setWarehouseId] = useState("");
  const [kind, setKind] = useState("");
  const [reversing, setReversing] = useState<StockMovement | null>(null);
  const [reason, setReason] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");

  const movements = useQuery({
    queryKey: ["stock-movements", lookups.establishmentId, warehouseId, kind],
    queryFn: () => adminApi.movements(auth.token!, lookups.establishmentId, {
      warehouseId: warehouseId || undefined,
      kind: kind || undefined,
      limit: 200,
    }),
    enabled: canRead && Boolean(auth.token) && Boolean(lookups.establishmentId),
  });

  async function confirmReverse() {
    if (!reversing) return;
    if (!reason.trim()) { setError("Informe o motivo do estorno."); return; }
    setBusy(true); setError("");
    try {
      await adminApi.reverse(auth.token!, lookups.establishmentId, reversing.id, {
        reason: reason.trim(), idempotencyKey: newIdempotencyKey(),
      });
      setReversing(null);
      setNotice("Estorno registrado como movimento compensatório.");
      await queryClient.invalidateQueries({ queryKey: ["stock-movements"] });
      await queryClient.invalidateQueries({ queryKey: ["stock-balances"] });
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : "Não foi possível estornar.");
    } finally { setBusy(false); }
  }

  const rows = movements.data ?? [];
  const columns: Column<StockMovement>[] = [
    { key: "occurred_at", header: "Data", width: 150,
      render: row => formatDateTime(row.occurred_at) },
    { key: "kind", header: "Tipo", width: 150, render: row =>
      <StatusBadge label={movementKindLabel(row.kind)} tone={movementTone(row.kind)} /> },
    { key: "product", header: "Produto", render: row => <Box>
      <Typography sx={{ fontSize: 14, fontWeight: 600 }}>
        {row.product_description ?? row.product_id}</Typography>
      <Typography sx={{ fontSize: 12, color: "text.secondary" }}>{row.product_code}</Typography>
    </Box> },
    { key: "warehouse", header: "Depósito", render: row => row.warehouse_name ?? "—" },
    { key: "quantity", header: "Quantidade", align: "right", width: 120,
      render: row => <Box component="span" sx={{ fontFamily: "monospace" }}>
        {formatMilli(row.quantity_milli)}</Box> },
    ...(canCost ? [{ key: "cost", header: "Custo unitário", align: "right" as const, width: 140,
      render: (row: StockMovement) => formatCents(row.unit_cost_cents) }] : []),
    { key: "balance", header: "Saldo após", align: "right", width: 120,
      render: row => formatMilli(row.balance_after_milli) },
    { key: "origin", header: "Origem", render: row => <Box>
      <Typography sx={{ fontSize: 13 }}>{row.reason || row.origin_type || "—"}</Typography>
      {row.actor_name && <Typography sx={{ fontSize: 12, color: "text.secondary" }}>
        {row.actor_name}</Typography>}
    </Box> },
    ...(canReverse ? [{ key: "actions", header: "", align: "right" as const, width: 100,
      render: (row: StockMovement) => row.kind === "reversal"
        ? <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>
          {row.reverses_movement_id ? "Estorno" : "—"}</Typography>
        : <Button size="small" color="warning" onClick={() => {
          setReason(""); setError(""); setReversing(row);
        }}>Estornar</Button> }] : []),
  ];

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Movimentações de estoque"
      description="Histórico imutável de entradas, saídas e transferências. Correções são feitas
        por estorno, sempre com motivo e vínculo ao movimento original." />

    {notice && <Box sx={{ mb: 2 }}><Typography role="status"
      sx={{ fontSize: 14, color: "success.main" }}>{notice}</Typography></Box>}

    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 2, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <Stack direction="row" spacing={1.25} flexWrap="wrap" useFlexGap
        sx={{ px: 2, py: 1.25, borderBottom: 1, borderColor: "divider" }}>
        <TextField select size="small" label="Depósito" value={warehouseId}
          onChange={event => setWarehouseId(event.target.value)} sx={{ minWidth: 190 }}>
          <MenuItem value="">Todos</MenuItem>
          {lookups.warehouseOptions.map(option =>
            <MenuItem key={option.value} value={option.value}>{option.label}</MenuItem>)}
        </TextField>
        <TextField select size="small" label="Tipo" value={kind}
          onChange={event => setKind(event.target.value)} sx={{ minWidth: 190 }}>
          <MenuItem value="">Todos</MenuItem>
          {kindOptions.map(value =>
            <MenuItem key={value} value={value}>{movementKindLabel(value)}</MenuItem>)}
        </TextField>
      </Stack>

      <DataGrid columns={columns} rows={rows} getKey={row => row.id}
        loading={movements.isLoading}
        error={movements.error instanceof Error ? movements.error.message : null}
        onRetry={() => void movements.refetch()}
        emptyTitle="Nenhuma movimentação"
        emptyDescription="Entradas, saídas e transferências aparecem aqui depois de registradas."
        footer={<Typography sx={{ fontSize: 13, color: "text.secondary" }}>
          {rows.length} {rows.length === 1 ? "movimento" : "movimentos"} · últimos 200
        </Typography>} />
    </Box>

    <EntityModal open={reversing !== null} title="Estornar movimentação"
      description={<>O estorno não apaga o histórico: gera um movimento compensatório vinculado
        a {reversing ? movementKindLabel(reversing.kind) : "esta movimentação"}.</>}
      submitLabel="Estornar" busy={busy} error={error}
      onClose={() => setReversing(null)} onSubmit={() => void confirmReverse()}>
      <FormField label="Motivo do estorno" value={reason} onChange={setReason} required
        maxLength={250} multiline helperText="Fica registrado no histórico e na auditoria." />
    </EntityModal>
  </Box>;
}
