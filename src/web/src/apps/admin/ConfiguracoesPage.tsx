import { useState } from "react";
import type { ReactNode } from "react";
import {
  Alert, Box, Button, Stack, Typography,
} from "@mui/material";
import Grid from "@mui/material/Grid";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import type {
  BackupState, FiscalSettings, PublicPanelSettings, SmtpSettings,
} from "../../shared/api/admin";
import { ApiError } from "../../shared/api/client";
import { adminApi } from "./adminApi";
import {
  BooleanField, EntityModal, FormField, SelectField,
} from "../../shared/components/admin/forms";
import {
  EmptyState, ErrorState, LoadingState, PageHeader, SectionCard, StatusBadge,
} from "../../shared/components/admin/primitives";
import { formatDateTime } from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";

function InfoRow({ label, value }: { label: string; value: ReactNode }) {
  return <Stack direction="row" spacing={2} justifyContent="space-between"
    sx={{ py: 0.85, borderBottom: 1, borderColor: "divider",
      "&:last-of-type": { borderBottom: 0 } }}>
    <Typography sx={{ fontSize: 13.5, color: "text.secondary", flex: "none" }}>{label}</Typography>
    <Typography component="div" sx={{ fontSize: 14, fontWeight: 500, textAlign: "right",
      wordBreak: "break-word" }}>{value}</Typography>
  </Stack>;
}

function InfoBody({ children }: { children: ReactNode }) {
  return <Box sx={{ px: 2.5, py: 1.5 }}>{children}</Box>;
}

function readAllowed(permissions: readonly string[], module: string) {
  return permissions.includes(`${module}.read`) || permissions.includes(`${module}.write`);
}

function NoPermission({ module }: { module: string }) {
  return <Box sx={{ px: 2.5, py: 2 }}>
    <Typography sx={{ fontSize: 13.5, color: "text.secondary" }}>
      Seu perfil não tem permissão para consultar estas configurações ({module}.read).
    </Typography>
  </Box>;
}

// ---------------------------------------------------------------------------
// Fiscal
// ---------------------------------------------------------------------------

type FiscalFormState = {
  legalName: string; tradeName: string; stateRegistration: string;
  municipalRegistration: string; taxRegime: string; zipCode: string; street: string;
  streetNumber: string; complement: string; district: string; city: string;
  cityCode: string; state: string; phone: string;
  environment: "production" | "homologation"; nfceEnabled: boolean;
  nfceSeries: string; nfceNextNumber: string; cscId: string; cscToken: string;
  clearCsc: boolean;
};

const emptyFiscal: FiscalFormState = {
  legalName: "", tradeName: "", stateRegistration: "", municipalRegistration: "",
  taxRegime: "", zipCode: "", street: "", streetNumber: "", complement: "", district: "",
  city: "", cityCode: "", state: "", phone: "", environment: "homologation",
  nfceEnabled: false, nfceSeries: "1", nfceNextNumber: "1", cscId: "", cscToken: "",
  clearCsc: false,
};

function fiscalForm(data: FiscalSettings | undefined): FiscalFormState {
  if (!data) return emptyFiscal;
  return {
    legalName: data.legal_name, tradeName: data.trade_name,
    stateRegistration: data.state_registration,
    municipalRegistration: data.municipal_registration,
    taxRegime: data.tax_regime === null ? "" : String(data.tax_regime),
    zipCode: data.zip_code, street: data.street, streetNumber: data.street_number,
    complement: data.complement, district: data.district, city: data.city,
    cityCode: data.city_code, state: data.state, phone: data.phone,
    environment: data.environment, nfceEnabled: data.nfce_enabled,
    nfceSeries: String(data.nfce_series), nfceNextNumber: String(data.nfce_next_number),
    cscId: data.csc_id, cscToken: "", clearCsc: false,
  };
}

const taxRegimeOptions = [
  { value: "1", label: "Simples Nacional" },
  { value: "2", label: "Simples Nacional — excesso de sublimite" },
  { value: "3", label: "Regime Normal" },
  { value: "4", label: "MEI — Microempreendedor Individual" },
];

function taxRegimeLabel(value: number | null) {
  return taxRegimeOptions.find(option => option.value === String(value))?.label
    ?? "Não informado";
}

