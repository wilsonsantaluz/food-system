import { useState } from "react";
import {
  Box, Button, IconButton, Stack, Typography,
} from "@mui/material";
import AddRounded from "@mui/icons-material/AddRounded";
import DeleteOutlineRounded from "@mui/icons-material/DeleteOutlineRounded";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { ApiError } from "../../shared/api/client";
import { newIdempotencyKey } from "../../shared/api/admin";
import type { StockMovement, StockTransferInput } from "../../shared/api/admin";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import {
  EntityModal, FormField, QuantityField, SelectField,
} from "../../shared/components/admin/forms";
import {
  GridToolbar, PageHeader, PermissionGuard, StatusBadge,
} from "../../shared/components/admin/primitives";
import { formatDateTime, formatMilli, movementKindLabel, movementTone } from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";
import { useStockLookups } from "./StockLookups";

type DraftLine = { key: number; productId: string; quantity: number | null };

let lineSequence = 0;
function blankLine(): DraftLine {
  return { key: ++lineSequence, productId: "", quantity: null };
}

export function StockTransfersPage() {
  const auth = useOperationsAuth();
  const lookups = useStockLookups();
  const queryClient = useQueryClient();
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("stock.read");

  const [open, setOpen] = useState(false);
  const [fromId, setFromId] = useState("");
  const [toId, setToId] = useState("");
  const [reason, setReason] = useState("");
  const [lines, setLines] = useState<DraftLine[]>([blankLine()]);
  const [idempotencyKey, setIdempotencyKey] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");

  const transfers = useQuery({
    queryKey: ["stock-movements", lookups.establishmentId, "transfer_out"],
    queryFn: () => adminApi.movements(auth.token!, lookups.establishmentId,
      { kind: "transfer_out", limit: 100 }),
    enabled: canRead && Boolean(auth.token) && Boolean(lookups.establishmentId),
  });

  function openCreate() {
    setFromId(lookups.defaultWarehouseId);
    setToId("");
    setReason(""); setLines([blankLine()]);
    setIdempotencyKey(newIdempotencyKey());
    setError(""); setOpen(true);
  }

  function updateLine(key: number, patch: Partial<DraftLine>) {
    setLines(current => current.map(line => line.key === key ? { ...line, ...patch } : line));
  }

  async function submit() {
    if (!fromId || !toId) { setError("Escolha os depósitos de origem e destino."); return; }
    if (fromId === toId) { setError("Os depósitos de origem e destino devem ser diferentes."); return; }
    if (!reason.trim()) { setError("Informe o motivo da transferência."); return; }
    const payload: StockTransferInput[] = [];
    for (const line of lines.filter(item => item.productId)) {
      if (!line.quantity || line.quantity <= 0) {
        setError("Todas as quantidades devem ser maiores que zero."); return;
      }
      payload.push({ product_id: line.productId, quantity_milli: line.quantity });
    }
    if (payload.length === 0) { setError("Inclua ao menos um produto."); return; }
    setBusy(true); setError("");
    try {
      await adminApi.transfer(auth.token!, lookups.establishmentId, {
        fromWarehouseId: fromId, toWarehouseId: toId, reason: reason.trim(),
        idempotencyKey, lines: payload,
      });
      setOpen(false);
      setNotice("Transferência registrada entre os depósitos.");
      await queryClient.invalidateQueries({ queryKey: ["stock-movements"] });
      await queryClient.invalidateQueries({ queryKey: ["stock-balances"] });
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message
        : "Não foi possível registrar a transferência.");
    } finally { setBusy(false); }
  }

  const rows = transfers.data ?? [];
  const columns: Column<StockMovement>[] = [
    { key: "occurred_at", header: "Data", width: 150,
      render: row => formatDateTime(row.occurred_at) },
    { key: "product", header: "Produto", render: row => <Box>
      <Typography sx={{ fontSize: 14, fontWeight: 600 }}>
        {row.product_description ?? row.product_id}</Typography>
      <Typography sx={{ fontSize: 12, color: "text.secondary" }}>{row.product_code}</Typography>
    </Box> },
    { key: "origin", header: "Depósito de origem", render: row => row.warehouse_name ?? "—" },
    { key: "quantity", header: "Quantidade", align: "right", width: 130,
      render: row => formatMilli(row.quantity_milli) },
    { key: "balance", header: "Saldo na origem", align: "right", width: 140,
      render: row => formatMilli(row.balance_after_milli) },
    { key: "reason", header: "Motivo", render: row => row.reason || "—" },
    { key: "kind", header: "Tipo", width: 190, render: row =>
      <StatusBadge label={movementKindLabel(row.kind)} tone={movementTone(row.kind)} /> },
  ];

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Transferências entre depósitos"
      description="Movimenta saldos entre depósitos da mesma filial em uma única operação atômica,
        com saída e entrada vinculadas."
      actions={<PermissionGuard permissions={permissions} required="stock.transfer">
        <Button variant="contained" startIcon={<AddRounded />} onClick={openCreate}
          disabled={lookups.loading || lookups.warehouseOptions.length < 2}>
          Nova transferência
        </Button>
      </PermissionGuard>} />

    {notice && <Box sx={{ mb: 2 }}><Typography role="status"
      sx={{ fontSize: 14, color: "success.main" }}>{notice}</Typography></Box>}

    {lookups.warehouseOptions.length < 2 &&
      <Typography sx={{ mb: 2, fontSize: 13.5, color: "text.secondary" }}>
        Cadastre ao menos dois depósitos para transferir saldos.
      </Typography>}

    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 2, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <GridToolbar />
      <DataGrid columns={columns} rows={rows} getKey={row => row.id}
        loading={transfers.isLoading}
        error={transfers.error instanceof Error ? transfers.error.message : null}
        onRetry={() => void transfers.refetch()}
        emptyTitle="Nenhuma transferência registrada"
        emptyDescription="As saídas por transferência aparecem aqui junto do motivo informado."
        footer={<Typography sx={{ fontSize: 13, color: "text.secondary" }}>
          {rows.length} {rows.length === 1 ? "linha" : "linhas"} · últimas 100
        </Typography>} />
    </Box>

    <EntityModal open={open} title="Nova transferência" maxWidth="md"
      description="O saldo sai do depósito de origem e entra no destino no mesmo instante; se um
        lado falhar, nada é gravado."
      submitLabel="Transferir" busy={busy} error={error}
      onClose={() => setOpen(false)} onSubmit={() => void submit()}>
      <Stack direction={{ xs: "column", sm: "row" }} spacing={2}>
        <Box sx={{ flex: 1 }}>
          <SelectField label="Depósito de origem" value={fromId} onChange={setFromId}
            options={lookups.warehouseOptions} required />
        </Box>
        <Box sx={{ flex: 1 }}>
          <SelectField label="Depósito de destino" value={toId} onChange={setToId}
            options={lookups.warehouseOptions.filter(option => option.value !== fromId)} required />
        </Box>
      </Stack>
      <FormField label="Motivo" value={reason} onChange={setReason} required maxLength={250} />

      <Typography sx={{ fontWeight: 600, fontSize: 15, mt: 1 }}>Itens</Typography>
      <Stack spacing={1.5}>
        {lines.map(line => <Box key={line.key} sx={{ display: "grid",
          gridTemplateColumns: { xs: "1fr", sm: "2fr 1fr auto" }, gap: 1.5,
          alignItems: { sm: "start" }, border: 1, borderColor: "divider", borderRadius: 2, p: 1.5 }}>
          <SelectField label="Produto" value={line.productId}
            onChange={value => updateLine(line.key, { productId: value })}
            options={lookups.productOptions} required />
          <QuantityField label="Quantidade" value={line.quantity}
            onChange={value => updateLine(line.key, { quantity: value })} required />
          <IconButton aria-label="Remover item" color="error" sx={{ mt: { sm: 2.2 } }}
            disabled={lines.length === 1}
            onClick={() => setLines(current => current.filter(item => item.key !== line.key))}>
            <DeleteOutlineRounded fontSize="small" />
          </IconButton>
        </Box>)}
      </Stack>
      <Box>
        <Button startIcon={<AddRounded />} size="small"
          onClick={() => setLines(current => [...current, blankLine()])}>
          Incluir item
        </Button>
      </Box>
      <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>
        Chave de idempotência: {idempotencyKey.slice(0, 12)}…
      </Typography>
    </EntityModal>
  </Box>;
}
