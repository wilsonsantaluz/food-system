import { useEffect, useState } from "react";
import {
  Alert, Box, Button, Dialog, DialogActions, DialogContent, DialogTitle,
  Pagination, Stack, Typography,
} from "@mui/material";
import { alpha } from "@mui/material/styles";
import AddRounded from "@mui/icons-material/AddRounded";
import EditRounded from "@mui/icons-material/EditRounded";
import QrCode2Rounded from "@mui/icons-material/QrCode2Rounded";
import LinkOffRounded from "@mui/icons-material/LinkOffRounded";
import PowerSettingsNewRounded from "@mui/icons-material/PowerSettingsNewRounded";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { ApiError } from "../../shared/api/client";
import type { ResourceRow } from "../../shared/api/admin";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import {
  BooleanField, ConfirmDialog, EntityModal, FormField,
} from "../../shared/components/admin/forms";
import {
  ErrorState, PageHeader, PermissionGuard, RowAction, StatusBadge,
} from "../../shared/components/admin/primitives";
import type { Tone } from "../../shared/components/admin/primitives";
import { formatDateTime } from "../../shared/components/admin/format";
import { terminalPayload } from "./terminalPayload";
import { useOperationsAuth } from "../operations/AuthContext";

type Terminal = ResourceRow & {
  name?: string; nickname?: string | null; kind?: string;
  device_platform?: string | null; device_model?: string | null;
  table_id?: string | null; table_identification?: string | null; room_name?: string | null;
  status?: string; paired_at?: string | null; last_seen_at?: string | null;
  code_expires_at?: string | null;
};

const statusLabels: Record<string, { label: string; tone: Tone }> = {
  active: { label: "Pareado", tone: "success" },
  paired: { label: "Pareado", tone: "success" },
  pending: { label: "Aguardando pareamento", tone: "warning" },
  unpaired: { label: "Não pareado", tone: "neutral" },
  revoked: { label: "Revogado", tone: "danger" },
  inactive: { label: "Inativo", tone: "neutral" },
};

function terminalLabel(terminal: Terminal): string {
  const name = terminal.nickname || terminal.name || "Terminal";
  return terminal.table_identification ? `${name} · Mesa ${terminal.table_identification}` : name;
}

