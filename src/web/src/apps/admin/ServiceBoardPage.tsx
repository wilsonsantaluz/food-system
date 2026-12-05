// Atendimentos abertos: consulta somente leitura das comandas em andamento.
// O recorte oficial (abertas/em fechamento) é do servidor; a busca é apenas auxiliar.
import { useEffect, useMemo, useState } from "react";
import { Box, Button, Stack, Typography } from "@mui/material";
import { useQuery } from "@tanstack/react-query";
import { apiBaseUrl, formatCents } from "../../shared/api/client";
import { createOrdersApi } from "../../features/orders/api";
import type { Order } from "../../features/orders/api";
import { DataGrid } from "../../shared/components/admin/DataGrid";
import type { Column } from "../../shared/components/admin/DataGrid";
import {
  EmptyState, PageHeader, StatusBadge,
} from "../../shared/components/admin/primitives";
import { useOperationsAuth } from "../operations/AuthContext";
import {
  channelLabel, formatElapsed, orderMatchesSearch, orderStatusLabel, orderStatusTone,
} from "./salon";

export function ServiceBoardPage() {
  const auth = useOperationsAuth();
  const token = auth.token;
  const establishmentId = auth.establishmentId;
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("orders.read");

  const baseUrl = apiBaseUrl(import.meta.env.VITE_API_BASE_URL);
  const ordersApi = useMemo(() => createOrdersApi(window.fetch.bind(window), baseUrl), [baseUrl]);

  const [search, setSearch] = useState("");
  const [now, setNow] = useState(() => Date.now());

  useEffect(() => {
    const timer = window.setInterval(() => setNow(Date.now()), 30_000);
    return () => window.clearInterval(timer);
  }, []);

  const active = useQuery({
    queryKey: ["admin-service-orders", establishmentId],
    queryFn: () => ordersApi.list(token!, establishmentId, { status: "active", limit: 200 }),
    enabled: canRead && Boolean(token) && Boolean(establishmentId),
  });

  const rows = useMemo(() => (active.data?.data ?? [])
    .filter(order => orderMatchesSearch(order, search)), [active.data, search]);

  const columns: Column<Order>[] = [
    { key: "number", header: "Comanda", width: 110, render: row =>
      <Box component="span" sx={{ fontWeight: 600 }}>#{row.number}</Box> },
    { key: "table", header: "Mesa", width: 130, render: row =>
      row.table_identification ?? (row.call_number ? `Senha ${row.call_number}` : "—") },
    { key: "channel", header: "Canal", width: 120, render: row => channelLabel(row.channel) },
    { key: "customer", header: "Cliente", render: row => row.customer_name ?? "—" },
    { key: "status", header: "Status", width: 160, render: row =>
      <StatusBadge label={orderStatusLabel(row.status)} tone={orderStatusTone(row.status)} /> },
    { key: "total", header: "Total", align: "right", width: 140, render: row =>
      <Box component="span" sx={{ fontFamily: "monospace", fontWeight: 600 }}>
        {formatCents(row.total_cents)}
      </Box> },
    { key: "elapsed", header: "Tempo aberto", align: "right", width: 150,
      render: row => formatElapsed(row.opened_at, now) },
  ];

  if (!canRead) {
    return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
      <PageHeader title="Atendimentos"
        description="Comandas abertas e em fechamento neste estabelecimento." />
      <Box sx={{ border: 1, borderColor: "divider", borderRadius: 1.5,
        backgroundColor: "background.paper" }}>
        <EmptyState title="Acesso restrito aos atendimentos"
          description="Seu perfil não possui a permissão orders.read. Peça ao administrador para liberar o módulo de pedidos." />
      </Box>
    </Box>;
  }

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Atendimentos"
      description="Comandas abertas e em fechamento, sem edição. A operação dos pedidos acontece no PDV."
      actions={<Button variant="outlined" onClick={() => void active.refetch()}
        disabled={active.isFetching}>Atualizar</Button>} />

    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 1.5, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <DataGrid columns={columns} rows={rows} getKey={row => row.id} minHeight={320}
        search={{ value: search, onChange: setSearch,
          placeholder: "Buscar comanda, mesa, cliente…" }}
        loading={active.isLoading}
        error={active.error instanceof Error ? active.error.message : null}
        onRetry={() => void active.refetch()}
        emptyTitle={search ? "Nenhum atendimento para esta busca" : "Nenhum atendimento em aberto"}
        emptyDescription={search
          ? "Ajuste a busca por comanda, mesa, cliente, canal ou status."
          : "Quando uma comanda for aberta no PDV, ela aparece aqui enquanto estiver em andamento."}
        footer={<Stack direction={{ xs: "column", sm: "row" }} spacing={2}
          justifyContent="space-between">
          <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
            {rows.length} {rows.length === 1 ? "atendimento" : "atendimentos"}
            {search ? " no filtro" : ""} · limite de 200 comandas
          </Typography>
          <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
            Somente abertas e em fechamento
          </Typography>
        </Stack>} />
    </Box>
  </Box>;
}