function FiscalSection() {
  const auth = useOperationsAuth();
  const client = useQueryClient();
  const permissions = auth.contexts?.permissions ?? [];
  const token = auth.token;
  const establishmentId = auth.establishmentId;
  const canRead = readAllowed(permissions, "fiscal");
  const canWrite = permissions.includes("fiscal.write");

  const query = useQuery({
    queryKey: ["admin-fiscal-settings", establishmentId],
    queryFn: () => adminApi.readFiscalSettings(token!, establishmentId),
    enabled: canRead && Boolean(token) && Boolean(establishmentId),
    retry: false,
  });
  const missing = query.error instanceof ApiError && query.error.status === 404;

  const [open, setOpen] = useState(false);
  const [form, setForm] = useState<FiscalFormState>(emptyFiscal);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");

  const data = query.data;

  function update(patch: Partial<FiscalFormState>) {
    setForm(current => ({ ...current, ...patch }));
  }

  function openEditor() {
    setForm(fiscalForm(data));
    setError("");
    setOpen(true);
  }

  async function save() {
    if (!token) return;
    const series = Number(form.nfceSeries || "1");
    const nextNumber = Number(form.nfceNextNumber || "1");
    if (!Number.isInteger(series) || series < 0 || series > 999) {
      setError("Série da NFC-e deve ficar entre 0 e 999.");
      return;
    }
    if (!Number.isInteger(nextNumber) || nextNumber < 1) {
      setError("Próximo número da NFC-e deve ser maior ou igual a 1.");
      return;
    }
    setSaving(true);
    setError("");
    try {
      await adminApi.saveFiscalSettings(token, establishmentId, {
        legalName: form.legalName, tradeName: form.tradeName,
        stateRegistration: form.stateRegistration,
        municipalRegistration: form.municipalRegistration,
        taxRegime: form.taxRegime === "" ? null : Number(form.taxRegime),
        zipCode: form.zipCode, street: form.street, streetNumber: form.streetNumber,
        complement: form.complement, district: form.district, city: form.city,
        cityCode: form.cityCode, state: form.state, phone: form.phone,
        environment: form.environment, nfceEnabled: form.nfceEnabled,
        nfceSeries: series, nfceNextNumber: nextNumber, cscId: form.cscId,
        // Em branco mantém o token atual; "remover" envia null; texto troca o token.
        cscToken: form.clearCsc ? null
          : form.cscToken.trim() ? form.cscToken.trim() : undefined,
      }, data?.version);
      await client.invalidateQueries({ queryKey: ["admin-fiscal-settings", establishmentId] });
      setOpen(false);
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "Não foi possível salvar.");
    } finally {
      setSaving(false);
    }
  }

  let body: ReactNode;
  if (!canRead) body = <NoPermission module="fiscal" />;
  else if (query.isLoading) body = <LoadingState rows={4} />;
  else if (query.isError && !missing) {
    body = <ErrorState message={query.error instanceof Error ? query.error.message
      : "Não foi possível carregar a configuração fiscal."}
      onRetry={() => void query.refetch()} />;
  } else if (missing || !data) {
    body = <EmptyState title="Configuração fiscal pendente"
      description="Informe os dados da empresa e da NFC-e para emitir documentos fiscais nesta filial." />;
  } else {
    body = <InfoBody>
      <InfoRow label="Razão social" value={data.legal_name || "—"} />
      <InfoRow label="Nome fantasia" value={data.trade_name || "—"} />
      <InfoRow label="Inscrição estadual" value={data.state_registration || "Não informada"} />
      <InfoRow label="Regime tributário" value={taxRegimeLabel(data.tax_regime)} />
      <InfoRow label="Ambiente" value={<StatusBadge label={data.environment === "production"
        ? "Produção" : "Homologação"} tone={data.environment === "production" ? "danger" : "info"} />} />
      <InfoRow label="NFC-e" value={data.nfce_enabled ? "Habilitada" : "Desabilitada"} />
      <InfoRow label="Série / próxima" value={`${data.nfce_series} · ${data.nfce_next_number}`} />
      <InfoRow label="CSC" value={data.csc_configured
        ? <StatusBadge label="Configurado" tone="success" />
        : <StatusBadge label="Não configurado" tone="warning" />} />
      <InfoRow label="Certificado" value={data.certificate
        ? `${data.certificate.document} · válido até ${formatDateTime(data.certificate.expires_at)}`
        : "Não enviado"} />
      <InfoRow label="Cidade / UF" value={data.city ? `${data.city} / ${data.state}` : "—"} />
    </InfoBody>;
  }

  return <SectionCard title="Fiscal e NFC-e"
    description="Dados da empresa emitente e parâmetros de emissão da filial."
    actions={canWrite
      ? <Button size="small" variant="outlined" onClick={openEditor}
          disabled={!canRead || query.isLoading || (query.isError && !missing)}>
          {data ? "Editar" : "Configurar"}
        </Button>
      : undefined}>
    {body}
    <EntityModal open={open} title={data ? "Editar configuração fiscal"
      : "Configurar emissão fiscal"} maxWidth="md"
      description={data ? "O certificado e o CSC são geridos fora deste formulário."
        : "O registro é criado ao salvar."}
      onClose={() => setOpen(false)} onSubmit={() => void save()} busy={saving} error={error}>
      <Grid container spacing={2}>
        <Grid size={{ xs: 12, sm: 8 }}>
          <FormField label="Razão social" value={form.legalName} required
            onChange={value => update({ legalName: value })} maxLength={120} />
        </Grid>
        <Grid size={{ xs: 12, sm: 4 }}>
          <FormField label="Nome fantasia" value={form.tradeName}
            onChange={value => update({ tradeName: value })} maxLength={120} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6 }}>
          <FormField label="Inscrição estadual" value={form.stateRegistration}
            onChange={value => update({ stateRegistration: value })} maxLength={20} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6 }}>
          <FormField label="Inscrição municipal" value={form.municipalRegistration}
            onChange={value => update({ municipalRegistration: value })} maxLength={20} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6 }}>
          <SelectField label="Regime tributário" value={form.taxRegime} required
            options={taxRegimeOptions}
            onChange={value => update({ taxRegime: value })} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6 }}>
          <SelectField label="Ambiente" value={form.environment} required
            options={[{ value: "homologation", label: "Homologação" },
              { value: "production", label: "Produção" }]}
            onChange={value => update({ environment: value as FiscalFormState["environment"] })}
            helperText="Produção emite documentos com validade fiscal." />
        </Grid>
        <Grid size={{ xs: 12, sm: 4 }}>
          <FormField label="CEP" value={form.zipCode}
            onChange={value => update({ zipCode: value })} maxLength={9} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6 }}>
          <FormField label="Logradouro" value={form.street}
            onChange={value => update({ street: value })} maxLength={120} />
        </Grid>
        <Grid size={{ xs: 12, sm: 2 }}>
          <FormField label="Número" value={form.streetNumber}
            onChange={value => update({ streetNumber: value })} maxLength={20} />
        </Grid>
        <Grid size={{ xs: 12, sm: 4 }}>
          <FormField label="Complemento" value={form.complement}
            onChange={value => update({ complement: value })} maxLength={60} />
        </Grid>
        <Grid size={{ xs: 12, sm: 4 }}>
          <FormField label="Bairro" value={form.district}
            onChange={value => update({ district: value })} maxLength={60} />
        </Grid>
        <Grid size={{ xs: 12, sm: 4 }}>
          <FormField label="Cidade" value={form.city}
            onChange={value => update({ city: value })} maxLength={60} />
        </Grid>
        <Grid size={{ xs: 12, sm: 4 }}>
          <FormField label="Código IBGE" value={form.cityCode}
            onChange={value => update({ cityCode: value })} maxLength={7} />
        </Grid>
        <Grid size={{ xs: 12, sm: 4 }}>
          <FormField label="UF" value={form.state}
            onChange={value => update({ state: value })} maxLength={2} />
        </Grid>
        <Grid size={{ xs: 12, sm: 4 }}>
          <FormField label="Telefone" value={form.phone}
            onChange={value => update({ phone: value })} maxLength={20} />
        </Grid>
        <Grid size={{ xs: 12, sm: 4 }}>
          <FormField label="Série NFC-e" value={form.nfceSeries} required type="number"
            onChange={value => update({ nfceSeries: value })} />
        </Grid>
        <Grid size={{ xs: 12, sm: 4 }}>
          <FormField label="Próximo número" value={form.nfceNextNumber} required type="number"
            onChange={value => update({ nfceNextNumber: value })} />
        </Grid>
        <Grid size={{ xs: 12, sm: 4 }}>
          <FormField label="ID do CSC" value={form.cscId}
            onChange={value => update({ cscId: value })} maxLength={40} />
        </Grid>
        <Grid size={{ xs: 12, sm: 8 }}>
          <FormField label="Token CSC" value={form.cscToken} type="password"
            disabled={form.clearCsc}
            placeholder={data?.csc_configured ? "Mantém o token atual" : "Token informado pela SEFAZ"}
            helperText="Deixe em branco para manter o token atual."
            onChange={value => update({ cscToken: value })} maxLength={200} />
        </Grid>
        <Grid size={{ xs: 12 }}>
          <BooleanField label="Habilitar emissão de NFC-e" value={form.nfceEnabled}
            onChange={value => update({ nfceEnabled: value })} />
          {data?.csc_configured && <BooleanField label="Remover o token CSC atual"
            value={form.clearCsc} onChange={value => update({ clearCsc: value,
              cscToken: value ? "" : form.cscToken })}
            helperText="Sem token não é possível transmitir NFC-e." />}
        </Grid>
      </Grid>
    </EntityModal>
  </SectionCard>;
}

