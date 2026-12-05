import { useMemo, useState } from "react";
import {
  Box, Checkbox, FormControlLabel, MenuItem, Stack, TextField, Typography,
} from "@mui/material";
import { useQuery } from "@tanstack/react-query";
import { useSearchParams } from "react-router-dom";
import type { StockBalance } from "../../shared/api/admin";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import {
  PageHeader, StatusBadge,
} from "../../shared/components/admin/primitives";
import { formatCents } from "../../shared/api/client";
import { formatMilli } from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";
import { useStockLookups } from "./StockLookups";

export function StockBalancesPage() {
  const auth = useOperationsAuth();
  const lookups = useStockLookups();
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("stock.read");
  const canCost = permissions.includes("stock.cost");
  const token = auth.token;
  const [searchParams] = useSearchParams();

  const [warehouseId, setWarehouseId] = useState(searchParams.get("warehouse_id") ?? "");
  const [search, setSearch] = useState("");
  const [below, setBelow] = useState(false);

  const balances = useQuery({
    queryKey: ["stock-balances", lookups.establishmentId, warehouseId, search, below],
    queryFn: () => adminApi.balances(token!, lookups.establishmentId, {
      warehouseId: warehouseId || undefined,
      search: search || undefined,
      belowMinimum: below,
      limit: 500,
    }),
    enabled: canRead && Boolean(token) && Boolean(lookups.establishmentId),
  });

  const rows = balances.data ?? [];
  const totalQuantity = useMemo(
    () => rows.reduce((sum, row) => sum + row.available_milli, 0), [rows]);

  const columns: Column<StockBalance>[] = [
    { key: "product", header: "Produto", render: row => <Box>
      <Typography sx={{ fontSize: 14, fontWeight: 600 }}>{row.product_description}</Typography>
      <Typography sx={{ fontSize: 12, color: "text.secondary" }}>{row.product_code}</Typography>
    </Box> },
    { key: "warehouse", header: "Depósito", render: row => row.warehouse_name },
    { key: "quantity", header: "Saldo", align: "right", width: 120,
      render: row => <Box component="span" sx={{ fontFamily: "monospace" }}>
        {formatMilli(row.quantity_milli)}</Box> },
    { key: "reserved", header: "Reservado", align: "right", width: 120,
      render: row => formatMilli(row.reserved_milli) },
    { key: "available", header: "Disponível", align: "right", width: 130,
      render: row => <Box component="span" sx={{ fontFamily: "monospace", fontWeight: 600 }}>
        {formatMilli(row.available_milli)}</Box> },
    ...(canCost ? [{ key: "cost", header: "Custo médio", align: "right" as const, width: 130,
      render: (row: StockBalance) => formatCents(row.cost_cents) }] : []),
    { key: "minimum", header: "Mínimo", align: "right", width: 110,
      render: row => row.has_policy ? formatMilli(row.minimum_milli) : "—" },
    { key: "status", header: "Situação", width: 150, render: row =>
      !row.has_policy ? <StatusBadge label="Sem política" tone="neutral" />
        : row.below_minimum ? <StatusBadge label="Abaixo do mínimo" tone="warning" />
          : <StatusBadge label="Normal" tone="success" /> },
  ];

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Saldos de estoque" description={canCost
      ? "Saldo, reservas e custo médio por produto e depósito. Somente leitura: correções são feitas por movimentos rastreáveis."
      : "Saldo e reservas por produto e depósito. Somente leitura: correções são feitas por movimentos rastreáveis."} />

    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 1.5, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <DataGrid columns={columns} rows={rows} getKey={row => `${row.warehouse_id}:${row.product_id}`}
        search={{ value: search, onChange: setSearch, placeholder: "Buscar produto…" }}
        toolbar={<Stack direction="row" spacing={1.25} alignItems="center" flexWrap="wrap"
          useFlexGap>
          <TextField select size="small" label="Depósito" value={warehouseId}
            onChange={event => setWarehouseId(event.target.value)} sx={{ minWidth: 190 }}>
            <MenuItem value="">Todos</MenuItem>
            {lookups.warehouseOptions.map(option =>
              <MenuItem key={option.value} value={option.value}>{option.label}</MenuItem>)}
          </TextField>
          <FormControlLabel control={<Checkbox size="small" checked={below}
            onChange={event => setBelow(event.target.checked)} />}
            label={<Typography sx={{ fontSize: 13 }}>Somente abaixo do mínimo</Typography>} />
        </Stack>}
        loading={balances.isLoading}
        error={balances.error instanceof Error ? balances.error.message : null}
        onRetry={() => void balances.refetch()}
        emptyTitle="Nenhum saldo encontrado"
        emptyDescription={below ? "Nenhum produto abaixo do mínimo neste filtro."
          : "Os saldos aparecem depois da primeira entrada no depósito."}
        footer={<Stack direction={{ xs: "column", sm: "row" }} spacing={2}
          justifyContent="space-between">
          <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
            {rows.length} {rows.length === 1 ? "saldo" : "saldos"} · limite de 500 linhas
          </Typography>
          <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
            Disponível somado: {formatMilli(totalQuantity)}
          </Typography>
        </Stack>} />
    </Box>
  </Box>;
}
