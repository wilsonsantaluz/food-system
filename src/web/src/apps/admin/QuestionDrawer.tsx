import { useEffect, useMemo, useState } from "react";
import {
  Alert, Box, Button, Collapse, Divider, Drawer, IconButton, Stack, Typography, useMediaQuery,
} from "@mui/material";
import { useTheme } from "@mui/material/styles";
import AddRounded from "@mui/icons-material/AddRounded";
import CloseRounded from "@mui/icons-material/CloseRounded";
import DeleteOutlineRounded from "@mui/icons-material/DeleteOutlineRounded";
import { useQueryClient } from "@tanstack/react-query";
import { ApiError } from "../../shared/api/client";
import type { ResourceRow } from "../../shared/api/admin";
import {
  BooleanField, ConfirmDialog, CurrencyField, FormField, SelectField,
} from "../../shared/components/admin/forms";
import { useOperationsAuth } from "../operations/AuthContext";
import { adminApi } from "./adminApi";
import { text, useCatalogLookup } from "./catalogData";

type OptionDraft = { key: string; id?: string; description: string; cents: number | null; included: boolean };
type Draft = {
  question: string; required: boolean; minAnswers: string; maxAnswers: string;
  minQuantity: string; maxQuantity: string; pricing: string; options: OptionDraft[];
};

const num = (value: unknown, fallback: number) => (typeof value === "number" ? value : fallback);
let counter = 0;
const nextKey = () => `new-${(counter += 1)}`;

function draftOf(group: ResourceRow | null, items: ResourceRow[]): Draft {
  return {
    question: text(group, "question"),
    required: num(group?.min_answers, 0) >= 1,
    minAnswers: String(num(group?.min_answers, 0)), maxAnswers: String(num(group?.max_answers, 1)),
    minQuantity: String(num(group?.min_quantity, 0)), maxQuantity: String(num(group?.max_quantity, 1)),
    pricing: text(group, "pricing") || "additional",
    options: items.sort((a, b) => num(a.position, 0) - num(b.position, 0)).map(item => ({
      key: item.id, id: item.id, description: text(item, "description"),
      cents: typeof item.additional_cents === "number" ? item.additional_cents : null,
      included: item.included === true,
    })),
  };
}

/**
 * Drawer de edição de uma pergunta (grupo de opções) e das suas opções, sem sair da tela de origem.
 * Usa as rotas `option-groups` e `option-group-items`. Pergunta compartilhada por vários produtos
 * avisa o impacto e oferece gravar uma cópia só para o produto em edição.
 */