// ---------------------------------------------------------------------------
// Tablet
// ---------------------------------------------------------------------------

function TabletSection() {
  const auth = useOperationsAuth();
  const client = useQueryClient();
  const permissions = auth.contexts?.permissions ?? [];
  const token = auth.token;
  const establishmentId = auth.establishmentId;
  const canRead = readAllowed(permissions, "terminals");
  const canWrite = permissions.includes("terminals.write");

  const query = useQuery({
    queryKey: ["admin-tablet-settings", establishmentId],
    queryFn: () => adminApi.readTabletSettings(token!, establishmentId),
    enabled: canRead && Boolean(token) && Boolean(establishmentId),
  });

  const [open, setOpen] = useState(false);
  const [selfOpen, setSelfOpen] = useState(false);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");

  function openEditor() {
    setSelfOpen(query.data?.self_open ?? false);
    setError("");
    setOpen(true);
  }

  async function save() {
    if (!token) return;
    setSaving(true);
    setError("");
    try {
      await adminApi.saveTabletSettings(token, establishmentId, selfOpen);
      await client.invalidateQueries({ queryKey: ["admin-tablet-settings", establishmentId] });
      setOpen(false);
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "Não foi possível salvar.");
    } finally {
      setSaving(false);
    }
  }

  let body: ReactNode;
  if (!canRead) body = <NoPermission module="terminals" />;
  else if (query.isLoading) body = <LoadingState rows={2} />;
  else if (query.isError) {
    body = <ErrorState message={query.error instanceof Error ? query.error.message
      : "Não foi possível carregar a configuração dos tablets."}
      onRetry={() => void query.refetch()} />;
  } else {
    body = <InfoBody>
      <InfoRow label="Abertura pelo tablet"
        value={query.data?.self_open
          ? <StatusBadge label="Permitida" tone="success" />
          : <StatusBadge label="Exige PIN do garçom" tone="neutral" />} />
    </InfoBody>;
  }

  return <SectionCard title="Tablets de atendimento"
    description="Abertura de mesas pelos tablets pareados nesta filial."
    actions={canWrite
      ? <Button size="small" variant="outlined" onClick={openEditor}
          disabled={!canRead || query.isLoading}>Editar</Button>
      : undefined}>
    {body}
    <EntityModal open={open} title="Editar tablets de atendimento"
      onClose={() => setOpen(false)} onSubmit={() => void save()} busy={saving} error={error}>
      <BooleanField label="Permitir abertura de mesas sem PIN" value={selfOpen}
        onChange={setSelfOpen}
        helperText="Desligado, o garçom precisa informar o próprio PIN no tablet." />
    </EntityModal>
  </SectionCard>;
}

