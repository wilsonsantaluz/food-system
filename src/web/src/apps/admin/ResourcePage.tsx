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
import {
  BooleanField, ConfirmDialog, CurrencyField, DateTimeField, EntityModal, FormField, QuantityField, SelectField,
} from "../../shared/components/admin/forms";
import { DataGrid, type Column, type SortState } from "../../shared/components/admin/DataGrid";
import {
  ErrorState, PageHeader, PermissionGuard, RowAction, StatusBadge,
} from "../../shared/components/admin/primitives";
import { formatDateTime, formatMilli, fromLocalInput, toLocalInput, formatCentsInput, parseCents } from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";
import { ProductImageField } from "./ProductImageField";

type FormValue = string | boolean | number | null;
type FormState = Record<string, FormValue>;

function useDebounced<T>(value: T, delay = 300): T {
  const [debounced, setDebounced] = useState(value);
  useEffect(() => {
    const timer = window.setTimeout(() => setDebounced(value), delay);
    return () => window.clearTimeout(timer);
  }, [value, delay]);
  return debounced;
}

function refLabel(row: ResourceRow): string {
  const code = typeof row.code === "string" ? row.code : "";
  const description = typeof row.description === "string" ? row.description
    : typeof row.name === "string" ? row.name
      : typeof row.question === "string" ? row.question
        : typeof row.identification === "string" ? row.identification : "";
  if (code && description) return `${code} · ${description}`;
  return code || description || row.id;
}

function initialForm(def: ResourceDef, row?: ResourceRow): FormState {
  const state: FormState = { active: row ? row.active !== false : true };
  for (const field of def.fields) {
    const raw = row?.[field.name];
    switch (field.kind) {
      case "boolean":
        state[field.name] = Boolean(raw);
        break;
      case "integer":
        state[field.name] = raw === null || raw === undefined ? "" : String(raw);
        break;
      case "money":
      case "quantity":
        state[field.name] = typeof raw === "number" ? raw : null;
        break;
      case "percent":
        state[field.name] = typeof raw === "number" ? formatCentsInput(raw) : "";
        break;
      case "datetime":
        state[field.name] = typeof raw === "string" ? toLocalInput(raw) : "";
        break;
      default:
        state[field.name] = raw === null || raw === undefined ? "" : String(raw);
    }
  }
  return state;
}

function buildInput(def: ResourceDef, form: FormState): Record<string, unknown> {
  const input: Record<string, unknown> = { active: form.active === true };
  for (const field of def.fields) {
    const value = form[field.name];
    switch (field.kind) {
      case "boolean":
        input[field.name] = value === true;
        break;
      case "integer":
        input[field.name] = String(value ?? "").trim() === "" ? null : Number(value);
        break;
      case "money":
      case "quantity":
        input[field.name] = value === null || value === undefined ? null : value;
        break;
      case "percent":
        input[field.name] = parseCents(String(value ?? ""));
        break;
      case "datetime":
        input[field.name] = fromLocalInput(String(value ?? ""));
        break;
      default:
        {
          const text = String(value ?? "").trim();
          input[field.name] = text === "" ? null : text;
        }
    }
  }
  return input;
}