export function TerminalsPage() {
  const auth = useOperationsAuth();
  const queryClient = useQueryClient();
  const token = auth.token;
  const establishmentId = auth.establishmentId;
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("terminals.read");

  const [search, setSearch] = useState("");
  const [page, setPage] = useState(1);
  const [editing, setEditing] = useState<Terminal | null>(null);
  const [formOpen, setFormOpen] = useState(false);
  const [name, setName] = useState("");
  const [active, setActive] = useState(true);
  const [formError, setFormError] = useState("");
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState("");
  const [pairing, setPairing] = useState<{ terminal: Terminal; code: string;
    expiresAt: string } | null>(null);
  const [revoking, setRevoking] = useState<Terminal | null>(null);
  const [confirmError, setConfirmError] = useState("");
  const [selfOpen, setSelfOpen] = useState(false);
  const [settingsNotice, setSettingsNotice] = useState("");

  const terminals = useQuery({
    queryKey: ["admin-terminals", establishmentId, page, search],
    queryFn: () => adminApi.list<Terminal>(token!, "establishment", establishmentId,
      "table-terminals", { page, pageSize: 25, search, active: "all" }),
    enabled: canRead && Boolean(token) && Boolean(establishmentId),
  });

  const settings = useQuery({
    queryKey: ["admin-tablet-settings", establishmentId],
    queryFn: () => adminApi.readTabletSettings(token!, establishmentId),
    enabled: canRead && Boolean(token) && Boolean(establishmentId),
  });

  useEffect(() => {
    if (settings.data) setSelfOpen(settings.data.self_open);
  }, [settings.data]);

  function openCreate() {
    setEditing(null); setName(""); setActive(true);
    setFormError(""); setFormOpen(true);
  }

  function openEdit(terminal: Terminal) {
    setEditing(terminal);
    setName(String(terminal.nickname ?? terminal.name ?? ""));
    setActive(terminal.active !== false);
    setFormError("");
    setFormOpen(true);
  }

  async function save() {
    if (!name.trim()) { setFormError("Informe o nome do terminal."); return; }
    setBusy(true); setFormError("");
    try {
      const payload = terminalPayload(name, active);
      if (editing) {
        await adminApi.update(token!, "establishment", establishmentId, "table-terminals",
          editing.id, payload, Number(editing.version ?? 1));
        setNotice("Terminal atualizado.");
      } else {
        await adminApi.create(token!, "establishment", establishmentId, "table-terminals",
          payload);
        setNotice("Terminal incluído.");
      }
      setFormOpen(false);
      await queryClient.invalidateQueries({ queryKey: ["admin-terminals"] });
    } catch (failure) {
      setFormError(failure instanceof ApiError ? failure.message : "Não foi possível salvar.");
    } finally { setBusy(false); }
  }

  async function toggleActive(terminal: Terminal) {
    setBusy(true);
    try {
      const next = terminal.active === false;
      await adminApi.update(token!, "establishment", establishmentId, "table-terminals",
        terminal.id,
        terminalPayload(String(terminal.nickname ?? terminal.name ?? ""), next),
        Number(terminal.version ?? 1));
      setNotice(next ? "Terminal ativado." : "Terminal inativado.");
      await queryClient.invalidateQueries({ queryKey: ["admin-terminals"] });
    } catch (failure) {
      setNotice(failure instanceof ApiError ? failure.message
        : "Não foi possível alterar a situação do terminal.");
    } finally { setBusy(false); }
  }

  async function generateCode(terminal: Terminal) {
    setBusy(true);
    try {
      const result = await adminApi.pairingCode(token!, establishmentId, terminal.id);
      setPairing({ terminal, code: result.code_display, expiresAt: result.expires_at });
      await queryClient.invalidateQueries({ queryKey: ["admin-terminals"] });
    } catch (failure) {
      setNotice(failure instanceof ApiError ? failure.message
        : "Não foi possível gerar o código de pareamento.");
    } finally { setBusy(false); }
  }

  async function confirmRevoke() {
    if (!revoking) return;
    setBusy(true); setConfirmError("");
    try {
      await adminApi.revokeTerminal(token!, establishmentId, revoking.id);
      setRevoking(null);
      setNotice("Credencial do aparelho revogada. Gere um novo código para parear.");
      await queryClient.invalidateQueries({ queryKey: ["admin-terminals"] });
    } catch (failure) {
      setConfirmError(failure instanceof ApiError ? failure.message : "Não foi possível revogar.");
    } finally { setBusy(false); }
  }

  async function saveSettings(next: boolean) {
    setSelfOpen(next);
    setSettingsNotice("");
    try {
      await adminApi.saveTabletSettings(token!, establishmentId, next);
      setSettingsNotice("Configuração dos tablets atualizada.");
      await queryClient.invalidateQueries({ queryKey: ["admin-tablet-settings", establishmentId] });
    } catch (failure) {
      setSelfOpen(!next);
      setSettingsNotice(failure instanceof ApiError ? failure.message
        : "Não foi possível salvar a configuração.");
    }
  }

  if (!canRead) {
    return <ErrorState message="Seu perfil não tem permissão para administrar terminais." />;
  }

  const rows = terminals.data?.data ?? [];
  const total = terminals.data?.meta.total ?? 0;
  const pageCount = Math.max(1, Math.ceil(total / 25));

  const columns: Column<Terminal>[] = [
    { key: "name", header: "Terminal", render: item =>
      <Box component="span" sx={{ fontWeight: 600 }}>{terminalLabel(item)}</Box> },
    { key: "table", header: "Mesa em uso", minWidth: 130, render: item =>
      item.table_identification ? `Mesa ${item.table_identification}` : "—" },
    { key: "room", header: "Ambiente", minWidth: 130, render: item => item.room_name ?? "—" },
    { key: "device", header: "Aparelho", minWidth: 150, render: item =>
      [item.device_platform, item.device_model].filter(Boolean).join(" · ") || "—" },
    { key: "status", header: "Situação", width: 180, render: item => {
      const info = statusLabels[String(item.status ?? "")] ?? { label: String(item.status ?? "—"),
        tone: "neutral" as Tone };
      return <StatusBadge label={info.label} tone={info.tone} />;
    } },
    { key: "last_seen_at", header: "Último acesso", width: 160,
      render: item => item.last_seen_at ? formatDateTime(item.last_seen_at) : "—" },
  ];

  return <Box sx={{ display: "flex", flexDirection: "column", minHeight: 0, flex: 1 }}>
    <PageHeader title="Terminais" description="Celulares e tablets do salão: pareamento,
      revogação e configuração de autoatendimento." actions={<PermissionGuard
        permissions={permissions} required="terminals.write">
        <Button variant="contained" startIcon={<AddRounded />} onClick={openCreate}>
          Novo terminal
        </Button>
      </PermissionGuard>} />

    {notice && <Alert severity="info" onClose={() => setNotice("")} sx={{ mb: 2 }}>
      {notice}</Alert>}

    <Box sx={{ border: 1, borderColor: "divider", borderRadius: 1.5, mb: 2,
      backgroundColor: "background.paper", px: 2.5, py: 2 }}>
      <Typography sx={{ fontWeight: 600, fontSize: 15, mb: 0.25 }}>
        Abertura de comanda pelo tablet
      </Typography>
      <Typography sx={{ fontSize: 13.5, color: "text.secondary", mb: 1 }}>
        Quando desligado, o atendimento só pode ser iniciado com o PIN do garçom.
      </Typography>
      <BooleanField label={selfOpen ? "Permitido nesta filial" : "Exigir PIN do garçom"}
        value={selfOpen} onChange={next => void saveSettings(next)}
        helperText={settingsNotice || "A alteração vale para todos os terminais da filial."} />
    </Box>

    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 1.5, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <DataGrid columns={columns} rows={rows} getKey={row => row.id}
        loading={terminals.isLoading} serverSide
        search={{ value: search, onChange: value => { setSearch(value); setPage(1); },
          placeholder: "Buscar terminal…" }}
        error={terminals.error instanceof Error ? terminals.error.message : null}
        onRetry={() => void terminals.refetch()}
        emptyTitle="Nenhum terminal cadastrado"
        emptyDescription="Cadastre o celular ou tablet e gere o código de pareamento."
        rowActions={item => <PermissionGuard permissions={permissions}
          required="terminals.write">
          <RowAction label="Editar terminal" icon={<EditRounded />}
            onClick={() => openEdit(item)} />
          <RowAction label={item.active === false ? "Ativar terminal" : "Inativar terminal"}
            icon={<PowerSettingsNewRounded />} onClick={() => void toggleActive(item)} />
          <RowAction label="Gerar código de pareamento" icon={<QrCode2Rounded />}
            onClick={() => void generateCode(item)} disabled={busy} />
          <RowAction label="Revogar pareamento" tone="danger" icon={<LinkOffRounded />}
            onClick={() => { setConfirmError(""); setRevoking(item); }} disabled={!item.paired_at} />
        </PermissionGuard>}
        footer={<Stack direction="row" justifyContent="space-between" alignItems="center">
          <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>
            {total} {total === 1 ? "terminal" : "terminais"}
          </Typography>
          <Pagination size="small" count={pageCount} page={page}
            onChange={(_, value) => setPage(value)} />
        </Stack>} />
    </Box>

    <EntityModal open={formOpen} title={editing ? "Editar terminal" : "Novo terminal"}
      description="Identifique o aparelho. A mesa de atendimento é definida pela sessão do garçom."
      busy={busy} error={formError} onClose={() => setFormOpen(false)}
      onSubmit={() => void save()}>
      <FormField label="Nome" value={name} onChange={setName} required maxLength={80}
        placeholder="Tablet do salão" helperText="Nome exibido na lista e no pareamento." />
      <BooleanField label="Terminal ativo" value={active} onChange={setActive}
        helperText="Um terminal inativo não aceita novos atendimentos." />
    </EntityModal>

    <Dialog open={pairing !== null} onClose={() => setPairing(null)} maxWidth="xs" fullWidth
      PaperProps={{ sx: { maxWidth: 460 } }}>
      <DialogTitle sx={{ fontWeight: 600, fontSize: 17 }}>Código de pareamento</DialogTitle>
      <DialogContent>
        <Typography sx={{ fontSize: 13.5, color: "text.secondary", mb: 2 }}>
          Digite este código no aparelho de {pairing ? terminalLabel(pairing.terminal) : ""}.
          Ele é de uso único e expira em alguns minutos.
        </Typography>
        <Box sx={{ border: 1, borderColor: "primary.main", borderRadius: 1.5, py: 2.25,
          textAlign: "center", backgroundColor: theme => alpha(theme.palette.primary.main, 0.07) }}>
          <Typography sx={{ fontFamily: "monospace", fontSize: 40, letterSpacing: "0.18em",
            color: "primary.main" }}>{pairing?.code}</Typography>
        </Box>
        {pairing && <Typography sx={{ mt: 1.5, fontSize: 12.5, color: "text.secondary" }}>
          Válido até {formatDateTime(pairing.expiresAt)}. Ao fechar, o código não pode ser
          consultado novamente — gere outro se necessário.
        </Typography>}
      </DialogContent>
      <DialogActions sx={{ px: 2.75, pb: 2.25 }}>
        <Button onClick={() => setPairing(null)} variant="contained">Concluir</Button>
      </DialogActions>
    </Dialog>

    <ConfirmDialog open={revoking !== null} busy={busy} error={confirmError}
      title="Revogar este terminal?"
      message={<>O aparelho perde o acesso imediatamente e só volta a funcionar com um novo
        código de pareamento. O histórico de atendimentos é preservado.</>}
      confirmLabel="Revogar" onClose={() => setRevoking(null)}
      onConfirm={() => void confirmRevoke()} />
  </Box>;
}
