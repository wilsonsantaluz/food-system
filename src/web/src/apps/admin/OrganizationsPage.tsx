import { useMemo, useState } from "react";
import { Box, Button, Pagination, Stack, Typography } from "@mui/material";
import AddRounded from "@mui/icons-material/AddRounded";
import EditRounded from "@mui/icons-material/EditRounded";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { ApiError } from "../../shared/api/client";
import type { OrganizationKind, OrganizationRow } from "../../shared/api/admin";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import {
  BooleanField, EntityModal, FormField, SelectField,
} from "../../shared/components/admin/forms";
import {
  ErrorState, PageHeader, PermissionGuard, RowAction, StatusBadge,
} from "../../shared/components/admin/primitives";
import { useOperationsAuth } from "../operations/AuthContext";

type ParentSource = { kind: OrganizationKind; label: string; helper: string };

type OrganizationConfig = {
  kind: OrganizationKind;
  title: string;
  singular: string;
  description: string;
  permission: string;
  parent?: ParentSource;
  cnpj?: boolean;
  searchPlaceholder: string;
};

const configs = {
  company: {
    kind: "companies", title: "Empresas", singular: "empresa",
    description: "Empresas da instalação; cada uma reúne filiais, catálogo e usuários.",
    permission: "companies",
    parent: { kind: "economic-groups", label: "Grupo econômico",
      helper: "Opcional. Agrupa empresas do mesmo proprietário." },
    searchPlaceholder: "Buscar empresa…",
  },
  establishment: {
    kind: "establishments", title: "Filiais", singular: "filial",
    description: "Unidades físicas da empresa, com salão, caixa e estoque próprios.",
    permission: "establishments", cnpj: true,
    parent: { kind: "companies", label: "Empresa",
      helper: "A filial pertence a esta empresa e não muda de dono." },
    searchPlaceholder: "Buscar filial…",
  },
  "economic-group": {
    kind: "economic-groups", title: "Grupos econômicos", singular: "grupo",
    description: "Agrupam empresas sob o mesmo controle para administração conjunta.",
    permission: "groups",
    searchPlaceholder: "Buscar grupo…",
  },
} satisfies Record<string, OrganizationConfig>;

