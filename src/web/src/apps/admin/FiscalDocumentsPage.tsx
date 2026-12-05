import { useState } from "react";
import type { ReactNode } from "react";
import {
  Alert, Box, Button, Dialog, DialogActions, DialogContent, DialogTitle, MenuItem, Stack,
  TextField, Typography,
} from "@mui/material";
import DownloadRounded from "@mui/icons-material/DownloadRounded";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import type { FiscalDocument } from "../../shared/api/admin";
import { formatCents } from "../../shared/api/client";
import { adminApi } from "./adminApi";
import { DataGrid, type Column } from "../../shared/components/admin/DataGrid";
import {
  EmptyState, ErrorState, LoadingState, PageHeader, StatusBadge, type Tone,
} from "../../shared/components/admin/primitives";
import { ConfirmDialog } from "../../shared/components/admin/forms";
import { formatDateTime } from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";

const statuses: Array<{ value: string; label: string; tone: Tone }> = [
  { value: "authorized", label: "Autorizada", tone: "success" },
  { value: "pending", label: "Pendente", tone: "warning" },
  { value: "contingency", label: "Contingência", tone: "warning" },
  { value: "rejected", label: "Rejeitada", tone: "danger" },
  { value: "denied", label: "Denegada", tone: "danger" },
  { value: "open", label: "Aberta", tone: "info" },
  { value: "cancelled", label: "Cancelada", tone: "neutral" },
];

const statusMeta = (status: string) =>
  statuses.find(item => item.value === status) ?? { label: status, tone: "neutral" as Tone };

function statusBadge(status: string) {
  const meta = statusMeta(status);
  return <StatusBadge label={meta.label} tone={meta.tone} />;
}

const environmentLabel = (value: string) =>
  value === "production" ? "Produção" : "Homologação";

const emissionLabel = (value: string) =>
  value === "offline_contingency" ? "Contingência off-line" : "Normal";

