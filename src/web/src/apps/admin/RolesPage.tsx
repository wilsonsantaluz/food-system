import { useMemo, useState } from "react";
import {
  Alert, Box, Button, Checkbox, FormControlLabel, Pagination, Stack, Typography,
} from "@mui/material";
import AddRounded from "@mui/icons-material/AddRounded";
import EditRounded from "@mui/icons-material/EditRounded";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { ApiError } from "../../shared/api/client";
import type { PermissionCode, RoleRow } from "../../shared/api/admin";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import {
  BooleanField, EntityModal, FormField, SelectField,
} from "../../shared/components/admin/forms";
import {
  ErrorState, PageHeader, PermissionGuard, RowAction, StatusBadge,
} from "../../shared/components/admin/primitives";
import { useOperationsAuth } from "../operations/AuthContext";

const scopeLabels: Record<string, string> = {
  installation: "Instalação",
  company: "Empresa",
  establishment: "Filial",
};

const moduleLabels: Record<string, string> = {
  companies: "Empresas", establishments: "Filiais", groups: "Grupos econômicos",
  users: "Usuários", roles: "Perfis", customers: "Clientes", catalog: "Catálogo",
  prices: "Preços", availability: "Disponibilidade", menus: "Cardápios", floor: "Salão",
  terminals: "Terminais", orders: "Comandas", cash: "Caixa", production: "Produção",
  production_sectors: "Setores de produção", stock: "Estoque", fiscal: "Fiscal",
  reports: "Relatórios", settings: "Configurações",
  card_fee_rules: "Taxas de cartão", financial_categories: "Categorias financeiras",
  payment_methods: "Formas de pagamento", payment_integration: "Integração de pagamento",
  payments: "Pagamentos", payables: "Contas a pagar", receivables: "Contas a receber",
  financial_reports: "Relatórios financeiros", delivery_zones: "Zonas de entrega",
  suppliers: "Fornecedores", service_requests: "Chamados de mesa",
  print_jobs: "Impressão", tracking: "Rastreio do pedido", staff_roles: "Funções da equipe",
};

const actionLabels: Record<string, string> = {
  read: "Consultar", write: "Alterar", receive: "Receber", issue: "Baixar",
  transfer: "Transferir", reverse: "Estornar", cancel: "Cancelar", close: "Fechar",
  reopen: "Reabrir", import: "Importar", export: "Exportar",
  manage: "Gerenciar", operate: "Operar", cancel_item: "Cancelar item", refund: "Estornar",
  complete: "Concluir", configure: "Configurar", start: "Iniciar", adjust: "Ajustar",
  cost: "Ver custos", emit: "Emitir", revoke: "Revogar", open_table: "Abrir mesa",
};

