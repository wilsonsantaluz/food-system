import { useMemo, useState } from "react";
import {
  Box, Button, Dialog, DialogActions, DialogContent, DialogTitle, IconButton, Stack,
  Typography,
} from "@mui/material";
import AddRounded from "@mui/icons-material/AddRounded";
import DeleteOutlineRounded from "@mui/icons-material/DeleteOutlineRounded";
import VisibilityRounded from "@mui/icons-material/VisibilityRounded";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { ApiError } from "../../shared/api/client";
import { newIdempotencyKey } from "../../shared/api/admin";
import type {
  StockCount, StockCountLine, StockCountLineInput,
} from "../../shared/api/admin";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import {
  EntityModal, FormField, QuantityField, SelectField,
} from "../../shared/components/admin/forms";
import {
  PageHeader, PermissionGuard, RowAction, StatusBadge,
} from "../../shared/components/admin/primitives";
import {
  formatDateTime, formatMilli, formatSignedMilli, summarizeCountDifferences,
} from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";
import { useStockLookups } from "./StockLookups";

type DraftLine = { key: number; productId: string; quantity: number | null };

let lineSequence = 0;
function blankLine(): DraftLine {
  return { key: ++lineSequence, productId: "", quantity: null };
}

function differenceSx(value: number) {
  return { fontFamily: "monospace", fontWeight: 600, color: value < 0 ? "error.main"
    : value > 0 ? "warning.main" : "text.secondary" };
}

