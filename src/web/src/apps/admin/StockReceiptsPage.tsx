import { useState } from "react";
import {
  Box, Button, IconButton, Stack, TextField, Typography,
} from "@mui/material";
import AddRounded from "@mui/icons-material/AddRounded";
import DeleteOutlineRounded from "@mui/icons-material/DeleteOutlineRounded";
import UploadFileRounded from "@mui/icons-material/UploadFileRounded";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { ApiError, formatCents } from "../../shared/api/client";
import { newIdempotencyKey } from "../../shared/api/admin";
import type { StockMovement, StockReceiptLineInput } from "../../shared/api/admin";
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
import { productUnitId, useStockLookups } from "./StockLookups";

type DraftLine = { key: number; productId: string; quantity: number | null; cost: number | null };

let lineSequence = 0;
function blankLine(): DraftLine {
  return { key: ++lineSequence, productId: "", quantity: null, cost: null };
}

export function StockReceiptsPage() {
  const auth = useOperationsAuth();
  const lookups = useStockLookups();
  const queryClient = useQueryClient();
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("stock.read");

  const [open, setOpen] = useState(false);
  const [warehouseId, setWarehouseId] = useState("");
  const [supplier, setSupplier] = useState("");
  const [document, setDocument] = useState("");
  const [lines, setLines] = useState<DraftLine[]>([blankLine()]);
  const [idempotencyKey, setIdempotencyKey] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");

  const [nfeOpen, setNfeOpen] = useState(false);
  const [nfeWarehouseId, setNfeWarehouseId] = useState("");
  const [nfeFileName, setNfeFileName] = useState("");
  const [nfeXml, setNfeXml] = useState("");
  const [nfeKey, setNfeKey] = useState("");
  const [nfeBusy, setNfeBusy] = useState(false);
  const [nfeError, setNfeError] = useState("");

  const entries = useQuery({
    queryKey: ["stock-movements", lookups.establishmentId, "receipt"],
    queryFn: () => adminApi.movements(auth.token!, lookups.establishmentId,
      { kind: "receipt", limit: 100 }),
    enabled: canRead && Boolean(auth.token) && Boolean(lookups.establishmentId),
  });

  function openCreate() {
    setWarehouseId(lookups.defaultWarehouseId);
    setSupplier(""); setDocument(""); setLines([blankLine()]);
    setIdempotencyKey(newIdempotencyKey());
    setError(""); setOpen(true);
  }

  function updateLine(key: number, patch: Partial<DraftLine>) {
    setLines(current => current.map(line => line.key === key ? { ...line, ...patch } : line));
  }

  async function submit() {
    if (!warehouseId) { setError("Escolha o depósito da entrada."); return; }
    const valid = lines.filter(line => line.productId);
    if (valid.length === 0) { setError("Inclua ao menos um produto."); return; }
    const payload: StockReceiptLineInput[] = [];
    for (const line of valid) {
      const product = lookups.productById.get(line.productId);
      const unitId = productUnitId(product);
      if (!unitId) { setError("O produto selecionado não tem unidade cadastrada."); return; }
      if (!line.quantity || line.quantity <= 0) {
        setError("Todas as quantidades devem ser maiores que zero."); return;
      }
      if (line.cost === null || line.cost < 0) {
        setError("Informe o custo unitário de cada linha."); return;
      }
      payload.push({ product_id: line.productId, unit_id: unitId,
        quantity_milli: line.quantity, unit_cost_cents: line.cost });
    }
    setBusy(true); setError("");
    try {
      await adminApi.receive(auth.token!, lookups.establishmentId, {
        warehouseId, supplierName: supplier.trim() || undefined,
        document: document.trim() || undefined, idempotencyKey, lines: payload,
      });
      setOpen(false);
      setNotice(`Entrada registrada com ${payload.length} `
        + `${payload.length === 1 ? "item" : "itens"}.`);
      await queryClient.invalidateQueries({ queryKey: ["stock-movements"] });
      await queryClient.invalidateQueries({ queryKey: ["stock-balances"] });
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : "Não foi possível registrar a entrada.");
    } finally { setBusy(false); }
  }

  function openNfe() {
    setNfeWarehouseId(lookups.defaultWarehouseId);
    setNfeFileName(""); setNfeXml(""); setNfeError("");
    setNfeKey(newIdempotencyKey()); setNfeOpen(true);
  }

  async function pickNfeFile(file: File | null) {
    if (!file) return;
    setNfeError("");
    if (file.size > 20 * 1024 * 1024) {
      setNfeError("O arquivo passa de 20 MB; importe o XML sem anexos."); return;
    }
    try {
      setNfeXml(await file.text());
      setNfeFileName(file.name);
    } catch {
      setNfeError("Não foi possível ler o arquivo.");
    }
  }

  async function submitNfe() {
    if (!nfeWarehouseId) { setNfeError("Escolha o depósito da entrada."); return; }
    if (!nfeXml.trim()) { setNfeError("Escolha o arquivo XML da NF-e."); return; }
    setNfeBusy(true); setNfeError("");
    try {
      const receipt = await adminApi.receiveNfe(auth.token!, lookups.establishmentId, {
        warehouseId: nfeWarehouseId, idempotencyKey: nfeKey, xml: nfeXml,
      });
      setNfeOpen(false);
      setNotice(`NF-e ${receipt.document ?? receipt.nfe_key ?? ""} importada com `
        + `${receipt.lines.length} ${receipt.lines.length === 1 ? "item" : "itens"}.`);
      await queryClient.invalidateQueries({ queryKey: ["stock-movements"] });
      await queryClient.invalidateQueries({ queryKey: ["stock-balances"] });
    } catch (failure) {
      setNfeError(failure instanceof ApiError ? failure.message
        : "Não foi possível importar a NF-e.");
    } finally { setNfeBusy(false); }
  }

  const rows = entries.data ?? [];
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
    { key: "cost", header: "Custo unitário", align: "right", width: 140,
      render: row => formatCents(row.unit_cost_cents) },
    { key: "origin", header: "Documento / origem", render: row => row.reason || "—" },
    { key: "kind", header: "Tipo", width: 110, render: row =>
      <StatusBadge label={movementKindLabel(row.kind)} tone={movementTone(row.kind)} /> },
  ];

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Entradas de estoque"
      description="Recebimentos manuais por nota ou pedido. A entrada gera movimentos imutáveis e
        atualiza o custo médio ponderado."
      actions={<PermissionGuard permissions={permissions} required="stock.receive">
        <Button variant="outlined" startIcon={<UploadFileRounded />} onClick={openNfe}
          disabled={lookups.loading}>Importar NF-e</Button>
        <Button variant="contained" startIcon={<AddRounded />} onClick={openCreate}
          disabled={lookups.loading}>Nova entrada</Button>
      </PermissionGuard>} />

    {notice && <Box sx={{ mb: 2 }}><Typography role="status"
      sx={{ fontSize: 14, color: "success.main" }}>{notice}</Typography></Box>}

    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 2, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <GridToolbar />
      <DataGrid columns={columns} rows={rows} getKey={row => row.id}
        loading={entries.isLoading}
        error={entries.error instanceof Error ? entries.error.message : null}
        onRetry={() => void entries.refetch()}
        emptyTitle="Nenhuma entrada registrada"
        emptyDescription="Use “Nova entrada” para registrar a primeira compra."
        footer={<Typography sx={{ fontSize: 13, color: "text.secondary" }}>
          {rows.length} {rows.length === 1 ? "linha" : "linhas"} · últimas 100
        </Typography>} />
    </Box>

    <EntityModal open={open} title="Nova entrada de estoque" maxWidth="md"
      description="A quantidade é na unidade do produto; o servidor aplica a conversão para a
        unidade base do estoque."
      busy={busy} error={error} onClose={() => setOpen(false)} onSubmit={() => void submit()}>
      <Stack direction={{ xs: "column", sm: "row" }} spacing={2}>
        <Box sx={{ flex: 1 }}>
          <SelectField label="Depósito" value={warehouseId} onChange={setWarehouseId}
            options={lookups.warehouseOptions} required />
        </Box>
        <Box sx={{ flex: 1 }}>
          <FormField label="Fornecedor" value={supplier} onChange={setSupplier} maxLength={120} />
        </Box>
      </Stack>
      <FormField label="Nota / documento" value={document} onChange={setDocument} maxLength={60} />

      <Typography sx={{ fontWeight: 600, fontSize: 15, mt: 1 }}>Itens</Typography>
      <Stack spacing={1.5}>
        {lines.map(line => <Box key={line.key} sx={{ display: "grid",
          gridTemplateColumns: { xs: "1fr", sm: "2fr 1fr 1fr auto" }, gap: 1.5,
          alignItems: { sm: "start" }, border: 1, borderColor: "divider", borderRadius: 2, p: 1.5 }}>
          <SelectField label="Produto" value={line.productId}
            onChange={value => updateLine(line.key, { productId: value })}
            options={lookups.productOptions} required />
          <QuantityField label="Quantidade" value={line.quantity}
            onChange={value => updateLine(line.key, { quantity: value })} required />
          <CurrencyField label="Custo unitário" value={line.cost}
            onChange={value => updateLine(line.key, { cost: value })} required />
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
      <TextField size="small" label="Confirmação" value={idempotencyKey.slice(0, 12) + "…"}
        disabled helperText="A chave de idempotência evita duplicar a entrada se a conexão falhar." />
    </EntityModal>

    <EntityModal open={nfeOpen} title="Importar XML NF-e"
      description="Fornecedor, documento e itens vêm da própria nota. Produtos e unidades são
        casados pelo código; uma nota já importada é recusada."
      busy={nfeBusy} error={nfeError} onClose={() => setNfeOpen(false)}
      onSubmit={() => void submitNfe()} submitLabel="Importar">
      <SelectField label="Depósito" value={nfeWarehouseId} onChange={setNfeWarehouseId}
        options={lookups.warehouseOptions} required />
      <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2, p: 2 }}>
        <Stack spacing={1} alignItems="flex-start">
          <Button component="label" variant="outlined" startIcon={<UploadFileRounded />}>
            Escolher arquivo XML
            <Box component="input" type="file" hidden accept=".xml,text/xml,application/xml"
              onChange={event => void pickNfeFile(event.target.files?.[0] ?? null)} />
          </Button>
          <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
            {nfeFileName
              ? `Arquivo selecionado: ${nfeFileName}`
              : "Nenhum arquivo selecionado. Aceita o XML da NF-e ou o nfeProc."}
          </Typography>
        </Stack>
      </Box>
      <TextField size="small" label="Confirmação" value={nfeKey.slice(0, 12) + "…"}
        disabled helperText="Se a conexão cair, reenviar o mesmo arquivo não duplica a entrada." />
    </EntityModal>
  </Box>;
}