// ---------------------------------------------------------------------------
// Cozinha
// ---------------------------------------------------------------------------

function KitchenSection() {
  const auth = useOperationsAuth();
  const client = useQueryClient();
  const permissions = auth.contexts?.permissions ?? [];
  const token = auth.token;
  const establishmentId = auth.establishmentId;
  const canRead = permissions.includes("production.read");
  const canWrite = permissions.includes("production.configure");

  const query = useQuery({
    queryKey: ["admin-kitchen-flow", establishmentId],
    queryFn: () => adminApi.readKitchenFlow(token!, establishmentId),
    enabled: canRead && Boolean(token) && Boolean(establishmentId),
  });

  const [open, setOpen] = useState(false);
  const [enabled, setEnabled] = useState(true);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");

  function openEditor() {
    setEnabled(query.data?.kitchen_flow ?? true);
    setError("");
    setOpen(true);
  }

  async function save() {
    if (!token) return;
    setSaving(true);
    setError("");
    try {
      await adminApi.saveKitchenFlow(token, establishmentId, enabled);
      await client.invalidateQueries({ queryKey: ["admin-kitchen-flow", establishmentId] });
      setOpen(false);
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "Não foi possível salvar.");
    } finally {
      setSaving(false);
    }
  }

  let body: ReactNode;
  if (!canRead) body = <NoPermission module="production" />;
  else if (query.isLoading) body = <LoadingState rows={2} />;
  else if (query.isError) {
    body = <ErrorState message={query.error instanceof Error ? query.error.message
      : "Não foi possível carregar a configuração da cozinha."}
      onRetry={() => void query.refetch()} />;
  } else {
    body = <InfoBody>
      <InfoRow label="Processo de cozinha"
        value={query.data?.kitchen_flow
          ? <StatusBadge label="Ligado (fila e KDS)" tone="success" />
          : <StatusBadge label="Desligado" tone="neutral" />} />
    </InfoBody>;
  }

  return <SectionCard title="Cozinha"
    description="Fila de produção e KDS. Desligado, o pedido segue só com comanda e impressão."
    actions={canWrite
      ? <Button size="small" variant="outlined" onClick={openEditor}
          disabled={!canRead || query.isLoading}>Editar</Button>
      : undefined}>
    {body}
    <EntityModal open={open} title="Editar processo de cozinha"
      onClose={() => setOpen(false)} onSubmit={() => void save()} busy={saving} error={error}>
      <BooleanField label="Usar fila de produção e KDS" value={enabled} onChange={setEnabled}
        helperText="Desligado, os itens enviados não entram na fila nem no acompanhamento de preparo. Vale para os próximos envios." />
    </EntityModal>
  </SectionCard>;
}

// ---------------------------------------------------------------------------
// SMTP
// ---------------------------------------------------------------------------

type SmtpFormState = {
  enabled: boolean; host: string; port: string; security: string; username: string;
  password: string; fromName: string; fromEmail: string; notifyEmail: string;
};

const emptySmtp: SmtpFormState = {
  enabled: false, host: "", port: "587", security: "starttls", username: "",
  password: "", fromName: "", fromEmail: "", notifyEmail: "",
};

function smtpForm(data: SmtpSettings | undefined): SmtpFormState {
  if (!data) return emptySmtp;
  return {
    enabled: data.enabled, host: data.host, port: String(data.port),
    security: data.security, username: data.username, password: "",
    fromName: data.from_name, fromEmail: data.from_email, notifyEmail: data.notify_email,
  };
}

const securityOptions = [
  { value: "starttls", label: "STARTTLS (porta 587)" },
  { value: "tls", label: "TLS direto (porta 465)" },
  { value: "none", label: "Sem criptografia" },
];

