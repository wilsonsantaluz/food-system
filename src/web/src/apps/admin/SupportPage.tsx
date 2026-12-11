import { useRef, useState } from "react";
import { Alert, Box, Button, Chip, FormControlLabel, Stack, Switch, TextField, Typography } from "@mui/material";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { ApiError } from "../../shared/api/client";
import type { SupportAttachment, SupportTicket } from "../../shared/api/admin";
import { EmptyState, ErrorState, LoadingState, PageHeader, SectionCard } from "../../shared/components/admin/primitives";
import { useOperationsAuth } from "../operations/AuthContext";
import { adminApi } from "./adminApi";

const MAX_FILE_BYTES = 4 * 1024 * 1024;
const MAX_FILES = 4;
const STATUS: Record<SupportTicket["status"], { label: string; color: "warning" | "info" | "success" }> = {
  open: { label: "Aberto", color: "warning" },
  in_progress: { label: "Em análise", color: "info" },
  resolved: { label: "Resolvido", color: "success" },
};

function supportError(error: unknown): string {
  if (error instanceof ApiError && error.status === 503)
    return "Não foi possível falar com o serviço de suporte agora. Verifique a internet do servidor e tente de novo.";
  return error instanceof Error ? error.message : "Não foi possível concluir.";
}

function readFile(file: File): Promise<SupportAttachment> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onerror = () => reject(new Error(`Não foi possível ler ${file.name}.`));
    reader.onload = () => resolve({ name: file.name, content: String(reader.result).split(",")[1] ?? "" });
    reader.readAsDataURL(file);
  });
}

function formatDate(value: string): string {
  const date = new Date(value);
  return Number.isNaN(date.getTime()) ? value : date.toLocaleString("pt-BR");
}

function NewTicket({ onSent }: { onSent: () => void }) {
  const auth = useOperationsAuth();
  const input = useRef<HTMLInputElement>(null);
  const [title, setTitle] = useState("");
  const [description, setDescription] = useState("");
  const [contact, setContact] = useState("");
  const [includeLogs, setIncludeLogs] = useState(true);
  const [files, setFiles] = useState<SupportAttachment[]>([]);
  const [error, setError] = useState("");

  const send = useMutation({
    mutationFn: () => adminApi.openSupportTicket(auth.token!, {
      title: title.trim(), description: description.trim(), contact: contact.trim(),
      establishment: auth.selected ? `${auth.selected.company.name} - ${auth.selected.unit.name}` : "",
      include_logs: includeLogs, attachments: files,
    }),
    onSuccess: () => { setTitle(""); setDescription(""); setContact(""); setFiles([]); setError(""); onSent(); },
    onError: failure => setError(supportError(failure)),
  });

  async function pick(list: FileList | null) {
    if (!list) return;
    const chosen = [...list];
    if (files.length + chosen.length > MAX_FILES) { setError(`Anexe no máximo ${MAX_FILES} arquivos.`); return; }
    if (chosen.some(file => file.size > MAX_FILE_BYTES)) { setError("Cada arquivo pode ter até 4 MB."); return; }
    try { setFiles([...files, ...await Promise.all(chosen.map(readFile))]); setError(""); }
    catch (failure) { setError(supportError(failure)); }
    if (input.current) input.current.value = "";
  }

  return <SectionCard title="Novo chamado" description="Conte o que você estava fazendo e o que aconteceu.">
    <Stack spacing={2} sx={{ p: 2.5, maxWidth: 760 }}>
      {error && <Alert severity="error" role="alert">{error}</Alert>}
      <TextField label="Assunto" value={title} onChange={event => setTitle(event.target.value)} required
        size="small" inputProps={{ maxLength: 120 }} />
      <TextField label="O que aconteceu" value={description} onChange={event => setDescription(event.target.value)}
        required multiline minRows={4} inputProps={{ maxLength: 4000 }}
        helperText="Se houver mensagem de erro, anexe o print." />
      <TextField label="WhatsApp para contato" value={contact} onChange={event => setContact(event.target.value)}
        size="small" inputProps={{ maxLength: 40 }} />
      <Stack direction="row" spacing={1} alignItems="center" useFlexGap flexWrap="wrap">
        <Button variant="outlined" onClick={() => input.current?.click()} disabled={files.length >= MAX_FILES}>
          Anexar print ou arquivo</Button>
        <input ref={input} type="file" hidden multiple accept="image/*,.pdf,.txt,.log"
          onChange={event => void pick(event.target.files)} />
        {files.map(file => <Chip key={file.name} label={file.name}
          onDelete={() => setFiles(files.filter(item => item !== file))} />)}
      </Stack>
      <FormControlLabel control={<Switch checked={includeLogs} onChange={(_, value) => setIncludeLogs(value)} />}
        label="Enviar os logs do sistema (ajuda a identificar o erro)" />
      <Box>
        <Button variant="contained" disabled={send.isPending || title.trim() === "" || description.trim() === ""}
          onClick={() => send.mutate()}>{send.isPending ? "Enviando…" : "Enviar chamado"}</Button>
      </Box>
    </Stack>
  </SectionCard>;
}

