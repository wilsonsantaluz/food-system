import { useMemo, useState } from "react";
import {
  Alert, Box, Button, Dialog, DialogActions, DialogContent, DialogTitle,
  List, ListItem, ListItemText, Pagination, Stack, Typography,
} from "@mui/material";
import AddRounded from "@mui/icons-material/AddRounded";
import EditRounded from "@mui/icons-material/EditRounded";
import LockResetRounded from "@mui/icons-material/LockResetRounded";
import ManageAccountsRounded from "@mui/icons-material/ManageAccountsRounded";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { ApiError } from "../../shared/api/client";
import type { RoleBinding, RoleRow, UserRow } from "../../shared/api/admin";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import {
  BooleanField, ConfirmDialog, EntityModal, FormField, SelectField,
} from "../../shared/components/admin/forms";
import {
  ContextMenu, ErrorState, PageHeader, PermissionGuard, RowAction, StatusBadge,
} from "../../shared/components/admin/primitives";
import { useOperationsAuth } from "../operations/AuthContext";

const pageSize = 25;

export function UsersPage() {
  const auth = useOperationsAuth();
  const queryClient = useQueryClient();
  const token = auth.token;
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("users.read");

  const [search, setSearch] = useState("");
  const [page, setPage] = useState(1);
  const [notice, setNotice] = useState("");
  const [formError, setFormError] = useState("");
  const [busy, setBusy] = useState(false);

  const [editing, setEditing] = useState<UserRow | null>(null);
  const [formOpen, setFormOpen] = useState(false);
  const [login, setLogin] = useState("");
  const [displayName, setDisplayName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [active, setActive] = useState(true);

  const [removing, setRemoving] = useState<UserRow | null>(null);
  const [resetFor, setResetFor] = useState<UserRow | null>(null);
  const [newPassword, setNewPassword] = useState("");
  const [resetError, setResetError] = useState("");

  const [pinFor, setPinFor] = useState<UserRow | null>(null);
  const [pinValue, setPinValue] = useState("");
  const [generatedPin, setGeneratedPin] = useState("");
  const [pinError, setPinError] = useState("");

  const [bindingsFor, setBindingsFor] = useState<UserRow | null>(null);
  const [roleId, setRoleId] = useState("");
  const [establishmentId, setEstablishmentId] = useState("");
  const [bindingError, setBindingError] = useState("");

  const users = useQuery({
    queryKey: ["admin-users", page, search],
    queryFn: () => adminApi.users(token!, { page, pageSize, search, active: "all" }),
    enabled: canRead && Boolean(token),
  });

  const roles = useQuery({
    queryKey: ["admin-roles", "lookup"],
    queryFn: () => adminApi.roles(token!),
    enabled: canRead && Boolean(token),
    staleTime: 60_000,
  });

  const establishments = useQuery({
    queryKey: ["admin-org", "establishments", "lookup"],
    queryFn: () => adminApi.organizations(token!, "establishments", { pageSize: 100, active: true }),
    enabled: canRead && Boolean(token),
    staleTime: 60_000,
  });

  const bindings = useQuery({
    queryKey: ["admin-bindings", bindingsFor?.id],
    queryFn: () => adminApi.userBindings(token!, bindingsFor!.id),
    enabled: bindingsFor !== null && Boolean(token),
  });

  const roleOptions = useMemo(() => (roles.data ?? [])
    .filter(role => role.active)
    .map(role => ({ value: role.id, label: `${role.name} · ${scopeLabel(role.scope_kind)}` })),
  [roles.data]);

  const establishmentOptions = useMemo(() => (establishments.data?.data ?? [])
    .map(item => ({ value: item.id, label: item.name })), [establishments.data]);

  const selectedRole: RoleRow | undefined = (roles.data ?? []).find(role => role.id === roleId);

  function invalidate() {
    void queryClient.invalidateQueries({ queryKey: ["admin-users"] });
    void queryClient.invalidateQueries({ queryKey: ["admin-bindings"] });
  }

  function openCreate() {
    setEditing(null); setLogin(""); setDisplayName(""); setEmail(""); setPassword("");
    setActive(true); setFormError(""); setFormOpen(true);
  }

  function openEdit(user: UserRow) {
    setEditing(user); setLogin(user.login); setDisplayName(user.display_name);
    setEmail(user.email ?? ""); setPassword(""); setActive(user.active);
    setFormError(""); setFormOpen(true);
  }

  async function save() {
    if (!editing && !login.trim()) { setFormError("Informe o login."); return; }
    if (!displayName.trim()) { setFormError("Informe o nome exibido."); return; }
    if (!editing && password.length < 8) {
      setFormError("A senha inicial precisa de pelo menos 8 caracteres."); return;
    }
    setBusy(true); setFormError("");
    try {
      if (editing) {
        await adminApi.updateUser(token!, editing.id, { displayName, active },
          Number(editing.version ?? 1));
        setNotice("Usuário atualizado.");
      } else if (email.trim()) {
        await adminApi.inviteUser(token!, { login, displayName, email });
        setNotice("Convite enviado por e-mail e usuário criado.");
      } else {
        await adminApi.createUser(token!, { login, displayName, password });
        setNotice("Usuário criado.");
      }
      setFormOpen(false);
      invalidate();
    } catch (failure) {
      setFormError(failure instanceof ApiError ? failure.message : "Não foi possível salvar.");
    } finally { setBusy(false); }
  }

  async function confirmRemove() {
    if (!removing) return;
    setBusy(true); setFormError("");
    try {
      await adminApi.removeUser(token!, removing.id);
      setRemoving(null);
      setNotice(`Usuário ${removing.login} removido.`);
      invalidate();
    } catch (failure) {
      setFormError(failure instanceof ApiError ? failure.message : "Não foi possível remover.");
    } finally { setBusy(false); }
  }

  async function confirmReset() {
    if (!resetFor) return;
    if (newPassword.length < 8) { setResetError("Use pelo menos 8 caracteres."); return; }
    setBusy(true); setResetError("");
    try {
      await adminApi.resetUserPassword(token!, resetFor.id, newPassword);
      setResetFor(null); setNewPassword("");
      setNotice(`Senha de ${resetFor.login} redefinida.`);
    } catch (failure) {
      setResetError(failure instanceof ApiError ? failure.message : "Não foi possível redefinir.");
    } finally { setBusy(false); }
  }

  function openPin(user: UserRow) {
    setPinFor(user); setPinValue(""); setGeneratedPin(""); setPinError("");
  }

  async function generatePin() {
    if (!pinFor) return;
    setBusy(true); setPinError(""); setGeneratedPin("");
    try {
      const result = await adminApi.generateUserPin(token!, pinFor.id);
      setGeneratedPin(result.pin);
      invalidate();
    } catch (failure) {
      setPinError(failure instanceof ApiError ? failure.message : "Não foi possível gerar o PIN.");
    } finally { setBusy(false); }
  }

  async function savePin() {
    if (!pinFor) return;
    if (!/^\d{4,6}$/.test(pinValue)) { setPinError("O PIN tem de 4 a 6 dígitos."); return; }
    setBusy(true); setPinError("");
    try {
      await adminApi.setUserPin(token!, pinFor.id, pinValue);
      setNotice("PIN de atendimento definido.");
      setPinFor(null);
      invalidate();
    } catch (failure) {
      setPinError(failure instanceof ApiError ? failure.message : "Não foi possível salvar o PIN.");
    } finally { setBusy(false); }
  }

  async function clearPin() {
    if (!pinFor) return;
    setBusy(true); setPinError("");
    try {
      await adminApi.clearUserPin(token!, pinFor.id);
      setNotice("PIN de atendimento removido.");
      setPinFor(null);
      invalidate();
    } catch (failure) {
      setPinError(failure instanceof ApiError ? failure.message : "Não foi possível remover o PIN.");
    } finally { setBusy(false); }
  }

  function openBindings(user: UserRow) {
    setBindingsFor(user); setRoleId(""); setEstablishmentId(""); setBindingError("");
  }

  async function addBinding() {
    if (!bindingsFor) return;
    if (!roleId) { setBindingError("Escolha o perfil."); return; }
    if (selectedRole?.scope_kind === "establishment" && !establishmentId) {
      setBindingError("Escolha a filial do vínculo."); return;
    }
    setBusy(true); setBindingError("");
    try {
      await adminApi.createBinding(token!, {
        userId: bindingsFor.id, roleId,
        establishmentId: selectedRole?.scope_kind === "establishment" ? establishmentId : undefined,
      });
      setRoleId(""); setEstablishmentId("");
      await queryClient.invalidateQueries({ queryKey: ["admin-bindings", bindingsFor.id] });
    } catch (failure) {
      setBindingError(failure instanceof ApiError ? failure.message : "Não foi possível vincular.");
    } finally { setBusy(false); }
  }

  async function removeBinding(binding: RoleBinding) {
    setBusy(true); setBindingError("");
    try {
      await adminApi.removeBinding(token!, binding.id);
      await queryClient.invalidateQueries({ queryKey: ["admin-bindings", binding.user_id] });
    } catch (failure) {
      setBindingError(failure instanceof ApiError ? failure.message : "Não foi possível desvincular.");
    } finally { setBusy(false); }
  }

  if (!canRead) {
    return <ErrorState message="Seu perfil não pode administrar usuários." />;
  }

  const rows = users.data?.data ?? [];
  const total = users.data?.meta.total ?? 0;
  const pageCount = Math.max(1, Math.ceil(total / pageSize));

  const columns: Column<UserRow>[] = [
    { key: "display_name", header: "Nome", render: row =>
      <Box component="span" sx={{ fontWeight: 600 }}>{row.display_name}</Box> },
    { key: "login", header: "Login", render: row => row.login },
    { key: "email", header: "E-mail", render: row => row.email || "—" },
    { key: "pin", header: "PIN", width: 90, render: row => row.has_pin
      ? <StatusBadge label="Definido" tone="info" />
      : <Typography sx={{ fontSize: 13, color: "text.secondary" }}>—</Typography> },
    { key: "active", header: "Situação", width: 120, render: row =>
      <StatusBadge label={row.active ? "Ativo" : "Inativo"}
        tone={row.active ? "success" : "neutral"} /> },
  ];

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Usuários" description="Pessoas com acesso ao sistema, seus perfis e o PIN
      de atendimento usado no tablet." actions={<PermissionGuard permissions={permissions}
        required="users.write">
        <Button variant="contained" startIcon={<AddRounded />} onClick={openCreate}>
          Novo usuário
        </Button>
      </PermissionGuard>} />

    {notice && <Alert severity="info" onClose={() => setNotice("")} sx={{ mb: 2 }}>
      {notice}</Alert>}

    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 1.5, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <DataGrid columns={columns} rows={rows} getKey={row => row.id}
        search={{ value: search, onChange: value => { setSearch(value); setPage(1); },
          placeholder: "Buscar usuário…" }}
        rowActions={row => <PermissionGuard permissions={permissions} required="users.write">
          <RowAction label="Editar" icon={<EditRounded />} onClick={() => openEdit(row)} />
          <RowAction label="Redefinir senha" icon={<LockResetRounded />} onClick={() => {
            setNewPassword(""); setResetError(""); setResetFor(row);
          }} />
          <RowAction label="Perfis e vínculos" icon={<ManageAccountsRounded />}
            onClick={() => openBindings(row)} />
          <ContextMenu actions={[
            { label: row.has_pin ? "Gerenciar PIN" : "Definir PIN",
              onClick: () => openPin(row) },
            { label: "Remover", tone: "danger", onClick: () => {
              setFormError(""); setRemoving(row);
            } },
          ]} />
        </PermissionGuard>}
        loading={users.isLoading}
        error={users.error instanceof Error ? users.error.message : null}
        onRetry={() => void users.refetch()}
        emptyTitle="Nenhum usuário"
        emptyDescription="Cadastre as pessoas que acessam o sistema."
        footer={<Stack direction="row" justifyContent="space-between" alignItems="center">
          <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
            {total} {total === 1 ? "usuário" : "usuários"}
          </Typography>
          <Pagination size="small" count={pageCount} page={page}
            onChange={(_, value) => setPage(value)} />
        </Stack>} />
    </Box>

    <EntityModal open={formOpen} title={editing ? "Editar usuário" : "Novo usuário"}
      description={editing ? "O login não muda; a senha é alterada pela ação Redefinir senha."
        : "Com e-mail, o usuário recebe um convite para definir a própria senha."}
      busy={busy} error={formError} onClose={() => setFormOpen(false)}
      onSubmit={() => void save()}>
      <FormField label="Login" value={login} onChange={setLogin} required={!editing}
        disabled={Boolean(editing)} maxLength={60} autoFocus={Boolean(editing)} />
      <FormField label="Nome exibido" value={displayName} onChange={setDisplayName} required
        maxLength={120} autoFocus={!editing} />
      {!editing && <FormField label="E-mail" value={email} onChange={setEmail} type="email"
        helperText="Opcional. Sem e-mail, defina a senha inicial abaixo." />}
      {!editing && <FormField label="Senha inicial" value={password} onChange={setPassword}
        type="password" helperText="Mínimo de 8 caracteres. Ignorada quando há e-mail de convite." />}
      {editing && <BooleanField label="Ativo" value={active} onChange={setActive}
        helperText="Um usuário inativo não consegue entrar no sistema." />}
    </EntityModal>

    <ConfirmDialog open={removing !== null} busy={busy} error={formError}
      title="Remover este usuário?" message={<>O acesso de {removing?.display_name} é encerrado
        e os vínculos de perfil são removidos. O histórico de operações é preservado.</>}
      confirmLabel="Remover" onClose={() => setRemoving(null)}
      onConfirm={() => void confirmRemove()} />

    <EntityModal open={resetFor !== null} title="Redefinir senha"
      description={`Defina uma nova senha para ${resetFor?.display_name ?? ""}.`}
      busy={busy} error={resetError} onClose={() => setResetFor(null)}
      onSubmit={() => void confirmReset()} submitLabel="Redefinir">
      <FormField label="Nova senha" value={newPassword} onChange={setNewPassword}
        type="password" required autoFocus helperText="Mínimo de 8 caracteres." />
    </EntityModal>

    <Dialog open={pinFor !== null} onClose={() => setPinFor(null)} maxWidth="xs" fullWidth>
      <DialogTitle>PIN de atendimento</DialogTitle>
      <DialogContent>
        <Typography sx={{ fontSize: 14, color: "text.secondary", mb: 2 }}>
          O PIN identifica {pinFor?.display_name} no tablet ao abrir ou assumir um atendimento.
        </Typography>
        {generatedPin
          ? <Box sx={{ border: 1, borderColor: "primary.main", borderRadius: 1.5, py: 2,
            textAlign: "center", mb: 2 }}>
            <Typography sx={{ fontFamily: "monospace", fontSize: 34, letterSpacing: "0.3em" }}>
              {generatedPin}
            </Typography>
            <Typography sx={{ fontSize: 12.5, color: "text.secondary", mt: 0.5 }}>
              Anote agora: o PIN não pode ser consultado novamente.
            </Typography>
          </Box>
          : <Stack spacing={2}>
            <Button variant="outlined" disabled={busy} onClick={() => void generatePin()}>
              Gerar PIN aleatório
            </Button>
            <Typography sx={{ fontSize: 13, color: "text.secondary", textAlign: "center" }}>
              ou defina manualmente
            </Typography>
            <FormField label="PIN" value={pinValue} onChange={setPinValue} required
              maxLength={6} placeholder="4 a 6 dígitos" error={pinError || undefined} />
            <Stack direction="row" spacing={1}>
              <Button variant="contained" disabled={busy || !pinValue}
                onClick={() => void savePin()}>Salvar PIN</Button>
              {pinFor?.has_pin && <Button color="error" disabled={busy}
                onClick={() => void clearPin()}>Remover PIN</Button>}
            </Stack>
          </Stack>}
      </DialogContent>
      <DialogActions sx={{ px: 3, pb: 2.5 }}>
        <Button onClick={() => setPinFor(null)}>Fechar</Button>
      </DialogActions>
    </Dialog>

    <Dialog open={bindingsFor !== null} onClose={() => setBindingsFor(null)}
      maxWidth="sm" fullWidth>
      <DialogTitle>Perfis de {bindingsFor?.display_name}</DialogTitle>
      <DialogContent>
        <Typography sx={{ fontSize: 13.5, color: "text.secondary", mb: 1.5 }}>
          O perfil define as permissões. Vínculos por filial valem só naquela unidade.
        </Typography>
        <List dense disablePadding sx={{ mb: 2, border: 1, borderColor: "divider", borderRadius: 1.5 }}>
          {(bindings.data ?? []).length === 0
            ? <ListItem><ListItemText primary="Nenhum perfil vinculado"
              slotProps={{ primary: { sx: { fontSize: 14, color: "text.secondary" } } }} /></ListItem>
            : (bindings.data ?? []).map(binding => <ListItem key={binding.id} divider
              secondaryAction={<PermissionGuard permissions={permissions} required="users.write">
                <Button size="small" color="error" disabled={busy}
                  onClick={() => void removeBinding(binding)}>Desvincular</Button>
              </PermissionGuard>}>
              <ListItemText primary={binding.role_name}
                secondary={bindingScope(binding, establishmentOptions)} />
            </ListItem>)}
        </List>
        <Stack spacing={1.5}>
          <SelectField label="Perfil" value={roleId} onChange={setRoleId} options={roleOptions} />
          <SelectField label="Filial" value={establishmentId}
            onChange={setEstablishmentId} options={establishmentOptions}
            disabled={selectedRole?.scope_kind !== "establishment"}
            helperText={selectedRole?.scope_kind === "establishment"
              ? "Obrigatória para perfis de filial." : "Somente perfis de filial usam uma unidade."} />
          {bindingError && <Alert severity="error">{bindingError}</Alert>}
          <Box>
            <Button variant="outlined" disabled={busy} onClick={() => void addBinding()}>
              Vincular perfil
            </Button>
          </Box>
        </Stack>
      </DialogContent>
      <DialogActions sx={{ px: 3, pb: 2.5 }}>
        <Button variant="contained" onClick={() => setBindingsFor(null)}>Concluir</Button>
      </DialogActions>
    </Dialog>
  </Box>;
}

function scopeLabel(scope: string): string {
  if (scope === "installation") return "instalação";
  if (scope === "company") return "empresa";
  if (scope === "establishment") return "filial";
  return scope;
}

function bindingScope(binding: RoleBinding,
  options: Array<{ value: string; label: string }>): string {
  if (binding.establishment_id) {
    return options.find(item => item.value === binding.establishment_id)?.label ?? "Filial";
  }
  if (binding.company_id) return "Empresa";
  return "Instalação";
}