function SmtpSection() {
  const auth = useOperationsAuth();
  const client = useQueryClient();
  const permissions = auth.contexts?.permissions ?? [];
  const token = auth.token;
  const establishmentId = auth.establishmentId;
  // Não há permissão de leitura separada: o servidor exige users.write para consultar.
  const canManage = permissions.includes("users.write");

  const query = useQuery({
    queryKey: ["admin-smtp-settings", establishmentId],
    queryFn: () => adminApi.readSmtpSettings(token!, establishmentId),
    enabled: canManage && Boolean(token) && Boolean(establishmentId),
  });

  const [open, setOpen] = useState(false);
  const [form, setForm] = useState<SmtpFormState>(emptySmtp);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");
  const [testEmail, setTestEmail] = useState("");
  const [testing, setTesting] = useState(false);
  const [testResult, setTestResult] = useState<{ ok: boolean; message: string } | null>(null);

  function update(patch: Partial<SmtpFormState>) {
    setForm(current => ({ ...current, ...patch }));
  }

  function openEditor() {
    setForm(smtpForm(query.data));
    setTestEmail(query.data?.notify_email || query.data?.from_email || "");
    setTestResult(null);
    setError("");
    setOpen(true);
  }

  async function save() {
    if (!token) return;
    const port = Number(form.port);
    if (!Number.isInteger(port) || port < 1 || port > 65535) {
      setError("Porta SMTP inválida.");
      return;
    }
    setSaving(true);
    setError("");
    try {
      await adminApi.saveSmtpSettings(token, establishmentId, {
        enabled: form.enabled, host: form.host, port, security: form.security,
        username: form.username, fromName: form.fromName, fromEmail: form.fromEmail,
        notifyEmail: form.notifyEmail,
        password: form.password.trim() ? form.password : undefined,
      });
      await client.invalidateQueries({ queryKey: ["admin-smtp-settings", establishmentId] });
      setOpen(false);
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "Não foi possível salvar.");
    } finally {
      setSaving(false);
    }
  }

  async function sendTest() {
    if (!token || !testEmail.trim()) return;
    setTesting(true);
    setTestResult(null);
    try {
      setTestResult(await adminApi.testSmtpSettings(token, establishmentId, testEmail));
    } catch (cause) {
      setTestResult({ ok: false, message: cause instanceof Error ? cause.message
        : "Falha ao enviar a mensagem de teste." });
    } finally {
      setTesting(false);
    }
  }

  let body: ReactNode;
  if (!canManage) {
    body = <Box sx={{ px: 2.5, py: 2 }}>
      <Typography sx={{ fontSize: 13.5, color: "text.secondary" }}>
        Seu perfil não tem permissão para gerenciar o envio de e-mails (users.write).
      </Typography>
    </Box>;
  } else if (query.isLoading) body = <LoadingState rows={3} />;
  else if (query.isError) {
    body = <ErrorState message={query.error instanceof Error ? query.error.message
      : "Não foi possível carregar a configuração de e-mail."}
      onRetry={() => void query.refetch()} />;
  } else if (!query.data) body = <EmptyState title="Servidor de e-mail não configurado" />;
  else {
    const data = query.data;
    body = <InfoBody>
      <InfoRow label="Situação" value={data.enabled
        ? <StatusBadge label="Ativo" tone="success" />
        : <StatusBadge label="Desativado" tone="neutral" />} />
      <InfoRow label="Servidor" value={data.host ? `${data.host}:${data.port} · ${data.security}` : "—"} />
      <InfoRow label="Remetente" value={data.from_email
        ? `${data.from_name ? `${data.from_name} · ` : ""}${data.from_email}` : "—"} />
      <InfoRow label="Senha" value={data.has_password
        ? <StatusBadge label="Configurada" tone="success" />
        : <StatusBadge label="Não configurada" tone="warning" />} />
      <InfoRow label="Aviso de falha" value={data.notify_email || "—"} />
    </InfoBody>;
  }

  return <SectionCard title="Envio de e-mail (SMTP)"
    description="Servidor usado para convites, avisos e mensagens do sistema."
    actions={canManage
      ? <Button size="small" variant="outlined" onClick={openEditor}
          disabled={query.isLoading}>Editar</Button>
      : undefined}>
    {body}
    <EntityModal open={open} title="Editar servidor de e-mail" maxWidth="md"
      description="A senha nunca é exibida; deixe o campo em branco para manter a atual."
      onClose={() => setOpen(false)} onSubmit={() => void save()} busy={saving} error={error}>
      <BooleanField label="Habilitar envio de e-mails" value={form.enabled}
        onChange={value => update({ enabled: value })} />
      <Grid container spacing={2}>
        <Grid size={{ xs: 12, sm: 8 }}>
          <FormField label="Servidor SMTP" value={form.host} required
            onChange={value => update({ host: value })} maxLength={120} />
        </Grid>
        <Grid size={{ xs: 12, sm: 4 }}>
          <FormField label="Porta" value={form.port} required type="number"
            onChange={value => update({ port: value })} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6 }}>
          <SelectField label="Segurança" value={form.security} required
            options={securityOptions} onChange={value => update({ security: value })} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6 }}>
          <FormField label="Usuário" value={form.username}
            onChange={value => update({ username: value })} maxLength={120} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6 }}>
          <FormField label="Senha" type="password" value={form.password}
            placeholder={query.data?.has_password ? "Mantém a senha atual" : "Senha do servidor"}
            helperText="Preencha apenas para cadastrar ou trocar a senha."
            onChange={value => update({ password: value })} maxLength={200} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6 }}>
          <FormField label="Nome do remetente" value={form.fromName} required
            onChange={value => update({ fromName: value })} maxLength={120} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6 }}>
          <FormField label="E-mail do remetente" type="email" value={form.fromEmail} required
            onChange={value => update({ fromEmail: value })} maxLength={160} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6 }}>
          <FormField label="E-mail para avisos" type="email" value={form.notifyEmail}
            onChange={value => update({ notifyEmail: value })} maxLength={160} />
        </Grid>
      </Grid>
      <Box sx={{ pt: 1, borderTop: 1, borderColor: "divider" }}>
        <Typography sx={{ fontSize: 13, color: "text.secondary", mb: 1 }}>
          O teste usa a configuração já salva; salve antes de enviar.
        </Typography>
        <Stack direction={{ xs: "column", sm: "row" }} spacing={1.5}
          alignItems={{ xs: "stretch", sm: "flex-start" }}>
          <Box sx={{ flex: 1 }}>
            <FormField label="E-mail para teste" type="email" value={testEmail}
              onChange={setTestEmail} />
          </Box>
          <Button variant="outlined" onClick={() => void sendTest()}
            disabled={testing || !testEmail.trim()} sx={{ mt: { sm: 1 } }}>
            {testing ? "Enviando…" : "Enviar teste"}
          </Button>
        </Stack>
        {testResult && <Alert severity={testResult.ok ? "success" : "warning"} sx={{ mt: 1.5 }}>
          {testResult.message}
        </Alert>}
      </Box>
    </EntityModal>
  </SectionCard>;
}

// ---------------------------------------------------------------------------
// Backup
// ---------------------------------------------------------------------------