export function OrganizationsPage({ config }: { config: OrganizationConfig }) {
  const auth = useOperationsAuth();
  const queryClient = useQueryClient();
  const token = auth.token;
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes(`${config.permission}.read`);

  const [search, setSearch] = useState("");
  const [page, setPage] = useState(1);
  const [editing, setEditing] = useState<OrganizationRow | null>(null);
  const [formOpen, setFormOpen] = useState(false);
  const [name, setName] = useState("");
  const [parentId, setParentId] = useState("");
  const [cnpj, setCnpj] = useState("");
  const [active, setActive] = useState(true);
  const [formError, setFormError] = useState("");
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState("");

  const rowsQuery = useQuery({
    queryKey: ["admin-org", config.kind, page, search],
    queryFn: () => adminApi.organizations(token!, config.kind,
      { page, pageSize: 25, search, active: "all" }),
    enabled: canRead && Boolean(token),
  });

  const parentQuery = useQuery({
    queryKey: ["admin-org", config.parent?.kind, "lookup"],
    queryFn: () => adminApi.organizations(token!, config.parent!.kind,
      { pageSize: 100, active: true }),
    enabled: canRead && Boolean(config.parent) && Boolean(token),
    staleTime: 60_000,
  });

  const parentNames = useMemo(() => new Map(
    (parentQuery.data?.data ?? []).map(item => [item.id, item.name])), [parentQuery.data]);

  const parentOptions = useMemo(() => (parentQuery.data?.data ?? []).map(item => ({
    value: item.id, label: item.name,
  })), [parentQuery.data]);

  function openCreate() {
    setEditing(null); setName(""); setParentId(""); setCnpj(""); setActive(true);
    setFormError(""); setFormOpen(true);
  }

  function openEdit(row: OrganizationRow) {
    setEditing(row);
    setName(row.name);
    setParentId(String(row.economic_group_id ?? row.company_id ?? ""));
    setCnpj(String(row.cnpj ?? ""));
    setActive(row.active);
    setFormError(""); setFormOpen(true);
  }

  async function save() {
    if (!name.trim()) { setFormError("Informe o nome."); return; }
    if (!editing && config.parent && !parentId) {
      setFormError(`Escolha o ${config.parent.label.toLowerCase()}.`); return;
    }
    setBusy(true); setFormError("");
    try {
      if (editing) {
        await adminApi.updateOrganization(token!, config.kind, editing.id, {
          name: name.trim(), active, cnpj: cnpj.trim() || undefined,
        }, Number(editing.version ?? 1));
        setNotice(`${capitalize(config.singular)} atualizada.`);
      } else {
        await adminApi.createOrganization(token!, config.kind, {
          name: name.trim(), parentId: parentId || undefined, cnpj: cnpj.trim() || undefined,
        });
        setNotice(`${capitalize(config.singular)} incluída.`);
      }
      setFormOpen(false);
      await queryClient.invalidateQueries({ queryKey: ["admin-org", config.kind] });
    } catch (failure) {
      setFormError(failure instanceof ApiError ? failure.message : "Não foi possível salvar.");
    } finally { setBusy(false); }
  }

  if (!canRead) {
    return <ErrorState message={`Seu perfil não pode administrar ${config.title.toLowerCase()}.`} />;
  }

  const rows = rowsQuery.data?.data ?? [];
  const total = rowsQuery.data?.meta.total ?? 0;
  const pageCount = Math.max(1, Math.ceil(total / 25));

  const columns: Column<OrganizationRow>[] = [
    { key: "name", header: "Nome", render: row =>
      <Box component="span" sx={{ fontWeight: 600 }}>{row.name}</Box> },
    ...(config.parent ? [{
      key: "parent", header: config.parent.label,
      render: (row: OrganizationRow) => {
        const id = String(row.economic_group_id ?? row.company_id ?? "");
        return id ? parentNames.get(id) ?? id : "—";
      },
    }] : []),
    ...(config.cnpj ? [{ key: "cnpj", header: "CNPJ",
      render: (row: OrganizationRow) => row.cnpj || "—" }] : []),
    { key: "active", header: "Situação", width: 130, render: row =>
      <StatusBadge label={row.active ? "Ativo" : "Inativo"}
        tone={row.active ? "success" : "neutral"} /> },
  ];

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title={config.title} description={config.description}
      actions={<PermissionGuard permissions={permissions} required={`${config.permission}.write`}>
        <Button variant="contained" startIcon={<AddRounded />} onClick={openCreate}>
          Novo{config.singular === "empresa" ? "a" : " "}{config.singular}
        </Button>
      </PermissionGuard>} />

    {notice && <Typography role="status" sx={{ mb: 2, fontSize: 14, color: "success.main" }}>
      {notice}</Typography>}

    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 1.5, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <DataGrid columns={columns} rows={rows} getKey={row => row.id}
        search={{ value: search, onChange: value => { setSearch(value); setPage(1); },
          placeholder: config.searchPlaceholder }}
        rowActions={row => <PermissionGuard permissions={permissions}
          required={`${config.permission}.write`}>
          <RowAction label="Editar" icon={<EditRounded />} onClick={() => openEdit(row)} />
        </PermissionGuard>}
        loading={rowsQuery.isLoading}
        error={rowsQuery.error instanceof Error ? rowsQuery.error.message : null}
        onRetry={() => void rowsQuery.refetch()}
        emptyTitle={`Nenhum registro em ${config.title.toLowerCase()}`}
        emptyDescription={`Use “Novo” para cadastrar o primeiro registro.`}
        footer={<Stack direction="row" justifyContent="space-between" alignItems="center">
          <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
            {total} {total === 1 ? "registro" : "registros"}
          </Typography>
          <Pagination size="small" count={pageCount} page={page}
            onChange={(_, value) => setPage(value)} />
        </Stack>} />
    </Box>

    <EntityModal open={formOpen}
      title={editing ? `Editar ${config.singular}` : `Novo ${config.singular}`}
      description={config.parent?.helper} busy={busy} error={formError}
      onClose={() => setFormOpen(false)} onSubmit={() => void save()}>
      <FormField label="Nome" value={name} onChange={setName} required maxLength={120}
        autoFocus />
      {config.parent && !editing && <SelectField label={config.parent.label}
        value={parentId} onChange={setParentId} options={parentOptions} required
        helperText={config.parent.helper} />}
      {config.cnpj && <FormField label="CNPJ" value={cnpj} onChange={setCnpj} maxLength={14}
        placeholder="Somente dígitos" helperText="Opcional, com dígitos verificadores válidos." />}
      {editing && <BooleanField label="Ativo" value={active} onChange={setActive}
        helperText="Um registro inativo deixa de aparecer nas operações." />}
    </EntityModal>
  </Box>;
}

function capitalize(text: string): string {
  return text.charAt(0).toUpperCase() + text.slice(1);
}

export function CompaniesPage() {
  return <OrganizationsPage config={configs.company} />;
}

export function EstablishmentsPage() {
  return <OrganizationsPage config={configs.establishment} />;
}

export function EconomicGroupsPage() {
  return <OrganizationsPage config={configs["economic-group"]} />;
}