export function QuestionDrawer({ groupId, productId, onClose, onSaved }: {
  /** null cria uma pergunta nova. */
  groupId: string | null;
  /** Produto em edição: habilita "Salvar como cópia" quando a pergunta é compartilhada. */
  productId?: string;
  onClose: () => void;
  onSaved: (groupId: string, info: { copied: boolean }) => void;
}) {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const companyId = auth.selected?.company.id ?? "";
  const canWrite = (auth.contexts?.permissions ?? []).includes("catalog.write");
  const client = useQueryClient();
  const narrow = useMediaQuery(useTheme().breakpoints.down("sm"));
  const groups = useCatalogLookup("option-groups");
  const allItems = useCatalogLookup("option-group-items");
  const links = useCatalogLookup("product-option-groups");
  const group = useMemo(() => groups.data?.find(row => row.id === groupId) ?? null, [groups.data, groupId]);
  const items = useMemo(() => (allItems.data ?? []).filter(row => row.option_group_id === groupId),
    [allItems.data, groupId]);
  const ready = groupId === null || (Boolean(groups.data) && Boolean(allItems.data));
  const [draft, setDraft] = useState<Draft | null>(null);
  const [initial, setInitial] = useState("");
  const [advanced, setAdvanced] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [discard, setDiscard] = useState(false);

  useEffect(() => {
    if (!ready || draft) return;
    const next = draftOf(group, [...items]);
    setDraft(next); setInitial(JSON.stringify(next));
  }, [ready, draft, group, items]);

  const sharedBy = new Set((links.data ?? []).filter(link => link.option_group_id === groupId)
    .map(link => String(link.product_id))).size;
  const dirty = draft !== null && JSON.stringify(draft) !== initial;

  function patch(change: Partial<Draft>) { setDraft(current => current && { ...current, ...change }); }
  function patchOption(key: string, change: Partial<OptionDraft>) {
    setDraft(current => current && {
      ...current, options: current.options.map(option => option.key === key ? { ...option, ...change } : option) });
  }
  function close() { if (dirty && !busy) setDiscard(true); else onClose(); }

  function problem(value: Draft): string {
    if (!value.question.trim()) return "Informe a pergunta.";
    const min = Number(value.minAnswers), max = Number(value.maxAnswers);
    if (![min, max].every(Number.isInteger) || min < 0 || max < 1) return "Mínimo e máximo devem ser números inteiros (máximo ao menos 1).";
    if (min > max) return "O mínimo não pode ser maior que o máximo.";
    const named = value.options.filter(option => option.description.trim());
    if (named.length === 0) return "Inclua ao menos uma opção de resposta.";
    if (value.options.some(option => !option.description.trim())) return "Há opção sem descrição.";
    return "";
  }

  async function save(copy: boolean) {
    if (!draft) return;
    const issue = problem(draft);
    if (issue) { setError(issue); return; }
    setBusy(true); setError("");
    const done: string[] = [];
    try {
      const min = draft.required ? Math.max(1, Number(draft.minAnswers)) : Number(draft.minAnswers);
      const body = {
        question: draft.question.trim(), min_answers: min, max_answers: Math.max(Number(draft.maxAnswers), min),
        min_quantity: Number(draft.minQuantity) || 0, max_quantity: Math.max(1, Number(draft.maxQuantity) || 1),
        pricing: draft.pricing, active: true,
      };
      let id = groupId;
      if (id === null || copy) {
        const created = await adminApi.create(token, "company", companyId, "option-groups", body);
        id = created.id; done.push("pergunta");
      } else {
        await adminApi.update(token, "company", companyId, "option-groups", id, body, Number(group?.version ?? 1));
        done.push("pergunta");
      }
      const keep = new Set<string>();
      for (const [index, option] of draft.options.entries()) {
        const payload = {
          option_group_id: id, description: option.description.trim(), additional_cents: option.cents ?? 0,
          included: option.included, position: index + 1, active: true,
        };
        const current = !copy && option.id ? items.find(row => row.id === option.id) : undefined;
        if (current) {
          keep.add(current.id);
          await adminApi.update(token, "company", companyId, "option-group-items", current.id,
            { ...payload, product_id: text(current, "product_id") || null }, Number(current.version ?? 1));
        } else {
          await adminApi.create(token, "company", companyId, "option-group-items", payload);
        }
      }
      if (!copy) for (const row of items) {
        if (!keep.has(row.id)) await adminApi.remove(token, "company", companyId, "option-group-items", row.id,
          Number(row.version ?? 1));
      }
      await client.invalidateQueries({ queryKey: ["catalog"] });
      onSaved(id as string, { copied: copy });
    } catch (failure) {
      await client.invalidateQueries({ queryKey: ["catalog"] });
      const detail = failure instanceof ApiError ? failure.message : "Não foi possível salvar.";
      setError(done.length > 0
        ? `${detail} A pergunta foi gravada, mas nem todas as opções; revise a lista e salve novamente.`
        : detail);
      setBusy(false);
    }
  }

  return <Drawer anchor="right" open onClose={close}
    // Acima de modais (1300): o Drawer abre de dentro do editor de produto.
    sx={{ zIndex: theme => theme.zIndex.modal + 1 }}
    PaperProps={{ sx: { width: narrow ? "100%" : 460, maxWidth: "100%" }, role: "dialog",
      "aria-label": groupId ? "Editar pergunta" : "Nova pergunta" }}>
    <Stack direction="row" alignItems="center" sx={{ px: 2.5, py: 1.75, borderBottom: 1, borderColor: "divider" }}>
      <Typography component="h2" sx={{ flex: 1, fontWeight: 600, fontSize: 17 }}>
        {groupId ? "Editar pergunta" : "Nova pergunta"}</Typography>
      <IconButton aria-label="Fechar" onClick={close}><CloseRounded /></IconButton>
    </Stack>
    <Box sx={{ flex: 1, overflowY: "auto", px: 2.5, py: 2 }}>
      {!draft && <Typography color="text.secondary">Carregando…</Typography>}
      {draft && <Stack spacing={2}>
        {error && <Alert severity="error" role="alert">{error}</Alert>}
        {sharedBy > 1 && <Alert severity="warning">
          Esta pergunta é usada por {sharedBy} produtos. Salvar altera todos; para mudar só este produto,
          use “Salvar como cópia”.</Alert>}
        <FormField label="Pergunta" value={draft.question} required maxLength={160}
          onChange={value => patch({ question: value })} />
        <BooleanField label="Resposta obrigatória" value={draft.required}
          onChange={value => patch({ required: value, minAnswers: value && Number(draft.minAnswers) < 1 ? "1" : draft.minAnswers })} />
        <Stack direction="row" spacing={2}>
          <FormField label="Mínimo" value={draft.minAnswers} onChange={value => patch({ minAnswers: value })} />
          <FormField label="Máximo" value={draft.maxAnswers} onChange={value => patch({ maxAnswers: value })} />
        </Stack>
        <Divider />
        <Typography component="h3" sx={{ fontWeight: 600, fontSize: 14 }}>Opções de resposta</Typography>
        {draft.options.length === 0 && <Typography color="text.secondary" sx={{ fontSize: 14 }}>
          Nenhuma opção ainda.</Typography>}
        {draft.options.map(option => <Stack key={option.key} direction="row" spacing={1} alignItems="flex-end">
          <Box sx={{ flex: 1 }}><FormField label="Opção" value={option.description} maxLength={160}
            onChange={value => patchOption(option.key, { description: value })} /></Box>
          <Box sx={{ width: 130 }}><CurrencyField label="Adicional" value={option.cents}
            onChange={value => patchOption(option.key, { cents: value })} /></Box>
          <IconButton aria-label={`Remover opção ${option.description || ""}`.trim()} color="error"
            onClick={() => patch({ options: draft.options.filter(entry => entry.key !== option.key) })}>
            <DeleteOutlineRounded fontSize="small" /></IconButton>
        </Stack>)}
        <Button startIcon={<AddRounded />} sx={{ alignSelf: "flex-start" }}
          onClick={() => patch({ options: [...draft.options,
            { key: nextKey(), description: "", cents: null, included: false }] })}>Adicionar opção</Button>
        <Button color="inherit" size="small" sx={{ alignSelf: "flex-start" }} aria-expanded={advanced}
          onClick={() => setAdvanced(value => !value)}>
          {advanced ? "Ocultar ajustes avançados" : "Ajustes avançados"}</Button>
        <Collapse in={advanced} unmountOnExit><Stack spacing={2}>
          <Stack direction="row" spacing={2}>
            <FormField label="Quantidade mínima" value={draft.minQuantity} onChange={value => patch({ minQuantity: value })} />
            <FormField label="Quantidade máxima" value={draft.maxQuantity} onChange={value => patch({ maxQuantity: value })} />
          </Stack>
          <SelectField label="Cálculo do preço" value={draft.pricing} required
            onChange={value => patch({ pricing: value })}
            options={[{ value: "additional", label: "Soma os adicionais" },
              { value: "average", label: "Média dos escolhidos" }]} />
        </Stack></Collapse>
      </Stack>}
    </Box>
    <Stack direction="row" spacing={1} justifyContent="flex-end" flexWrap="wrap" useFlexGap
      sx={{ px: 2.5, py: 1.75, borderTop: 1, borderColor: "divider" }}>
      <Button color="inherit" onClick={close} disabled={busy}>Cancelar</Button>
      {canWrite && groupId && productId && sharedBy > 1 && <Button variant="outlined" disabled={busy || !draft}
        onClick={() => void save(true)}>Salvar como cópia</Button>}
      {canWrite && <Button variant="contained" disabled={busy || !draft} onClick={() => void save(false)}>
        Salvar pergunta</Button>}
    </Stack>
    <ConfirmDialog open={discard} title="Descartar alterações?" confirmLabel="Descartar" tone="danger"
      message="As alterações desta pergunta ainda não foram salvas."
      onClose={() => setDiscard(false)} onConfirm={onClose} />
  </Drawer>;
}