function validate(def: ResourceDef, form: FormState): string {
  for (const field of def.fields) {
    const value = form[field.name];
    // Desmarcado é uma resposta válida: "Disponível: não" precisa gravar.
    const empty = value === null || value === undefined || value === "";
    if (field.required && empty) return `Informe: ${field.label}.`;
    if (empty) continue;
    if (field.kind === "integer" && !/^-?\d+$/.test(String(value))) {
      return `${field.label} deve ser um número inteiro.`;
    }
    if (field.kind === "percent" && parseCents(String(value)) === null) {
      return `${field.label} deve ser um número, como 2,99.`;
    }
    if (field.kind === "digits" && !/^\d+$/.test(String(value))) {
      return `${field.label} deve conter apenas dígitos.`;
    }
    if (field.kind === "text" && field.maxLength && String(value).length > field.maxLength) {
      return `${field.label} deve ter até ${field.maxLength} caracteres.`;
    }
  }
  const from = String(form.valid_from ?? "");
  const until = String(form.valid_until ?? "");
  // Mesmo formato AAAA-MM-DDTHH:mm: a ordem textual é a cronológica.
  if (from && until && until <= from) return "Vigente até deve ser posterior a Vigente desde.";
  return "";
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
      return labels.get(`${field.reference.scope}:${field.reference.route}`)?.get(String(raw))
        ?? String(raw);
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
  const [form, setForm] = useState<FormState>({});
  const [formError, setFormError] = useState("");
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
      const rows = referenceQueries[index]?.data ?? [];
      map.set(key, new Map(rows.map(row => [row.id, refLabel(row)])));
    });
    return map;
  }, [referenceFields, referenceQueries]);

  const options = useMemo(() => {
    const map = new Map<string, Array<{ value: string; label: string; row: ResourceRow }>>();
    referenceFields.forEach((field, index) => {
      const ref = field.reference!;
      const key = `${ref.scope}:${ref.route}`;
      const rows = referenceQueries[index]?.data ?? [];
      map.set(key, rows.map(row => ({ value: row.id, label: refLabel(row), row })));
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

  function openCreate() {
    setEditing(null);
    setForm(initialForm(def));
    setFormError("");
    setFormOpen(true);
  }

  function openEdit(row: ResourceRow) {
    setEditing(row);
    setForm(initialForm(def, row));
    setFormError("");
    setFormOpen(true);
  }

  async function save() {
    const problem = validate(def, form);
    if (problem) { setFormError(problem); return; }
    setBusy(true);
    setFormError("");
    try {
      const input = buildInput(def, form);
      if (editing) {
        await adminApi.update(token!, def.scope, ownerId, def.route, editing.id, input,
          Number(editing.version ?? 1));
        setNotice(`${capital} atualizad${end}.`);
      } else {
        await adminApi.create(token!, def.scope, ownerId, def.route, input);
        setNotice(`${capital} incluíd${end}.`);
      }
      setFormOpen(false);
      await queryClient.invalidateQueries({ queryKey: ["admin-list", def.route] });
      // Cadastros que apontam para si mesmos (categoria e subcategoria) releem as opções.
      await queryClient.invalidateQueries({ queryKey: ["admin-ref"] });
    } catch (failure) {
      setFormError(failure instanceof ApiError ? failure.message : "Não foi possível salvar.");
    } finally {
      setBusy(false);
    }
  }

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

  function setField(name: string, value: FormValue) {
    setForm(current => {
      const next = { ...current, [name]: value };
      // Campo que depende de outro (tamanho -> produto): ao trocar o pai, descarta o valor que deixou de valer.
      for (const dependent of def.fields) {
        const link = dependent.reference?.dependsOn;
        if (!link || link.formField !== name || !next[dependent.name]) continue;
        const key = `${dependent.reference!.scope}:${dependent.reference!.route}`;
        const stillValid = (options.get(key) ?? []).some(option => option.value === next[dependent.name]
          && String(option.row[link.rowField] ?? "") === String(value ?? ""));
        if (!stillValid) next[dependent.name] = "";
      }
      return next;
    });
  }

  function renderField(field: FieldDef) {
    const value = form[field.name];
    switch (field.kind) {
      case "boolean":
        return <BooleanField key={field.name} label={field.label} value={value === true}
          onChange={next => setField(field.name, next)} helperText={field.helper} />;
      case "money":
        return <CurrencyField key={field.name} label={field.label}
          value={typeof value === "number" ? value : null}
          onChange={next => setField(field.name, next)} required={field.required}
          helperText={field.helper} />;
      case "quantity":
        return <QuantityField key={field.name} label={field.label}
          value={typeof value === "number" ? value : null}
          onChange={next => setField(field.name, next)} required={field.required}
          helperText={field.helper} />;
      case "choice":
      case "reference": {
        const link = field.reference?.dependsOn;
        const parent = link ? String(form[link.formField] ?? "") : "";
        const refOptions = field.reference
          ? (options.get(`${field.reference.scope}:${field.reference.route}`) ?? [])
            .filter(option => !link || (parent !== "" && String(option.row[link.rowField] ?? "") === parent))
          : field.options ?? [];
        return <SelectField key={field.name} label={field.label} value={String(value ?? "")}
          onChange={next => setField(field.name, next)} options={refOptions}
          required={field.required} helperText={field.helper} />;
      }
      case "datetime":
        return <DateTimeField key={field.name} label={field.label} value={String(value ?? "")}
          onChange={next => setField(field.name, next)} required={field.required}
          helperText={field.helper} defaultTime={field.defaultTime} />;
      default:
        return <FormField key={field.name} label={field.label} value={String(value ?? "")}
          onChange={next => setField(field.name, next)} required={field.required}
          maxLength={field.maxLength} helperText={field.helper} placeholder={field.placeholder}
          type={field.kind === "integer" ? "text" : "text"} />;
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

    <EntityModal open={formOpen} maxWidth="md"
      title={editing ? `Editar ${def.singular}` : newLabel}
      description={def.description} busy={busy} error={formError}
      onClose={() => setFormOpen(false)} onSubmit={() => void save()}>
      <Box sx={{ display: "grid", gridTemplateColumns: { xs: "1fr", sm: "1fr 1fr" }, gap: 2 }}>
        {def.key === "products" && <Box sx={{ gridColumn: "1 / -1" }}>
          <ProductImageField token={token ?? ""} companyId={companyId}
            productId={editing?.id}
            canWrite={permissions.includes(`${def.permission}.write`)} />
        </Box>}
        {def.fields.map(renderField)}
        <BooleanField label="Ativo" value={form.active !== false}
          onChange={next => setField("active", next)}
          helperText="Registros inativos permanecem no histórico." />
      </Box>
    </EntityModal>

    <ConfirmDialog open={deleting !== null} busy={busy} error={deleteError}
      title={`Excluir ${def.singular}?`}
      message={<>O registro será removido definitivamente. Se estiver em uso, o servidor
        recusará a exclusão para preservar os vínculos.</>}
      confirmLabel="Excluir" onClose={() => setDeleting(null)}
      onConfirm={() => void confirmDelete()} />
  </Box>;
}