const keyColumns: Column<FiscalDocument>[] = [
  { key: "number", header: "Número", width: 140, render: row =>
    <Box component="span" sx={{ fontWeight: 600 }}>#{row.number}/{row.series}</Box> },
  { key: "issued", header: "Emissão", width: 170, render: row => formatDateTime(row.issued_at) },
  { key: "total", header: "Total", align: "right", width: 140, render: row =>
    <Box component="span" sx={{ fontFamily: "monospace", fontWeight: 600 }}>
      {formatCents(row.total_cents)}</Box> },
  { key: "status", header: "Status", width: 150, render: row => statusBadge(row.status) },
  { key: "access", header: "Chave de acesso", render: row =>
    row.access_key
      ? <Box component="span" sx={{ fontFamily: "monospace", fontSize: 12.5 }}
          title={row.access_key}>{row.access_key}</Box>
      : "—" },
];

export function FiscalDocumentsPage() {
  const auth = useOperationsAuth();
  const queryClient = useQueryClient();
  const token = auth.token;
  const establishmentId = auth.establishmentId;
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("fiscal.read");
  const canCancel = permissions.includes("fiscal.cancel");

  const [status, setStatus] = useState("");
  const [limit, setLimit] = useState(50);
  const [selectedId, setSelectedId] = useState<string | null>(null);

  const [xmlBusy, setXmlBusy] = useState(false);
  const [xmlError, setXmlError] = useState("");
  const [cancelOpen, setCancelOpen] = useState(false);
  const [cancelReason, setCancelReason] = useState("");
  const [cancelBusy, setCancelBusy] = useState(false);
  const [cancelError, setCancelError] = useState("");

  const documents = useQuery({
    queryKey: ["admin-fiscal-documents", establishmentId, status, limit],
    queryFn: () => adminApi.fiscalDocuments(token!, establishmentId, {
      status: status || undefined, limit,
    }),
    enabled: canRead && Boolean(token) && Boolean(establishmentId),
  });

  const detail = useQuery({
    queryKey: ["admin-fiscal-document", establishmentId, selectedId],
    queryFn: () => adminApi.fiscalDocument(token!, establishmentId, selectedId!),
    enabled: canRead && Boolean(token) && Boolean(establishmentId) && selectedId !== null,
  });

  const document = detail.data ?? null;

  function closeDetail() {
    setSelectedId(null);
    setXmlError("");
    setCancelError("");
    setCancelReason("");
  }

  async function downloadXml() {
    if (!document) return;
    setXmlBusy(true);
    setXmlError("");
    try {
      const blob = await adminApi.fiscalDocumentXml(token!, establishmentId, document.id);
      const url = URL.createObjectURL(blob);
      const link = window.document.createElement("a");
      link.href = url;
      link.download = `nfc-e-${document.number}-${document.series}.xml`;
      window.document.body.appendChild(link);
      link.click();
      link.remove();
      URL.revokeObjectURL(url);
    } catch (error) {
      setXmlError(error instanceof Error ? error.message : "Falha ao baixar o XML.");
    } finally {
      setXmlBusy(false);
    }
  }

  async function confirmCancel() {
    if (!document) return;
    const reason = cancelReason.trim();
    if (reason.length < 15 || reason.length > 255) {
      setCancelError("A justificativa deve ter entre 15 e 255 caracteres.");
      return;
    }
    setCancelBusy(true);
    setCancelError("");
    try {
      await adminApi.cancelFiscalDocument(token!, establishmentId, document.id, reason);
      await queryClient.invalidateQueries({ queryKey: ["admin-fiscal-documents"] });
      await queryClient.invalidateQueries({ queryKey: ["admin-fiscal-document"] });
      setCancelOpen(false);
      setCancelReason("");
    } catch (error) {
      setCancelError(error instanceof Error ? error.message : "Falha ao cancelar a nota.");
    } finally {
      setCancelBusy(false);
    }
  }

  if (!canRead) {
    return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
      <PageHeader title="Documentos fiscais"
        description="Notas emitidas pela filial, com download do XML e cancelamento." />
      <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2,
        backgroundColor: "background.paper" }}>
        <EmptyState title="Acesso restrito ao módulo fiscal"
          description="Seu perfil não possui a permissão fiscal.read. Peça ao administrador para liberar a consulta de documentos fiscais." />
      </Box>
    </Box>;
  }

  const rows = documents.data ?? [];

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Documentos fiscais"
      description="NFC-e emitidas nesta filial. Baixe o XML autorizado ou cancele notas autorizadas."
      actions={<Stack direction={{ xs: "column", sm: "row" }} spacing={1} useFlexGap>
        <TextField select size="small" label="Status" value={status} sx={{ minWidth: 170 }}
          onChange={event => setStatus(event.target.value)}>
          <MenuItem value="">Todos</MenuItem>
          {statuses.map(item => <MenuItem key={item.value} value={item.value}>
            {item.label}</MenuItem>)}
        </TextField>
        <TextField select size="small" label="Limite" value={limit} sx={{ minWidth: 120 }}
          onChange={event => setLimit(Number(event.target.value))}>
          {[50, 100, 200].map(value => <MenuItem key={value} value={value}>{value}</MenuItem>)}
        </TextField>
      </Stack>} />

    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1,
      borderColor: "divider", borderRadius: 2, backgroundColor: "background.paper",
      overflow: "hidden" }}>
      <DataGrid columns={keyColumns} rows={rows} getKey={row => row.id} minHeight={320}
        loading={documents.isLoading}
        error={documents.error instanceof Error ? documents.error.message : null}
        onRetry={() => void documents.refetch()}
        onRowClick={row => setSelectedId(row.id)}
        emptyTitle="Nenhum documento fiscal"
        emptyDescription={status
          ? "Não há notas com este status. Ajuste o filtro para consultar outro estado."
          : "Nenhuma NFC-e foi emitida nesta filial ainda."}
        footer={<Typography sx={{ fontSize: 13, color: "text.secondary" }}>
          {rows.length} {rows.length === 1 ? "documento" : "documentos"} · limite de {limit}
        </Typography>} />
    </Box>

    <Dialog open={selectedId !== null} onClose={closeDetail} fullWidth maxWidth="md">
      <DialogTitle sx={{ fontFamily: theme => theme.typography.h1.fontFamily,
        fontWeight: 400, fontSize: 24 }}>Documento fiscal</DialogTitle>
      <DialogContent dividers>
        {detail.isLoading ? <LoadingState rows={5} />
          : detail.error ? <ErrorState
            message={detail.error instanceof Error ? detail.error.message : "Falha ao consultar."}
            onRetry={() => void detail.refetch()} />
            : document ? <FiscalDetail document={document} /> : null}
        {xmlError && <Alert severity="error" sx={{ mt: 2 }} role="alert">{xmlError}</Alert>}
      </DialogContent>
      <DialogActions sx={{ px: 3, py: 2, gap: 1 }}>
        <Button onClick={closeDetail} color="inherit">Fechar</Button>
        <Button onClick={() => void downloadXml()} disabled={!document || xmlBusy}
          startIcon={<DownloadRounded />}>{xmlBusy ? "Baixando…" : "Baixar XML"}</Button>
        {canCancel && document?.status === "authorized" &&
          <Button color="error" variant="contained"
            onClick={() => { setCancelError(""); setCancelOpen(true); }}>
            Cancelar NFC-e
          </Button>}
      </DialogActions>
    </Dialog>

    <ConfirmDialog open={cancelOpen} title="Cancelar NFC-e"
      message={`A nota #${document?.number ?? ""}/${document?.series ?? ""} será cancelada na
        SEFAZ e deixará de ter validade fiscal. Informe a justificativa do cancelamento.`}
      confirmLabel="Cancelar nota" tone="danger" busy={cancelBusy} error={cancelError}
      onConfirm={() => void confirmCancel()}
      onClose={() => { if (!cancelBusy) setCancelOpen(false); }}>
      <TextField fullWidth multiline minRows={3} label="Justificativa" value={cancelReason}
        onChange={event => setCancelReason(event.target.value)}
        helperText={`${cancelReason.trim().length}/255 · mínimo de 15 caracteres`}
        error={cancelReason.length > 0 && cancelReason.trim().length < 15} />
    </ConfirmDialog>
  </Box>;
}