const weekdayOptions = [
  { value: "1", label: "Segunda-feira" }, { value: "2", label: "Terça-feira" },
  { value: "3", label: "Quarta-feira" }, { value: "4", label: "Quinta-feira" },
  { value: "5", label: "Sexta-feira" }, { value: "6", label: "Sábado" },
  { value: "7", label: "Domingo" },
];

function weekdayLabel(value: number) {
  return weekdayOptions.find(option => option.value === String(value))?.label ?? "—";
}

type BackupFormState = {
  enabled: boolean; frequency: string; time: string; weekday: string; retention: string;
  notifyOnFailure: boolean;
};

function backupForm(state: BackupState | undefined): BackupFormState {
  const settings = state?.settings;
  return {
    enabled: settings?.enabled ?? false, frequency: settings?.frequency ?? "daily",
    time: settings?.time ?? "03:00", weekday: String(settings?.weekday ?? 1),
    retention: String(settings?.retention ?? 30),
    notifyOnFailure: settings?.notify_on_failure ?? false,
  };
}

function BackupSection() {
  const auth = useOperationsAuth();
  const client = useQueryClient();
  const permissions = auth.contexts?.permissions ?? [];
  const token = auth.token;
  const establishmentId = auth.establishmentId;
  const canManage = permissions.includes("users.write");

  const query = useQuery({
    queryKey: ["admin-backup-state", establishmentId],
    queryFn: () => adminApi.readBackupState(token!, establishmentId),
    enabled: canManage && Boolean(token) && Boolean(establishmentId),
  });

  const [open, setOpen] = useState(false);
  const [form, setForm] = useState<BackupFormState>(backupForm(undefined));
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");

  function update(patch: Partial<BackupFormState>) {
    setForm(current => ({ ...current, ...patch }));
  }

  function openEditor() {
    setForm(backupForm(query.data));
    setError("");
    setOpen(true);
  }

  async function save() {
    if (!token || !query.data) return;
    if (!/^\d{2}:\d{2}$/.test(form.time)) {
      setError("Horário inválido; use HH:MM.");
      return;
    }
    const retention = Number(form.retention);
    if (!Number.isInteger(retention) || retention < 1 || retention > 3650) {
      setError("Retenção deve ficar entre 1 e 3650 backups.");
      return;
    }
    setSaving(true);
    setError("");
    try {
      await adminApi.saveBackupSettings(token, establishmentId, {
        enabled: form.enabled,
        // O diretório é definido na instalação e não é editável aqui.
        directory: query.data.settings.directory,
        frequency: form.frequency, time: form.time, weekday: Number(form.weekday),
        retention, notifyOnFailure: form.notifyOnFailure,
      });
      await client.invalidateQueries({ queryKey: ["admin-backup-state", establishmentId] });
      setOpen(false);
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "Não foi possível salvar.");
    } finally {
      setSaving(false);
    }
  }

  let body: ReactNode;
  if (!canManage) {
    body = <Box sx={{ px: 2.5, py: 2 }}>
      <Typography sx={{ fontSize: 13.5, color: "text.secondary" }}>
        Seu perfil não tem permissão para gerenciar backups (users.write).
      </Typography>
    </Box>;
  } else if (query.isLoading) body = <LoadingState rows={3} />;
  else if (query.isError) {
    body = <ErrorState message={query.error instanceof Error ? query.error.message
      : "Não foi possível carregar o estado do backup."}
      onRetry={() => void query.refetch()} />;
  } else if (!query.data) body = <EmptyState title="Backup não configurado" />;
  else {
    const state = query.data;
    const settings = state.settings;
    const last = state.history[0];
    body = <InfoBody>
      <InfoRow label="Situação" value={state.running
        ? <StatusBadge label="Backup em execução" tone="info" />
        : settings.enabled
          ? <StatusBadge label="Agendado" tone="success" />
          : <StatusBadge label="Desativado" tone="neutral" />} />
      <InfoRow label="Diretório" value={<Box component="span" sx={{ fontFamily: "monospace",
        fontSize: 12.5 }}>{settings.directory || state.default_directory}</Box>} />
      <InfoRow label="Agenda" value={settings.frequency === "weekly"
        ? `Semanal · ${weekdayLabel(settings.weekday)} às ${settings.time}`
        : `Diário às ${settings.time}`} />
      <InfoRow label="Retenção" value={`${settings.retention} cópias`} />
      <InfoRow label="Último backup" value={last
        ? `${last.status} · ${formatDateTime(last.started_at)}`
        : "Nenhum backup executado"} />
    </InfoBody>;
  }

  return <SectionCard title="Backup local"
    description="Cópias de segurança do banco da filial e agenda de execução."
    actions={canManage
      ? <Button size="small" variant="outlined" onClick={openEditor}
          disabled={query.isLoading || !query.data}>Editar</Button>
      : undefined}>
    {body}
    <EntityModal open={open} title="Editar backup local"
      onClose={() => setOpen(false)} onSubmit={() => void save()} busy={saving} error={error}>
      <BooleanField label="Executar backup automaticamente" value={form.enabled}
        onChange={value => update({ enabled: value })} />
      <FormField label="Diretório de backup" value={query.data?.settings.directory ?? ""}
        onChange={() => undefined} disabled
        helperText="Definido na instalação; não pode ser alterado pelo console." />
      <Grid container spacing={2}>
        <Grid size={{ xs: 12, sm: 6 }}>
          <SelectField label="Frequência" value={form.frequency} required
            options={[{ value: "daily", label: "Diário" },
              { value: "weekly", label: "Semanal" }]}
            onChange={value => update({ frequency: value })} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6 }}>
          <FormField label="Horário" value={form.time} required placeholder="03:00"
            onChange={value => update({ time: value })} maxLength={5} />
        </Grid>
        {form.frequency === "weekly" && <Grid size={{ xs: 12, sm: 6 }}>
          <SelectField label="Dia da semana" value={form.weekday} required
            options={weekdayOptions} onChange={value => update({ weekday: value })} />
        </Grid>}
        <Grid size={{ xs: 12, sm: 6 }}>
          <FormField label="Retenção (backups)" value={form.retention} required type="number"
            onChange={value => update({ retention: value })} />
        </Grid>
      </Grid>
      <BooleanField label="Avisar por e-mail quando falhar" value={form.notifyOnFailure}
        onChange={value => update({ notifyOnFailure: value })} />
    </EntityModal>
  </SectionCard>;
}

