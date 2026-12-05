// Mapa de mesas do console: visão de consulta do salão. A situação de cada mesa vem do
// SalonBoard; o valor em aberto é cruzado com a lista de comandas ativas quando o perfil
// tem acesso a pedidos. Nenhuma operação de salão é feita aqui.
import { useEffect, useMemo, useState } from "react";
import {
  Alert, Box, Button, FormControlLabel, MenuItem, Stack, Switch, TextField, Typography,
} from "@mui/material";
import { useQuery } from "@tanstack/react-query";
import { apiBaseUrl } from "../../shared/api/client";
import { createOrdersApi } from "../../features/orders/api";
import { adminApi } from "./adminApi";
import {
  DashboardCard, EmptyState, LoadingState, PageHeader, SectionCard,
} from "../../shared/components/admin/primitives";
import { useOperationsAuth } from "../operations/AuthContext";
import { SalonTableCard } from "./SalonTableCard";
import { groupTablesByRoom, indexOrdersById, orderValueCents } from "./salon";

export function FloorMapPage() {
  const auth = useOperationsAuth();
  const token = auth.token;
  const establishmentId = auth.establishmentId;
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("floor.read");
  const canOrders = permissions.includes("orders.read");

  const baseUrl = apiBaseUrl(import.meta.env.VITE_API_BASE_URL);
  const ordersApi = useMemo(() => createOrdersApi(window.fetch.bind(window), baseUrl), [baseUrl]);

  const [roomFilter, setRoomFilter] = useState("");
  const [autoRefresh, setAutoRefresh] = useState(false);
  const [now, setNow] = useState(() => Date.now());

  useEffect(() => {
    const timer = window.setInterval(() => setNow(Date.now()), 30_000);
    return () => window.clearInterval(timer);
  }, []);

  const board = useQuery({
    queryKey: ["admin-salon-board", establishmentId, roomFilter],
    queryFn: () => ordersApi.salonBoard(token!, establishmentId, roomFilter || undefined),
    enabled: canRead && Boolean(token) && Boolean(establishmentId),
    refetchInterval: autoRefresh ? 15_000 : false,
  });

  const rooms = useQuery({
    queryKey: ["admin-ref", "establishment", establishmentId, "rooms"],
    queryFn: () => adminApi.lookup(token!, "establishment", establishmentId, "rooms"),
    enabled: canRead && Boolean(token) && Boolean(establishmentId),
    staleTime: 60_000,
  });

  const openOrders = useQuery({
    queryKey: ["admin-salon-open-orders", establishmentId],
    queryFn: () => ordersApi.list(token!, establishmentId, { status: "active", limit: 500 }),
    enabled: canRead && canOrders && Boolean(token) && Boolean(establishmentId),
    refetchInterval: autoRefresh ? 15_000 : false,
  });

  const tables = board.data?.data ?? [];
  const summary = board.data?.summary;
  const groups = useMemo(() => groupTablesByRoom(tables), [tables]);
  const ordersById = useMemo(
    () => indexOrdersById(openOrders.data?.data ?? []), [openOrders.data]);

  const roomOptions = useMemo(() => {
    const options = (rooms.data ?? []).map(row => ({
      value: row.id,
      label: String(row.name ?? row.description ?? row.id),
    }));
    const known = new Set(options.map(option => option.value));
    for (const group of groups) {
      if (!known.has(group.roomId)) {
        options.push({ value: group.roomId, label: group.roomName });
        known.add(group.roomId);
      }
    }
    return options;
  }, [rooms.data, groups]);

  function refresh() {
    void board.refetch();
    if (canOrders) void openOrders.refetch();
  }

  if (!canRead) {
    return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
      <PageHeader title="Mapa de mesas"
        description="Visão por ambiente com a situação de cada mesa e o valor em aberto." />
      <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2,
        backgroundColor: "background.paper" }}>
        <EmptyState title="Acesso restrito ao salão"
          description="Seu perfil não possui a permissão floor.read. Peça ao administrador para liberar o módulo de salão." />
      </Box>
    </Box>;
  }

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Mapa de mesas"
      description="Situação das mesas por ambiente, com o valor em aberto da comanda. Tela somente de consulta: os pedidos são operados no PDV."
      actions={<>
        <FormControlLabel control={<Switch size="small" checked={autoRefresh}
          onChange={event => setAutoRefresh(event.target.checked)} />}
          label={<Typography sx={{ fontSize: 14 }}>Atualizar a cada 15 s</Typography>} />
        <Button variant="outlined" onClick={refresh} disabled={board.isFetching}>
          Atualizar
        </Button>
      </>} />

    <Box sx={{ display: "grid", gap: 1.5, mb: 2.5,
      gridTemplateColumns: { xs: "repeat(2,minmax(0,1fr))", md: "repeat(3,minmax(0,1fr))",
        xl: "repeat(6,minmax(0,1fr))" } }}>
      <DashboardCard label="Mesas livres" value={summary?.free ?? 0} tone="success" />
      <DashboardCard label="Ocupadas" value={summary?.occupied ?? 0} tone="info" />
      <DashboardCard label="Com itens prontos" value={summary?.ready ?? 0} tone="success" />
      <DashboardCard label="Chamados" value={summary?.calls ?? 0} tone="warning" />
      <DashboardCard label="Contas pedidas" value={summary?.bill_requests ?? 0} tone="warning" />
      <DashboardCard label="Pendências comerciais" value={summary?.commercial_pending ?? 0}
        tone="danger" />
    </Box>

    <Stack direction={{ xs: "column", sm: "row" }} spacing={1.5} alignItems={{ sm: "center" }}
      sx={{ mb: 2 }}>
      <TextField select size="small" label="Ambiente" value={roomFilter}
        onChange={event => setRoomFilter(event.target.value)} sx={{ minWidth: 220 }}>
        <MenuItem value="">Todos os ambientes</MenuItem>
        {roomOptions.map(option =>
          <MenuItem key={option.value} value={option.value}>{option.label}</MenuItem>)}
      </TextField>
      <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
        {tables.length} {tables.length === 1 ? "mesa no quadro" : "mesas no quadro"}
        {canOrders ? "" : " · valor em aberto exige permissão de pedidos"}
      </Typography>
    </Stack>

    {board.error && <Box sx={{ mb: 2 }}>
      <Alert severity="warning" action={<Button color="inherit" size="small" onClick={refresh}>
        Tentar de novo</Button>}>
        Não foi possível atualizar o quadro do salão. A última leitura permanece visível.
      </Alert>
    </Box>}

    {board.isLoading && !board.data
      ? <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2, backgroundColor: "background.paper" }}>
        <LoadingState label="Carregando mapa de mesas" rows={6} />
      </Box>
      : groups.length === 0
        ? <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2,
          backgroundColor: "background.paper" }}>
          <EmptyState title="Nenhuma mesa no quadro"
            description={roomFilter
              ? "Não há mesas ativas neste ambiente."
              : "Cadastre ambientes e mesas ativas para visualizar o mapa do salão."} />
        </Box>
        : <Stack spacing={2}>
          {groups.map(group => <SectionCard key={group.roomId} title={group.roomName}
            description={`${group.tables.length} ${group.tables.length === 1 ? "mesa" : "mesas"}`}>
            <Box sx={{ display: "grid", gap: 1.5, p: 2,
              gridTemplateColumns: { xs: "repeat(2,minmax(0,1fr))", sm: "repeat(3,minmax(0,1fr))",
                lg: "repeat(4,minmax(0,1fr))", xl: "repeat(5,minmax(0,1fr))" } }}>
              {group.tables.map(table => <SalonTableCard key={table.table_id} table={table}
                valueCents={orderValueCents(table.order_id, ordersById)} now={now} />)}
            </Box>
          </SectionCard>)}
        </Stack>}
  </Box>;
}
