import { useState } from "react";
import { Box, Button, Link, MenuItem, Stack, TextField, Typography } from "@mui/material";
import Grid from "@mui/material/Grid";
import Inventory2Rounded from "@mui/icons-material/Inventory2Rounded";
import WarningAmberRounded from "@mui/icons-material/WarningAmberRounded";
import RemoveShoppingCartRounded from "@mui/icons-material/RemoveShoppingCartRounded";
import PaidRounded from "@mui/icons-material/PaidRounded";
import RuleRounded from "@mui/icons-material/RuleRounded";
import VisibilityRounded from "@mui/icons-material/VisibilityRounded";
import { useQuery } from "@tanstack/react-query";
import { Link as RouterLink, useNavigate } from "react-router-dom";
import type { StockBalance, StockIndicators } from "../../shared/api/admin";
import { formatCents } from "../../shared/api/client";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import {
  DashboardCard, PageHeader, RowAction, StatusBadge,
} from "../../shared/components/admin/primitives";
import { formatMilli } from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";
import { useStockLookups } from "./StockLookups";

function indicatorValue(data: StockIndicators | undefined, key: keyof StockIndicators) {
  return data ? data[key] : "—";
}

function reconciliationLabel(mismatches: number) {
  return `${mismatches} ${mismatches === 1 ? "divergência" : "divergências"}`;
}

export function StockOverviewPage() {
  const auth = useOperationsAuth();
  const lookups = useStockLookups();
  const navigate = useNavigate();
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("stock.read");
  const token = auth.token;

  const [warehouseId, setWarehouseId] = useState("");

  const enabled = canRead && Boolean(token) && Boolean(lookups.establishmentId);

  const indicators = useQuery({
    queryKey: ["stock-indicators", lookups.establishmentId, warehouseId],
    queryFn: () => adminApi.indicators(token!, lookups.establishmentId, {
      warehouseId: warehouseId || undefined,
    }),
    enabled,
  });
  const lowStock = useQuery({
    queryKey: ["stock-balances", lookups.establishmentId, warehouseId, "", true],
    queryFn: () => adminApi.balances(token!, lookups.establishmentId, {
      warehouseId: warehouseId || undefined, belowMinimum: true, limit: 500,
    }),
    enabled,
  });

  const data = indicators.data;
  const low = lowStock.data ?? [];
  const mismatches = data?.reconciliation_mismatches;

  const columns: Column<StockBalance>[] = [
    { key: "product", header: "Produto", render: row => <Box>
      <Typography sx={{ fontSize: 14, fontWeight: 600 }}>{row.product_description}</Typography>
      <Typography sx={{ fontSize: 12, color: "text.secondary" }}>{row.product_code}</Typography>
    </Box> },
    { key: "warehouse", header: "Depósito", render: row => row.warehouse_name },
    { key: "quantity", header: "Saldo", align: "right", width: 120,
      render: row => <Box component="span" sx={{ fontFamily: "monospace" }}>
        {formatMilli(row.quantity_milli)}</Box> },
    { key: "minimum", header: "Mínimo", align: "right", width: 110,
      render: row => row.has_policy ? formatMilli(row.minimum_milli) : "—" },
  ];

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Visão geral do estoque"
      description="Indicadores da filial: produtos controlados, reposição pendente, ruptura, valor
        imobilizado e conferência entre o razão e os saldos."
      actions={<Stack direction="row" spacing={1.5} alignItems="center" flexWrap="wrap"
        useFlexGap>
        <TextField select size="small" label="Depósito" value={warehouseId}
          onChange={event => setWarehouseId(event.target.value)} sx={{ minWidth: 210 }}>
          <MenuItem value="">Todos os depósitos</MenuItem>
          {lookups.warehouseOptions.map(option =>
            <MenuItem key={option.value} value={option.value}>{option.label}</MenuItem>)}
        </TextField>
        <Button component={RouterLink} to="/admin/estoque/saldos" variant="outlined">
          Ver saldos
        </Button>
      </Stack>} />

    <Grid container spacing={2} sx={{ mb: 3 }}>
      <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
        <DashboardCard label="Produtos controlados" icon={<Inventory2Rounded fontSize="small" />}
          value={indicatorValue(data, "products_tracked")} tone="info"
          hint="Produtos com controle de estoque nesta filial." />
      </Grid>
      <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
        <DashboardCard label="Abaixo do mínimo" icon={<WarningAmberRounded fontSize="small" />}
          value={indicatorValue(data, "below_minimum")}
          tone={(data?.below_minimum ?? 0) > 0 ? "warning" : "success"}
          hint={(data?.below_minimum ?? 0) > 0 ? "Produtos que precisam de reposição."
            : "Nenhum produto abaixo do mínimo."} />
      </Grid>
      <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
        <DashboardCard label="Em ruptura" icon={<RemoveShoppingCartRounded fontSize="small" />}
          value={indicatorValue(data, "out_of_stock")}
          tone={(data?.out_of_stock ?? 0) > 0 ? "danger" : "success"}
          hint={(data?.out_of_stock ?? 0) > 0 ? "Produtos sem saldo disponível."
            : "Nenhum produto em ruptura."} />
      </Grid>
      {canRead && <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
        <DashboardCard label="Valor em estoque" icon={<PaidRounded fontSize="small" />}
          value={data ? formatCents(data.total_value_cents) : "—"} tone="neutral"
          hint="Custo médio do saldo disponível na filial." />
      </Grid>}
      <Grid size={{ xs: 12, sm: 6, lg: 3 }}>
        <DashboardCard label="Reconciliação" icon={<RuleRounded fontSize="small" />}
          tone={mismatches === 0 ? "success" : mismatches ? "warning" : "neutral"}
          value={mismatches === undefined ? "—" : mismatches === 0
            ? <StatusBadge label="Saldos conferem" tone="success" />
            : <StatusBadge label={reconciliationLabel(mismatches)} tone="warning" />}
          hint={mismatches
            ? <Link component={RouterLink} to="/admin/estoque/movimentacoes"
                underline="hover">Revise as Movimentações</Link>
            : "Razão e projeção de saldos estão alinhados."} />
      </Grid>
    </Grid>

    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 1.5, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <DataGrid columns={columns} rows={low} getKey={row => `${row.warehouse_id}:${row.product_id}`}
        toolbar={<Typography sx={{ fontWeight: 600, fontSize: 13.5, color: "text.secondary" }}>
          Produtos abaixo do mínimo</Typography>}
        loading={lowStock.isLoading}
        error={lowStock.error instanceof Error ? lowStock.error.message : null}
        onRetry={() => void lowStock.refetch()}
        rowActions={row => <RowAction label="Ver saldo" icon={<VisibilityRounded />}
          onClick={() => navigate(`/admin/estoque/saldos?warehouse_id=${row.warehouse_id}`)} />}
        emptyTitle="Estoque em dia"
        emptyDescription={warehouseId
          ? "Nenhum produto abaixo do mínimo neste depósito."
          : "Nenhum produto atingiu o mínimo configurado."}
        footer={<Stack direction={{ xs: "column", sm: "row" }} spacing={2}
          justifyContent="space-between">
          <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
            {low.length} {low.length === 1 ? "produto" : "produtos"} abaixo do mínimo
          </Typography>
          <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
            Limite de 500 linhas
          </Typography>
        </Stack>} />
    </Box>
  </Box>;
}
