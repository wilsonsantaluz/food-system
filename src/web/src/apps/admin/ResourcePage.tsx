import { useEffect, useMemo, useState } from "react";
import type { ReactNode } from "react";
import {
  Alert, Box, Button, MenuItem, Pagination, Stack, TextField,
} from "@mui/material";
import { useQueries, useQuery, useQueryClient } from "@tanstack/react-query";
import AddRounded from "@mui/icons-material/AddRounded";
import EditRounded from "@mui/icons-material/EditRounded";
import DeleteOutlineRounded from "@mui/icons-material/DeleteOutlineRounded";
import { ApiError, formatCents } from "../../shared/api/client";
import type { ResourceRow } from "../../shared/api/admin";
import { adminApi } from "./adminApi";
import type { FieldDef, ResourceDef } from "./resources";
import { ConfirmDialog } from "../../shared/components/admin/forms";
import { DataGrid, type Column, type SortState } from "../../shared/components/admin/DataGrid";
import {
  ErrorState, PageHeader, PermissionGuard, RowAction, StatusBadge,
} from "../../shared/components/admin/primitives";
import { formatDateTime, formatMilli, formatCentsInput } from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";
import { ProductStepper } from "./ProductStepper";
import { ResourceEditorDialog } from "./ResourceEditor";
import { lookupLabel as refLabel, UNAVAILABLE_LABEL } from "./catalogLabels";

function useDebounced<T>(value: T, delay = 300): T {
  const [debounced, setDebounced] = useState(value);
  useEffect(() => {
    const timer = window.setTimeout(() => setDebounced(value), delay);
    return () => window.clearTimeout(timer);
  }, [value, delay]);
  return debounced;
}

function cellValue(field: FieldDef | undefined, row: ResourceRow,
  labels: Map<string, Map<string, string>>): string {
  if (!field) return "";
  const raw = row[field.name];
  if (raw === null || raw === undefined || raw === "") return "—";
  switch (field.kind) {
    case "boolean": return raw === true ? "Sim" : "Não";
    case "money": return typeof raw === "number" ? formatCents(raw) : String(raw);
    case "quantity": return typeof raw === "number" ? formatMilli(raw) : String(raw);
    case "choice": return field.options?.find(option => option.value === raw)?.label ?? String(raw);
    case "percent": return typeof raw === "number" ? `${formatCentsInput(raw)}%` : String(raw);
    case "datetime": return formatDateTime(String(raw));
    case "reference": {
      if (!field.reference) return String(raw);
      // Sem o mapa a consulta ainda carrega (ou falhou); com o mapa, o ID ausente é registro inativo/removido.
      const known = labels.get(`${field.reference.scope}:${field.reference.route}`);
      return known ? (known.get(String(raw)) ?? UNAVAILABLE_LABEL) : "…";
    }
    default: return String(raw);
  }
}