export function StockCountsPage() {
  const auth = useOperationsAuth();
  const lookups = useStockLookups();
  const queryClient = useQueryClient();
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("stock.read");

  const [open, setOpen] = useState(false);
  const [warehouseId, setWarehouseId] = useState("");
  const [notes, setNotes] = useState("");
  const [lines, setLines] = useState<DraftLine[]>([blankLine()]);
  const [idempotencyKey, setIdempotencyKey] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const [detail, setDetail] = useState<StockCount | null>(null);

  const warehouseById = useMemo(() => new Map(
    lookups.warehouseOptions.map(option => [option.value, option.label])),
  [lookups.warehouseOptions]);

  const counts = useQuery({
    queryKey: ["stock-counts", lookups.establishmentId],
    queryFn: () => adminApi.counts(auth.token!, lookups.establishmentId, { limit: 100 }),
    enabled: canRead && Boolean(auth.token) && Boolean(lookups.establishmentId),
  });

  function openCreate() {
    setWarehouseId(lookups.defaultWarehouseId);
    setNotes(""); setLines([blankLine()]);
    setIdempotencyKey(newIdempotencyKey());
    setError(""); setOpen(true);
  }

  function updateLine(key: number, patch: Partial<DraftLine>) {
    setLines(current => current.map(line => line.key === key ? { ...line, ...patch } : line));
  }

  async function submit() {
    if (!warehouseId) { setError("Escolha o depósito da contagem."); return; }
    const selected = lines.filter(line => line.productId);
    if (selected.length === 0) { setError("Inclua ao menos um produto."); return; }
    const payload: StockCountLineInput[] = [];
    const seen = new Set<string>();
    for (const line of selected) {
      if (seen.has(line.productId)) {
        setError("Cada produto deve aparecer uma única vez na contagem."); return;
      }
      seen.add(line.productId);
      if (line.quantity === null || line.quantity < 0) {
        setError("Informe a quantidade contada de cada produto."); return;
      }
      payload.push({ product_id: line.productId, counted_milli: line.quantity });
    }
    setBusy(true); setError("");
    try {
      await adminApi.createCount(auth.token!, lookups.establishmentId, {
        warehouseId, notes: notes.trim() || undefined, idempotencyKey, lines: payload,
      });
      setOpen(false);
      setNotice(`Contagem registrada com ${payload.length} `
        + `${payload.length === 1 ? "produto" : "produtos"}.`);
      await queryClient.invalidateQueries({ queryKey: ["stock-counts"] });
      await queryClient.invalidateQueries({ queryKey: ["stock-balances"] });
      await queryClient.invalidateQueries({ queryKey: ["stock-movements"] });
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message
        : "Não foi possível registrar a contagem.");
    } finally { setBusy(false); }
  }

  const rows = counts.data ?? [];
  const columns: Column<StockCount>[] = [
    { key: "confirmed_at", header: "Data", width: 150,
      render: row => formatDateTime(row.confirmed_at) },
    { key: "warehouse", header: "Depósito",
      render: row => warehouseById.get(row.warehouse_id) ?? row.warehouse_id },
    { key: "notes", header: "Observações", render: row => row.notes || "—" },
    { key: "lines", header: "Produtos", align: "right", width: 100,
      render: row => row.lines.length },
    { key: "difference", header: "Divergências", width: 220, render: row => {
      const summary = summarizeCountDifferences(row.lines);
      return <Stack direction="row" spacing={1} alignItems="center">
        <StatusBadge tone={summary.divergenceCount === 0 ? "success" : "warning"}
          label={summary.divergenceCount === 0 ? "Sem divergências"
            : `${summary.divergenceCount} ${summary.divergenceCount === 1
              ? "divergência" : "divergências"}`} />
        {summary.divergenceCount > 0 &&
          <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
            total {formatSignedMilli(summary.totalDifferenceMilli)}
          </Typography>}
      </Stack>;
    } },
  ];

  const detailSummary = detail ? summarizeCountDifferences(detail.lines) : null;
  const detailColumns: Column<StockCountLine>[] = [
    { key: "product", header: "Produto", render: row => <Box>
      <Typography sx={{ fontSize: 14, fontWeight: 600 }}>
        {row.product_description ?? row.product_id}</Typography>
      <Typography sx={{ fontSize: 12, color: "text.secondary" }}>{row.product_code ?? "—"}</Typography>
    </Box> },
    { key: "balance", header: "Saldo", align: "right", width: 110,
      render: row => <Box component="span" sx={{ fontFamily: "monospace" }}>
        {formatMilli(row.balance_milli)}</Box> },
    { key: "counted", header: "Contado", align: "right", width: 110,
      render: row => <Box component="span" sx={{ fontFamily: "monospace", fontWeight: 600 }}>
        {formatMilli(row.counted_milli)}</Box> },
    { key: "difference", header: "Diferença", align: "right", width: 120,
      render: row => <Box component="span" sx={differenceSx(row.difference_milli)}>
        {formatSignedMilli(row.difference_milli)}</Box> },
    { key: "movement", header: "Ajuste", width: 120, render: row => row.movement_id
      ? <StatusBadge label="Registrado" tone="info" />
      : <StatusBadge label="Sem ajuste" tone="neutral" /> },
  ];

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Inventários"
      description="Contagens de estoque por depósito. Cada divergência vira um ajuste rastreável no
        histórico; a contagem confirmada não pode ser alterada."
      actions={<PermissionGuard permissions={permissions} required="stock.adjust">
        <Button variant="contained" startIcon={<AddRounded />} onClick={openCreate}
          disabled={lookups.loading}>Nova contagem</Button>
      </PermissionGuard>} />

    {notice && <Box sx={{ mb: 2 }}><Typography role="status"
      sx={{ fontSize: 14, color: "success.main" }}>{notice}</Typography></Box>}

    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 1.5, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <DataGrid columns={columns} rows={rows} getKey={row => row.id}
        loading={counts.isLoading}
        error={counts.error instanceof Error ? counts.error.message : null}
        onRetry={() => void counts.refetch()}
        onRowClick={row => setDetail(row)}
        rowActions={row => <RowAction label="Ver detalhes" icon={<VisibilityRounded />}
          onClick={() => setDetail(row)} />}
        emptyTitle="Nenhuma contagem registrada"
        emptyDescription="Use “Nova contagem” para conferir o saldo físico do depósito."
        footer={<Typography sx={{ fontSize: 13, color: "text.secondary" }}>
          {rows.length} {rows.length === 1 ? "contagem" : "contagens"} · últimas 100
        </Typography>} />
    </Box>

    <EntityModal open={open} title="Nova contagem de estoque" maxWidth="md"
      description="Informe o saldo físico contado. O servidor compara com o saldo do sistema e
        registra um ajuste por diferença."
      submitLabel="Confirmar contagem" busy={busy} error={error}
      onClose={() => setOpen(false)} onSubmit={() => void submit()}>
      <SelectField label="Depósito" value={warehouseId} onChange={setWarehouseId}
        options={lookups.warehouseOptions} required />
      <FormField label="Observações" value={notes} onChange={setNotes} maxLength={255}
        helperText="Opcional; fica visível no histórico da contagem." />

      <Typography sx={{ fontWeight: 600, fontSize: 15, mt: 1 }}>Produtos contados</Typography>
      <Stack spacing={1.5}>
        {lines.map(line => <Box key={line.key} sx={{ display: "grid",
          gridTemplateColumns: { xs: "1fr", sm: "2fr 1fr auto" }, gap: 1.5,
          alignItems: { sm: "start" }, border: 1, borderColor: "divider", borderRadius: 1.5, p: 1.5 }}>
          <SelectField label="Produto" value={line.productId}
            onChange={value => updateLine(line.key, { productId: value })}
            options={lookups.productOptions} required />
          <QuantityField label="Quantidade contada" value={line.quantity}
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
          Incluir produto
        </Button>
      </Box>
      <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>
        Chave de idempotência: {idempotencyKey.slice(0, 12)}…
      </Typography>
    </EntityModal>

    <Dialog open={detail !== null} onClose={() => setDetail(null)} maxWidth="md" fullWidth>
      <DialogTitle sx={{ fontWeight: 600, fontSize: 18 }}>Contagem de estoque</DialogTitle>
      <DialogContent>
        {detail && <>
          <Typography sx={{ fontSize: 14, color: "text.secondary", mb: 2 }}>
            {formatDateTime(detail.confirmed_at)} · depósito{" "}
            {warehouseById.get(detail.warehouse_id) ?? detail.warehouse_id}
            {detail.notes ? ` · ${detail.notes}` : ""}
          </Typography>
          <Box sx={{ border: 1, borderColor: "divider", borderRadius: 1.5, overflow: "hidden" }}>
            <DataGrid columns={detailColumns} rows={detail.lines} minHeight={0}
              getKey={row => row.product_id}
              emptyTitle="Contagem sem produtos" />
          </Box>
          {detailSummary && <Stack direction={{ xs: "column", sm: "row" }} spacing={2}
            justifyContent="space-between" sx={{ mt: 1.5 }}>
            <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
              {detailSummary.lineCount} {detailSummary.lineCount === 1 ? "produto" : "produtos"} ·{" "}
              {detailSummary.divergenceCount} com divergência
            </Typography>
            <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
              Diferença total: {formatSignedMilli(detailSummary.totalDifferenceMilli)}
            </Typography>
          </Stack>}
        </>}
      </DialogContent>
      <DialogActions sx={{ px: 3, pb: 2.5 }}>
        <Button onClick={() => setDetail(null)} variant="contained">Fechar</Button>
      </DialogActions>
    </Dialog>
  </Box>;
}