// ---------------------------------------------------------------------------
// Painel público
// ---------------------------------------------------------------------------

type PanelFormState = {
  displayName: string; mode: "pickup" | "tracking"; theme: "light" | "dark";
  showCounter: boolean; showPickup: boolean; showDelivery: boolean;
  refreshSeconds: string; highlightSeconds: string; remainSeconds: string;
  credentialDays: string; trackingAfterHours: string; trackingAbsoluteHours: string;
  audioEnabled: boolean; institutionalMessage: string;
};

const emptyPanel: PanelFormState = {
  displayName: "", mode: "pickup", theme: "dark", showCounter: true, showPickup: true,
  showDelivery: true, refreshSeconds: "4", highlightSeconds: "6", remainSeconds: "30",
  credentialDays: "90", trackingAfterHours: "24", trackingAbsoluteHours: "48",
  audioEnabled: false, institutionalMessage: "",
};

function panelForm(data: PublicPanelSettings | undefined): PanelFormState {
  if (!data) return emptyPanel;
  return {
    displayName: data.display_name, mode: data.mode, theme: data.theme,
    showCounter: data.show_counter, showPickup: data.show_pickup,
    showDelivery: data.show_delivery, refreshSeconds: String(data.refresh_seconds),
    highlightSeconds: String(data.highlight_seconds),
    remainSeconds: String(data.remain_seconds), credentialDays: String(data.credential_days),
    trackingAfterHours: String(data.tracking_after_hours),
    trackingAbsoluteHours: String(data.tracking_absolute_hours),
    audioEnabled: data.audio_enabled, institutionalMessage: data.institutional_message ?? "",
  };
}

function panelChannels(data: PublicPanelSettings) {
  const channels = [
    data.show_counter && "Balcão", data.show_pickup && "Retirada",
    data.show_delivery && "Entrega",
  ].filter(Boolean);
  return channels.length ? channels.join(" · ") : "Nenhum canal visível";
}