function FiscalDetail({ document }: { document: FiscalDocument }) {
  return <Stack spacing={2}>
    <Stack direction="row" spacing={2} alignItems="center" flexWrap="wrap" useFlexGap>
      <Typography sx={{ fontFamily: theme => theme.typography.h1.fontFamily, fontSize: 26 }}>
        #{document.number}/{document.series}
      </Typography>
      {statusBadge(document.status)}
    </Stack>
    <Box sx={{ display: "grid", gridTemplateColumns: { xs: "1fr", sm: "1fr 1fr" }, gap: 1.5 }}>
      <Field label="Pedido" value={document.order_number ? `#${document.order_number}` : "—"} />
      <Field label="Total" value={formatCents(document.total_cents)} />
      <Field label="Modelo" value={document.model} />
      <Field label="Ambiente" value={environmentLabel(document.environment)} />
      <Field label="Emissão" value={formatDateTime(document.issued_at)} />
      <Field label="Autorizada em" value={formatDateTime(document.authorized_at)} />
      <Field label="Tipo de emissão" value={emissionLabel(document.emission_type)} />
      <Field label="Protocolo" value={document.protocol ?? "—"} />
      <Field label="Código / motivo" value={document.status_code !== null
        ? `${document.status_code} · ${document.status_reason ?? "—"}` : "—"} />
      <Field label="Documento do cliente" value={document.customer_document ?? "—"} />
    </Box>
    <Field label="Chave de acesso" value={document.access_key ?? "—"} mono />
    {document.cancel_reason && <Field label="Motivo do cancelamento"
      value={`${document.cancel_reason}${document.cancelled_at
        ? ` · ${formatDateTime(document.cancelled_at)}` : ""}`} />}
    {document.consult_url && <Field label="Consulta pública"
      value={document.consult_url} mono />}
  </Stack>;
}

function Field({ label, value, mono }: { label: string; value: ReactNode; mono?: boolean }) {
  return <Box>
    <Typography sx={{ fontSize: 12, letterSpacing: "0.06em", textTransform: "uppercase",
      color: "text.secondary", fontWeight: 700 }}>{label}</Typography>
    <Typography sx={{ fontSize: 14, fontFamily: mono ? "monospace" : undefined,
      wordBreak: "break-word" }}>{value}</Typography>
  </Box>;
}
