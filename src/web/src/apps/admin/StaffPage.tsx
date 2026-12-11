import { useMemo, useState } from "react";
import { Alert, Box, MenuItem, TextField, Typography } from "@mui/material";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { ApiError } from "../../shared/api/client";
import type { ResourceRow } from "../../shared/api/admin";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import { ErrorState, PageHeader } from "../../shared/components/admin/primitives";
import { useOperationsAuth } from "../operations/AuthContext";

const NONE = "";

/** Função de cada pessoa da equipe (uma por usuário). O perfil continua definindo as permissões. */
export function StaffPage() {
  const auth = useOperationsAuth();
  const queryClient = useQueryClient();
  const token = auth.token!;
  const companyId = auth.selected?.company.id ?? "";
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("staff_roles.read");
  const canWrite = permissions.includes("staff_roles.write");
  const [notice, setNotice] = useState("");
  const [error, setError] = useState("");
  const [busyUser, setBusyUser] = useState("");
  const [search, setSearch] = useState("");

  const users = useQuery({
    queryKey: ["staff", "users"],
    queryFn: () => adminApi.users(token, { pageSize: 100, active: true }),
    enabled: canRead,
  });
  const roles = useQuery({
    queryKey: ["staff", "roles", companyId],
    queryFn: () => adminApi.lookup(token, "company", companyId, "staff-roles"),
    enabled: canRead && companyId !== "",
  });
  const assignments = useQuery({
    queryKey: ["staff", "assignments", companyId],
    queryFn: () => adminApi.lookup(token, "company", companyId, "staff-assignments"),
    enabled: canRead && companyId !== "",
  });

  const assignmentByUser = useMemo(() => new Map(
    (assignments.data ?? []).map(item => [String(item.user_id), item])), [assignments.data]);
  const rows = useMemo(() => {
    const term = search.trim().toLowerCase();
    return (users.data?.data ?? []).filter(user => !term
      || user.display_name.toLowerCase().includes(term) || user.login.toLowerCase().includes(term));
  }, [users.data, search]);

  async function change(userId: string, roleId: string) {
    setBusyUser(userId); setError(""); setNotice("");
    try {
      const current: ResourceRow | undefined = assignmentByUser.get(userId);
      if (!roleId) {
        if (current) await adminApi.remove(token, "company", companyId, "staff-assignments",
          current.id, Number(current.version ?? 1));
      } else if (current) {
        await adminApi.update(token, "company", companyId, "staff-assignments", current.id,
          { user_id: userId, staff_role_id: roleId, active: true }, Number(current.version ?? 1));
      } else {
        await adminApi.create(token, "company", companyId, "staff-assignments",
          { user_id: userId, staff_role_id: roleId });
      }
      await queryClient.invalidateQueries({ queryKey: ["staff", "assignments"] });
      setNotice("Função atualizada.");
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : "Não foi possível salvar.");
    } finally { setBusyUser(""); }
  }

  if (!canRead) return <ErrorState message="Seu perfil não pode consultar as funções da equipe." />;

  const columns: Column<(typeof rows)[number]>[] = [
    { key: "name", header: "Pessoa", render: user =>
      <Box component="span" sx={{ fontWeight: 600 }}>{user.display_name}</Box> },
    { key: "login", header: "Login", width: 180, render: user => user.login },
    { key: "role", header: "Função", width: 260, render: user =>
      <TextField select size="small" fullWidth value={String(assignmentByUser.get(user.id)?.staff_role_id ?? NONE)}
        disabled={!canWrite || busyUser === user.id}
        onChange={event => void change(user.id, event.target.value)}>
        <MenuItem value={NONE}><em>Sem função</em></MenuItem>
        {(roles.data ?? []).map(role => <MenuItem key={role.id} value={role.id}>
          {String(role.name)}</MenuItem>)}
      </TextField> },
  ];

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Equipe" description="Defina a função de cada pessoa (garçom, caixa, cozinha…). A função
      aparece nos relatórios e define a comissão; o que a pessoa pode fazer continua no perfil." />
    {notice && <Alert severity="success" onClose={() => setNotice("")} sx={{ mb: 2 }}>{notice}</Alert>}
    {error && <Alert severity="error" onClose={() => setError("")} sx={{ mb: 2 }}>{error}</Alert>}
    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 1.5, backgroundColor: "background.paper", overflow: "hidden" }}>
      <DataGrid columns={columns} rows={rows} getKey={user => user.id}
        search={{ value: search, onChange: setSearch, placeholder: "Buscar pessoa…" }}
        loading={users.isLoading || roles.isLoading || assignments.isLoading}
        error={users.error instanceof Error ? users.error.message : null}
        onRetry={() => { void users.refetch(); void roles.refetch(); void assignments.refetch(); }}
        emptyTitle="Nenhuma pessoa" emptyDescription="Cadastre usuários em Pessoas → Usuários."
        footer={<Typography sx={{ fontSize: 13, color: "text.secondary" }}>
          {rows.length} {rows.length === 1 ? "pessoa" : "pessoas"}</Typography>} />
    </Box>
  </Box>;
}