export function ResourcePage({ def, extraActions }: { def: ResourceDef; extraActions?: ReactNode }) {
  const auth = useOperationsAuth();
  const queryClient = useQueryClient();
  const token = auth.token;
  const companyId = auth.selected?.company.id ?? "";
  const establishmentId = auth.establishmentId;
  const ownerId = def.scope === "company" ? companyId : establishmentId;
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes(`${def.permission}.read`);

  const end = def.feminine ? "a" : "o";
  const capital = def.singular.charAt(0).toUpperCase() + def.singular.slice(1);
  const newLabel = `Nov${end} ${def.singular}`;
  const [search, setSearch] = useState("");
  const debouncedSearch = useDebounced(search);
  const [active, setActive] = useState<"all" | "yes" | "no">("yes");
  const [page, setPage] = useState(1);
  const [sort, setSort] = useState<SortState>(
    { field: def.sort ?? "", descending: false });
  const [editing, setEditing] = useState<ResourceRow | null>(null);
  const [formOpen, setFormOpen] = useState(false);
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState("");
  const [deleting, setDeleting] = useState<ResourceRow | null>(null);
  const [deleteError, setDeleteError] = useState("");

  const referenceFields = useMemo(() => {
    const seen = new Set<string>();
    return def.fields.filter(field => {
      if (field.kind !== "reference" || !field.reference) return false;
      const key = `${field.reference.scope}:${field.reference.route}`;
      if (seen.has(key)) return false;
      seen.add(key);
      return true;
    });
  }, [def]);

  const referenceQueries = useQueries({
    queries: referenceFields.map(field => {
      const ref = field.reference!;
      const owner = ref.scope === "company" ? companyId : establishmentId;
      return {
        queryKey: ["admin-ref", ref.scope, owner, ref.route],
        queryFn: () => adminApi.lookup(token!, ref.scope, owner, ref.route),
        enabled: canRead && Boolean(token) && Boolean(owner),
        // Sempre reconsulta ao abrir a tela: o que acabou de ser cadastrado precisa aparecer.
        staleTime: 0,
      };
    }),
  });

  const labels = useMemo(() => {
    const map = new Map<string, Map<string, string>>();
    referenceFields.forEach((field, index) => {
      const ref = field.reference!;
      const key = `${ref.scope}:${ref.route}`;
      const rows = referenceQueries[index]?.data;
      if (rows) map.set(key, new Map(rows.map(row => [row.id, refLabel(row)])));
    });
    return map;
  }, [referenceFields, referenceQueries]);

  const list = useQuery({
    queryKey: ["admin-list", def.route, ownerId, page, debouncedSearch, active,
      sort.field, sort.descending],
    queryFn: () => adminApi.list(token!, def.scope, ownerId, def.route, {
      page, pageSize: 25,
      search: debouncedSearch,
      active: active === "all" ? "all" : active === "yes",
      sort: sort.field ? `${sort.descending ? "-" : ""}${sort.field}` : undefined,
    }),
    enabled: canRead && Boolean(token) && Boolean(ownerId),
  });

  useEffect(() => { setPage(1); }, [debouncedSearch, active]);
  useEffect(() => { setNotice(""); }, [def.route]);

  function openCreate() { setEditing(null); setFormOpen(true); }

  function openEdit(row: ResourceRow) { setEditing(row); setFormOpen(true); }

  async function confirmDelete() {
    if (!deleting) return;
    setBusy(true);
    setDeleteError("");
    try {
      await adminApi.remove(token!, def.scope, ownerId, def.route, deleting.id,
        Number(deleting.version ?? 1));
      setDeleting(null);
      setNotice(`${capital} excluíd${end}.`);
      await queryClient.invalidateQueries({ queryKey: ["admin-list", def.route] });
      // Cadastros que apontam para si mesmos (categoria e subcategoria) releem as opções.
      await queryClient.invalidateQueries({ queryKey: ["admin-ref"] });
    } catch (failure) {
      setDeleteError(failure instanceof ApiError ? failure.message : "Não foi possível excluir.");
    } finally {
      setBusy(false);
    }
  }

  if (!canRead) {
    return <ErrorState message={`Seu perfil não tem permissão para consultar ${def.title.toLowerCase()}.`} />;
  }

  const rows = list.data?.data ?? [];
  const total = list.data?.meta.total ?? 0;
  const pageCount = Math.max(1, Math.ceil(total / 25));

  const columns: Column<ResourceRow>[] = def.columns.map(name => {
    const field = def.fields.find(item => item.name === name);
    return {
      key: name,
      header: field?.label ?? name,
      sortable: Boolean(field && field.kind !== "boolean"),
      render: (row: ResourceRow) => name === "name" || name === "description"
        ? <Box component="span" sx={{ fontWeight: 600 }}>{cellValue(field, row, labels)}</Box>
        : cellValue(field, row, labels),
    };
  });
  columns.push({
    key: "status",
    header: "Situação",
    width: 110,
    render: row => <StatusBadge label={row.active === false ? "Inativo" : "Ativo"}
      tone={row.active === false ? "neutral" : "success"} />,
  });
  if (def.fields.some(field => field.name === "updated_at")) {
    columns.push({ key: "updated_at", header: "Atualizado", width: 150,
      render: row => formatDateTime(String(row.updated_at ?? "")) });
  }

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title={def.title} description={def.description}
      actions={<Box sx={{ display: "flex", gap: 1, flexWrap: "wrap" }}>
        {extraActions}
        <PermissionGuard permissions={permissions} required={`${def.permission}.write`}>
          <Button variant="contained" startIcon={<AddRounded />} onClick={openCreate}>
            {newLabel}
          </Button>
        </PermissionGuard>
      </Box>} />

    {notice && <Alert severity="success" role="status" onClose={() => setNotice("")}
      sx={{ mb: 2 }}>{notice}</Alert>}

    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 1.5, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <DataGrid columns={columns} rows={rows} getKey={row => row.id}
        loading={list.isLoading} error={list.error instanceof Error ? list.error.message : null}
        onRetry={() => void list.refetch()}
        serverSide
        search={{ value: search, onChange: setSearch, placeholder: `Buscar ${def.singular}…` }}
        toolbar={<TextField select size="small" label="Situação" value={active}
          onChange={event => setActive(event.target.value as "all" | "yes" | "no")}
          sx={{ minWidth: 132, "& .MuiOutlinedInput-root": { minHeight: 34 } }}>
          <MenuItem value="yes">Ativos</MenuItem>
          <MenuItem value="no">Inativos</MenuItem>
          <MenuItem value="all">Todos</MenuItem>
        </TextField>}
        emptyTitle={`Nenhum${def.feminine ? "a" : ""} ${def.singular} encontrad${end}`}
        emptyDescription={search ? "Ajuste a busca ou o filtro de situação."
          : `Use “${newLabel}” para começar.`}
        sort={sort.field ? sort : undefined}
        onSortChange={next => { setSort(next); setPage(1); }}
        rowActions={row => <PermissionGuard permissions={permissions}
          required={`${def.permission}.write`}>
          <RowAction label={`Editar ${def.singular}`} icon={<EditRounded />}
            onClick={() => openEdit(row)} />
          <RowAction label={`Excluir ${def.singular}`} tone="danger"
            icon={<DeleteOutlineRounded />}
            onClick={() => { setDeleteError(""); setDeleting(row); }} />
        </PermissionGuard>}
        footer={<Stack direction={{ xs: "column", sm: "row" }} justifyContent="space-between"
          alignItems="center" spacing={1}>
          <Box component="span" sx={{ fontSize: 12.5, color: "text.secondary" }}>
            {total} {total === 1 ? "registro" : "registros"}
          </Box>
          <Pagination size="small" count={pageCount} page={page}
            onChange={(_, value) => setPage(value)} />
        </Stack>} />
    </Box>

    {formOpen && (def.key === "products"
      ? <ProductStepper product={editing}
        onClose={() => setFormOpen(false)}
        onSaved={message => {
          setNotice(message);
          void queryClient.invalidateQueries({ queryKey: ["admin-list", def.route] });
          void queryClient.invalidateQueries({ queryKey: ["admin-ref"] });
        }} />
      : <ResourceEditorDialog def={def} row={editing} onClose={() => setFormOpen(false)}
        onSaved={(_, created) => {
          setFormOpen(false);
          setNotice(`${capital} ${created ? "incluíd" : "atualizad"}${end}.`);
          void queryClient.invalidateQueries({ queryKey: ["admin-list", def.route] });
        }} />)}

    <ConfirmDialog open={deleting !== null} busy={busy} error={deleteError}
      title={`Excluir ${def.singular}?`}
      message={<>O registro será removido definitivamente. Se estiver em uso, o servidor
        recusará a exclusão para preservar os vínculos.</>}
      confirmLabel="Excluir" onClose={() => setDeleting(null)}
      onConfirm={() => void confirmDelete()} />
  </Box>;
}