function PublicPanelSection() {
  const auth = useOperationsAuth();
  const client = useQueryClient();
  const permissions = auth.contexts?.permissions ?? [];
  const token = auth.token;
  const establishmentId = auth.establishmentId;
  const canRead = readAllowed(permissions, "terminals");
  const canWrite = permissions.includes("terminals.write");

  const query = useQuery({
    queryKey: ["admin-public-panel-settings", establishmentId],
    queryFn: () => adminApi.readPublicPanelSettings(token!, establishmentId),
    enabled: canRead && Boolean(token) && Boolean(establishmentId),
  });

  const [open, setOpen] = useState(false);
  const [form, setForm] = useState<PanelFormState>(emptyPanel);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");

  function update(patch: Partial<PanelFormState>) {
    setForm(current => ({ ...current, ...patch }));
  }

  function openEditor() {
    setForm(panelForm(query.data));
    setError("");
    setOpen(true);
  }

  async function save() {
    if (!token || !query.data) return;
    const numbers = {
      refreshSeconds: Number(form.refreshSeconds), highlightSeconds: Number(form.highlightSeconds),
      remainSeconds: Number(form.remainSeconds), credentialDays: Number(form.credentialDays),
      trackingAfterHours: Number(form.trackingAfterHours),
      trackingAbsoluteHours: Number(form.trackingAbsoluteHours),
    };
    if (Object.values(numbers).some(value => !Number.isInteger(value) || value < 0)) {
      setError("Informe valores inteiros e não negativos nos tempos.");
      return;
    }
    if (numbers.refreshSeconds < 1) {
      setError("A atualização automática deve ser de pelo menos 1 segundo.");
      return;
    }
    setSaving(true);
    setError("");
    try {
      await adminApi.savePublicPanelSettings(token, establishmentId, {
        displayName: form.displayName, mode: form.mode, theme: form.theme,
        showCounter: form.showCounter, showPickup: form.showPickup,
        showDelivery: form.showDelivery, ...numbers,
        audioEnabled: form.audioEnabled, institutionalMessage: form.institutionalMessage,
      }, query.data.version);
      await client.invalidateQueries({
        queryKey: ["admin-public-panel-settings", establishmentId],
      });
      setOpen(false);
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "Não foi possível salvar.");
    } finally {
      setSaving(false);
    }
  }

  let body: ReactNode;
  if (!canRead) body = <NoPermission module="terminals" />;
  else if (query.isLoading) body = <LoadingState rows={4} />;
  else if (query.isError) {
    body = <ErrorState message={query.error instanceof Error ? query.error.message
      : "Não foi possível carregar o painel público."}
      onRetry={() => void query.refetch()} />;
  } else if (!query.data) body = <EmptyState title="Painel público não configurado" />;
  else {
    const data = query.data;
    body = <InfoBody>
      <InfoRow label="Nome exibido" value={data.display_name || "Padrão do sistema"} />
      <InfoRow label="Modo" value={data.mode === "tracking" ? "Acompanhamento" : "Retirada"} />
      <InfoRow label="Tema" value={data.theme === "light" ? "Claro" : "Escuro"} />
      <InfoRow label="Canais" value={panelChannels(data)} />
      <InfoRow label="Atualização" value={`${data.refresh_seconds}s · destaque ${data.highlight_seconds}s`
        + ` · permanência ${data.remain_seconds}s`} />
      <InfoRow label="Áudio" value={data.audio_enabled ? "Habilitado" : "Desabilitado"} />
      {data.institutional_message && <InfoRow label="Mensagem"
        value={data.institutional_message} />}
    </InfoBody>;
  }

  return <SectionCard title="Painel público (TV)"
    description="Chamada de pedidos exibida na televisão da loja e na página pública."
    actions={canWrite
      ? <Button size="small" variant="outlined" onClick={openEditor}
          disabled={!canRead || query.isLoading || !query.data}>Editar</Button>
      : undefined}>
    {body}
    <EntityModal open={open} title="Editar painel público" maxWidth="md"
      onClose={() => setOpen(false)} onSubmit={() => void save()} busy={saving} error={error}>
      <Grid container spacing={2}>
        <Grid size={{ xs: 12, sm: 6 }}>
          <FormField label="Nome exibido" value={form.displayName}
            onChange={value => update({ displayName: value })} maxLength={80} />
        </Grid>
        <Grid size={{ xs: 12, sm: 3 }}>
          <SelectField label="Modo" value={form.mode} required
            options={[{ value: "pickup", label: "Retirada" },
              { value: "tracking", label: "Acompanhamento" }]}
            onChange={value => update({ mode: value as PanelFormState["mode"] })} />
        </Grid>
        <Grid size={{ xs: 12, sm: 3 }}>
          <SelectField label="Tema" value={form.theme} required
            options={[{ value: "dark", label: "Escuro" }, { value: "light", label: "Claro" }]}
            onChange={value => update({ theme: value as PanelFormState["theme"] })} />
        </Grid>
      </Grid>
      <Box>
        <Typography sx={{ fontSize: 13, color: "text.secondary", mb: 0.5 }}>
          Canais visíveis
        </Typography>
        <BooleanField label="Balcão" value={form.showCounter}
          onChange={value => update({ showCounter: value })} />
        <BooleanField label="Retirada" value={form.showPickup}
          onChange={value => update({ showPickup: value })} />
        <BooleanField label="Entrega" value={form.showDelivery}
          onChange={value => update({ showDelivery: value })} />
        <BooleanField label="Anúncio por áudio" value={form.audioEnabled}
          onChange={value => update({ audioEnabled: value })} />
      </Box>
      <Grid container spacing={2}>
        <Grid size={{ xs: 6, sm: 3 }}>
          <FormField label="Atualização (s)" value={form.refreshSeconds} required type="number"
            onChange={value => update({ refreshSeconds: value })} />
        </Grid>
        <Grid size={{ xs: 6, sm: 3 }}>
          <FormField label="Destaque (s)" value={form.highlightSeconds} required type="number"
            onChange={value => update({ highlightSeconds: value })} />
        </Grid>
        <Grid size={{ xs: 6, sm: 3 }}>
          <FormField label="Permanência (s)" value={form.remainSeconds} required type="number"
            onChange={value => update({ remainSeconds: value })} />
        </Grid>
        <Grid size={{ xs: 6, sm: 3 }}>
          <FormField label="Credencial (dias)" value={form.credentialDays} required type="number"
            onChange={value => update({ credentialDays: value })} />
        </Grid>
        <Grid size={{ xs: 6, sm: 3 }}>
          <FormField label="Acompanhar após (h)" value={form.trackingAfterHours} required
            type="number" onChange={value => update({ trackingAfterHours: value })} />
        </Grid>
        <Grid size={{ xs: 6, sm: 3 }}>
          <FormField label="Limite de acompanhamento (h)" value={form.trackingAbsoluteHours}
            required type="number"
            onChange={value => update({ trackingAbsoluteHours: value })} />
        </Grid>
      </Grid>
      <FormField label="Mensagem institucional" value={form.institutionalMessage}
        multiline onChange={value => update({ institutionalMessage: value })} maxLength={240}
        helperText="Exibida na base do painel; deixe em branco para omitir." />
    </EntityModal>
  </SectionCard>;
}

export function ConfiguracoesPage() {
  return <Box>
    <PageHeader title="Configurações"
      description="Parâmetros da filial selecionada. Cada seção respeita as permissões do seu
        perfil; os segredos (senha SMTP e token CSC) nunca são exibidos novamente." />
    <Grid container spacing={2} alignItems="flex-start">
      <Grid size={{ xs: 12, lg: 6 }}><FiscalSection /></Grid>
      <Grid size={{ xs: 12, lg: 6 }}><TabletSection /></Grid>
      <Grid size={{ xs: 12, lg: 6 }}><KitchenSection /></Grid>
      <Grid size={{ xs: 12, lg: 6 }}><SmtpSection /></Grid>
      <Grid size={{ xs: 12, lg: 6 }}><BackupSection /></Grid>
      <Grid size={{ xs: 12 }}><PublicPanelSection /></Grid>
    </Grid>
  </Box>;
}