function Ticket({ ticket, onReplied }: { ticket: SupportTicket; onReplied: () => void }) {
  const auth = useOperationsAuth();
  const [open, setOpen] = useState(false);
  const [text, setText] = useState("");
  const [error, setError] = useState("");
  const reply = useMutation({
    mutationFn: () => adminApi.replySupportTicket(auth.token!, ticket.id, text.trim()),
    onSuccess: () => { setText(""); setError(""); onReplied(); },
    onError: failure => setError(supportError(failure)),
  });
  const status = STATUS[ticket.status] ?? STATUS.open;
  return <Box sx={{ border: 1, borderColor: "divider", borderRadius: 1, backgroundColor: "background.paper" }}>
    <Box component="button" type="button" onClick={() => setOpen(!open)} aria-expanded={open}
      sx={{ all: "unset", boxSizing: "border-box", width: "100%", p: 1.5, cursor: "pointer", display: "flex", gap: 1.5,
        alignItems: "center", color: "text.primary" }}>
      <Typography sx={{ fontWeight: 600, flex: 1, minWidth: 0 }}>#{ticket.id} · {ticket.title}</Typography>
      <Typography variant="caption" color="text.secondary">{formatDate(ticket.updated)}</Typography>
      <Chip size="small" label={status.label} color={status.color} />
    </Box>
    {open && <Stack spacing={1.5} sx={{ p: 1.5, pt: 0 }}>
      {ticket.messages.map((message, index) => <Box key={index} sx={{ p: 1.25, borderRadius: 1,
        backgroundColor: message.from_support ? "action.hover" : "transparent",
        border: message.from_support ? 0 : 1, borderColor: "divider" }}>
        <Typography variant="caption" color="text.secondary">
          {message.from_support ? "Suporte" : message.author} · {formatDate(message.created)}</Typography>
        <Typography sx={{ whiteSpace: "pre-wrap", fontSize: 14 }}>{message.body}</Typography>
      </Box>)}
      {error && <Alert severity="error" role="alert">{error}</Alert>}
      <Stack direction="row" spacing={1} alignItems="flex-start">
        <TextField size="small" fullWidth multiline minRows={2} label="Responder" value={text}
          onChange={event => setText(event.target.value)} inputProps={{ maxLength: 4000 }} />
        <Button variant="outlined" disabled={reply.isPending || text.trim() === ""} onClick={() => reply.mutate()}>
          Enviar</Button>
      </Stack>
    </Stack>}
  </Box>;
}

/** Suporte: abrir chamados (com print e logs) e acompanhar as respostas, sem sair do console. */
export function SupportPage() {
  const auth = useOperationsAuth();
  const client = useQueryClient();
  const tickets = useQuery({
    queryKey: ["support-tickets"],
    queryFn: () => adminApi.supportTickets(auth.token!),
    enabled: Boolean(auth.token),
    refetchInterval: 60_000,
    retry: false,
  });
  const refresh = () => void client.invalidateQueries({ queryKey: ["support-tickets"] });
  const list = [...(tickets.data?.tickets ?? [])].sort((a, b) => b.updated.localeCompare(a.updated));
  return <>
    <PageHeader title="Suporte" description="Abra um chamado e acompanhe a resposta por aqui." />
    <Stack spacing={2}>
      <NewTicket onSent={refresh} />
      <SectionCard title="Meus chamados">
        <Stack spacing={1} sx={{ p: 2 }}>
          {tickets.isLoading && <LoadingState />}
          {tickets.isError && <ErrorState message={supportError(tickets.error)} onRetry={refresh} />}
          {tickets.isSuccess && list.length === 0 &&
            <EmptyState title="Nenhum chamado" description="Quando você abrir um chamado, ele aparece aqui." />}
          {list.map(ticket => <Ticket key={ticket.id} ticket={ticket} onReplied={refresh} />)}
        </Stack>
      </SectionCard>
    </Stack>
  </>;
}