export function RolesPage() {
  const auth = useOperationsAuth();
  const queryClient = useQueryClient();
  const token = auth.token;
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("roles.read");

  const [search, setSearch] = useState("");
  const [page, setPage] = useState(1);
  const [notice, setNotice] = useState("");
  const [formError, setFormError] = useState("");
  const [busy, setBusy] = useState(false);
  const [editing, setEditing] = useState<RoleRow | null>(null);
  const [formOpen, setFormOpen] = useState(false);
  const [name, setName] = useState("");
  const [scopeKind, setScopeKind] = useState("establishment");
  const [companyId, setCompanyId] = useState("");
  const [active, setActive] = useState(true);
  const [selected, setSelected] = useState<string[]>([]);

  const roles = useQuery({
    queryKey: ["admin-roles"],
    queryFn: () => adminApi.roles(token!),
    enabled: canRead && Boolean(token),
  });

  const permissionCodes = useQuery({
    queryKey: ["admin-permissions"],
    queryFn: () => adminApi.permissions(token!),
    enabled: canRead && Boolean(token),
    staleTime: 5 * 60_000,
  });

  const companies = useQuery({
    queryKey: ["admin-org", "companies", "lookup"],
    queryFn: () => adminApi.organizations(token!, "companies", { pageSize: 100, active: true }),
    enabled: canRead && Boolean(token),
    staleTime: 60_000,
  });

  const companyOptions = useMemo(() => (companies.data?.data ?? []).map(item => ({
    value: item.id, label: item.name,
  })), [companies.data]);

  const companyNames = useMemo(() => new Map(
    (companies.data?.data ?? []).map(item => [item.id, item.name])), [companies.data]);

  const filtered = useMemo(() => {
    const term = search.trim().toLowerCase();
    return (roles.data ?? []).filter(role =>
      !term || role.name.toLowerCase().includes(term));
  }, [roles.data, search]);

  const visiblePermissions = useMemo(() => (permissionCodes.data ?? [])
    .filter(permission => permission.scope_kind === scopeKind), [permissionCodes.data, scopeKind]);

  const groupedPermissions = useMemo(() => {
    const groups = new Map<string, PermissionCode[]>();
    for (const permission of visiblePermissions) {
      const module = permission.code.split(".")[0];
      const list = groups.get(module) ?? [];
      list.push(permission);
      groups.set(module, list);
    }
    return [...groups.entries()].sort((a, b) =>
      moduleName(a[0]).localeCompare(moduleName(b[0]), "pt-BR"));
  }, [visiblePermissions]);

  // Trocar o escopo mantém o que foi marcado; só vale ao salvar o que existe no escopo atual.
  const selectedInScope = useMemo(() => {
    const valid = new Set(visiblePermissions.map(permission => permission.code));
    return selected.filter(code => valid.has(code));
  }, [selected, visiblePermissions]);

  const total = filtered.length;
  const pageCount = Math.max(1, Math.ceil(total / 25));
  const rows = filtered.slice((page - 1) * 25, page * 25);

  function openCreate() {
    setEditing(null); setName(""); setScopeKind("establishment"); setCompanyId("");
    setActive(true); setSelected([]); setFormError(""); setFormOpen(true);
  }

  function openEdit(role: RoleRow) {
    if (role.protected) return;
    setEditing(role); setName(role.name); setScopeKind(role.scope_kind);
    setCompanyId(role.company_id ?? ""); setActive(role.active);
    setSelected(role.permissions); setFormError(""); setFormOpen(true);
  }

  function toggle(code: string) {
    setSelected(current => current.includes(code)
      ? current.filter(item => item !== code) : [...current, code]);
  }

  async function save() {
    if (!name.trim()) { setFormError("Informe o nome do perfil."); return; }
    if (!editing && scopeKind === "company" && !companyId) {
      setFormError("Escolha a empresa do perfil."); return;
    }
    if (selectedInScope.length === 0) { setFormError("Selecione ao menos uma permissão."); return; }
    setBusy(true); setFormError("");
    try {
      if (editing) {
        await adminApi.updateRole(token!, editing.id, { name, active, permissions: selectedInScope },
          Number(editing.version ?? 1));
        setNotice("Perfil atualizado.");
      } else {
        await adminApi.createRole(token!, {
          name, scopeKind,
          companyId: scopeKind === "company" ? companyId : undefined,
          permissions: selectedInScope,
        });
        setNotice("Perfil criado.");
      }
      setFormOpen(false);
      await queryClient.invalidateQueries({ queryKey: ["admin-roles"] });
    } catch (failure) {
      setFormError(failure instanceof ApiError ? failure.message : "Não foi possível salvar.");
    } finally { setBusy(false); }
  }

  if (!canRead) {
    return <ErrorState message="Seu perfil não pode administrar perfis e permissões." />;
  }

  const columns: Column<RoleRow>[] = [
    { key: "name", header: "Perfil", render: role =>
      <Box component="span" sx={{ fontWeight: 600 }}>{role.name}</Box> },
    { key: "scope", header: "Escopo", width: 160, render: role =>
      <Stack direction="row" spacing={1} alignItems="center">
        <StatusBadge label={scopeLabels[role.scope_kind] ?? role.scope_kind} tone="info" />
        {role.protected && <Typography sx={{ fontSize: 12, color: "text.secondary" }}>
          Protegido</Typography>}
      </Stack> },
    { key: "company", header: "Empresa", render: role =>
      role.company_id ? companyNames.get(role.company_id) ?? role.company_id : "—" },
    { key: "permissions", header: "Permissões", width: 130, render: role =>
      `${role.permissions.length} ${role.permissions.length === 1 ? "permissão" : "permissões"}` },
    { key: "active", header: "Situação", width: 120, render: role =>
      <StatusBadge label={role.active ? "Ativo" : "Inativo"}
        tone={role.active ? "success" : "neutral"} /> },
  ];

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Perfis e permissões" description="Conjuntos de permissões aplicados aos
      usuários; o vínculo por filial limita o alcance do perfil." actions={<PermissionGuard
        permissions={permissions} required="roles.write">
        <Button variant="contained" startIcon={<AddRounded />} onClick={openCreate}>
          Novo perfil
        </Button>
      </PermissionGuard>} />

    {notice && <Alert severity="info" onClose={() => setNotice("")} sx={{ mb: 2 }}>
      {notice}</Alert>}

    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 1.5, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <DataGrid columns={columns} rows={rows} getKey={role => role.id}
        search={{ value: search, onChange: value => { setSearch(value); setPage(1); },
          placeholder: "Buscar perfil…" }}
        rowActions={role => role.protected
          ? null
          : <PermissionGuard permissions={permissions} required="roles.write">
            <RowAction label="Editar" icon={<EditRounded />}
              onClick={() => openEdit(role)} />
          </PermissionGuard>}
        loading={roles.isLoading || permissionCodes.isLoading}
        error={roles.error instanceof Error ? roles.error.message
          : permissionCodes.error instanceof Error ? permissionCodes.error.message : null}
        onRetry={() => { void roles.refetch(); void permissionCodes.refetch(); }}
        emptyTitle="Nenhum perfil"
        emptyDescription="Crie um perfil e selecione as permissões que ele concede."
        footer={<Stack direction="row" justifyContent="space-between" alignItems="center">
          <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
            {total} {total === 1 ? "perfil" : "perfis"}
          </Typography>
          <Pagination size="small" count={pageCount} page={page}
            onChange={(_, value) => setPage(value)} />
        </Stack>} />
    </Box>

    <EntityModal open={formOpen} title={editing ? "Editar perfil" : "Novo perfil"}
      description="As permissões disponíveis dependem do escopo; o servidor recusa combinações
        incompatíveis." busy={busy} error={formError} maxWidth="md"
      onClose={() => setFormOpen(false)} onSubmit={() => void save()}>
      <FormField label="Nome" value={name} onChange={value => { setName(value); setFormError(""); }} required maxLength={80}
        autoFocus />
      {!editing && <SelectField label="Escopo" value={scopeKind} required
        onChange={value => { setScopeKind(value); if (value !== "company") setCompanyId(""); }}
        options={[
          { value: "installation", label: "Instalação (todas as empresas)" },
          { value: "company", label: "Empresa" },
          { value: "establishment", label: "Filial" },
        ]} helperText="O escopo não pode ser alterado depois; crie outro perfil se precisar." />}
      {!editing && scopeKind === "company" && <SelectField label="Empresa" value={companyId}
        onChange={setCompanyId} options={companyOptions} required />}
      {editing && !editing.protected && <BooleanField label="Perfil ativo" value={active}
        onChange={setActive} helperText="Um perfil inativo deixa de conceder as permissões." />}
      <Box sx={{ mt: 1 }}>
        <Typography sx={{ fontWeight: 600, fontSize: 14.5, mb: 1 }}>
          Permissões ({selectedInScope.length} {selectedInScope.length === 1 ? "selecionada" : "selecionadas"})
        </Typography>
        <Stack spacing={1.5} sx={{ maxHeight: 320, overflowY: "auto", pr: 1 }}>
          {groupedPermissions.map(([module, list]) => <Box key={module}>
            <Typography sx={{ fontSize: 12.5, fontWeight: 700, letterSpacing: "0.04em",
              textTransform: "uppercase", color: "text.secondary", mb: 0.5 }}>
              {moduleName(module)}
            </Typography>
            <Box sx={{ display: "flex", flexWrap: "wrap", columnGap: 1.5 }}>
              {list.map(permission => <FormControlLabel key={permission.code}
                sx={{ mr: 0 }}
                control={<Checkbox size="small" checked={selectedInScope.includes(permission.code)}
                  onChange={() => toggle(permission.code)} />}
                label={permissionLabel(permission.code)} />)}
            </Box>
          </Box>)}
          {groupedPermissions.length === 0 &&
            <Typography sx={{ fontSize: 13.5, color: "text.secondary" }}>
              Nenhuma permissão disponível para este escopo.
            </Typography>}
        </Stack>
      </Box>
    </EntityModal>
  </Box>;
}

function moduleName(module: string): string {
  return moduleLabels[module] ?? humanize(module);
}

function permissionLabel(code: string): string {
  const action = code.split(".")[1];
  return actionLabels[action] ?? (action ? humanize(action) : code);
}

function humanize(text: string): string {
  const spaced = text.replace(/_/g, " ");
  return spaced.charAt(0).toUpperCase() + spaced.slice(1);
}
