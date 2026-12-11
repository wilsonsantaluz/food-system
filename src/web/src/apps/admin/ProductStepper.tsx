import { useEffect, useMemo, useRef, useState } from "react";
import {
  Alert, Box, Button, Chip, Dialog, DialogActions, DialogContent, DialogTitle, FormControlLabel, IconButton,
  Step, StepButton, Stepper, Stack, Switch, Tooltip, Typography, useMediaQuery,
} from "@mui/material";
import { useTheme } from "@mui/material/styles";
import AddRounded from "@mui/icons-material/AddRounded";
import CheckCircleRounded from "@mui/icons-material/CheckCircleRounded";
import DeleteOutlineRounded from "@mui/icons-material/DeleteOutlineRounded";
import EditRounded from "@mui/icons-material/EditRounded";
import ErrorRounded from "@mui/icons-material/ErrorRounded";
import OpenInNewRounded from "@mui/icons-material/OpenInNewRounded";
import { useQueryClient } from "@tanstack/react-query";
import { useHref } from "react-router-dom";
import { ApiError, formatCents } from "../../shared/api/client";
import type { ResourceRow } from "../../shared/api/admin";
import { BooleanField, ConfirmDialog, CurrencyField, FormField, SearchSelect } from "../../shared/components/admin/forms";
import { useOperationsAuth } from "../operations/AuthContext";
import { adminApi } from "./adminApi";
import { text, useCatalogLookup } from "./catalogData";
import { uniqueLabels } from "./catalogLabels";
import { currentPrice } from "./montarCardapio";
import type { Channel } from "./montarCardapio";
import {
  draftFromServer, emptyDraft, hasPrice, previewPrice, stepLabels, stepProblem, stepState,
} from "./productDraft";
import type { MenuInfo, ProductDraft, SizeDraft, StepState } from "./productDraft";
import { ProductImageField, ProductThumb, uploadProductImage } from "./ProductImageField";
import { QuestionDrawer } from "./QuestionDrawer";
import { ResourceEditorDialog } from "./ResourceEditor";
import { findResource } from "./resources";

const channels: Array<{ key: Channel; label: string }> = [{ key: "salon", label: "Salão" }, { key: "delivery", label: "Delivery" }];
let sizeCounter = 0;
const nowIso = () => new Date().toISOString().slice(0, 19) + "Z";
const last = stepLabels.length - 1;
const clampStep = (value: number) => Math.min(Math.max(value, 0), last);

type Props = {
  /** null cria um produto novo. */
  product: ResourceRow | null;
  /** Etapa inicial (0..3). */
  initialStep?: number;
  /** Categoria e cardápio já escolhidos na tela de origem (Menu Builder). */
  defaults?: { categoryId?: string; menuId?: string };
  onClose: () => void;
  onSaved: (message: string) => void;
};

function StepMark({ state, index }: { state: StepState; index: number }) {
  if (state === "valid") return <CheckCircleRounded fontSize="small" sx={{ color: "success.main" }} aria-label="Etapa válida" />;
  if (state === "error") return <ErrorRounded fontSize="small" sx={{ color: "error.main" }} aria-label="Etapa com pendência" />;
  const active = state === "active";
  return <Box component="span" aria-hidden sx={{ width: 20, height: 20, borderRadius: "50%", display: "inline-grid", placeItems: "center",
    fontSize: 12, fontWeight: 600, border: 1, borderColor: active ? "primary.main" : "divider",
    backgroundColor: active ? "primary.main" : "transparent", color: active ? "primary.contrastText" : "text.secondary" }}>{index + 1}</Box>;
}

/**
 * Editor de produto em quatro etapas (dados, preços e tamanhos, personalização, publicação) com prévia
 * permanente ao lado, compartilhado por Produtos e Menu Builder. O rascunho fica em memória entre as
 * etapas; "Salvar" grava em sequência (produto, imagem, tamanhos, preços, perguntas, cardápios) comparando
 * com o estado atual do servidor, então repetir após uma falha parcial só refaz o que faltou.
 */
export function ProductStepper({ product, initialStep = 0, defaults, onClose, onSaved }: Props) {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const companyId = auth.selected?.company.id ?? "";
  const establishmentId = auth.establishmentId;
  const establishmentName = auth.selected?.unit.name ?? "filial atual";
  const permissions = auth.contexts?.permissions ?? [];
  const canWrite = permissions.includes("catalog.write");
  const canPrice = permissions.includes("prices.write");
  const canMenu = permissions.includes("menus.write");
  const canStock = permissions.includes("stock.read");
  const theme = useTheme();
  const compact = useMediaQuery(theme.breakpoints.down("md"));
  const client = useQueryClient();
  const recipesHref = useHref("/admin/estoque/fichas");

  const categories = useCatalogLookup("categories");
  const units = useCatalogLookup("units");
  const sizes = useCatalogLookup("product-sizes", product !== null);
  const prices = useCatalogLookup("prices", product !== null);
  const links = useCatalogLookup("product-option-groups");
  const groups = useCatalogLookup("option-groups");
  const groupItems = useCatalogLookup("option-group-items");
  const menus = useCatalogLookup("menus");
  const menuItems = useCatalogLookup("menu-items", product !== null);

  const ready = categories.data && units.data && groups.data && menus.data
    && (product === null || (sizes.data && prices.data && links.data && menuItems.data));
  const [draft, setDraft] = useState<ProductDraft | null>(null);
  const baseline = useRef("");
  const [step, setStep] = useState(clampStep(initialStep));
  const [visited, setVisited] = useState(clampStep(initialStep));
  const [busy, setBusy] = useState(false);
  const [problem, setProblem] = useState("");
  const [report, setReport] = useState<{ saved: string[]; failed: string[] } | null>(null);
  const [savedSomething, setSavedSomething] = useState(false);
  const [discard, setDiscard] = useState(false);
  const [drawer, setDrawer] = useState<{ groupId: string | null } | null>(null);
  const [pickGroup, setPickGroup] = useState("");
  const [pendingMode, setPendingMode] = useState(false);
  const [imageFile, setImageFile] = useState<File | null>(null);
  const [context, setContext] = useState<{ resource: "categories" | "units"; row: ResourceRow | null } | null>(null);
  const productRef = useRef<ResourceRow | null>(product);
  const [productId, setProductId] = useState(product?.id ?? "");

  useEffect(() => {
    if (!ready || draft) return;
    const next = product
      ? draftFromServer(product, { sizes: sizes.data!, prices: prices.data!, links: links.data!,
        menus: menus.data!, menuItems: menuItems.data!, now: nowIso() })
      : { ...emptyDraft(), categoryId: defaults?.categoryId ?? "",
        menuIds: defaults?.menuId ? [defaults.menuId] : [] };
    baseline.current = JSON.stringify(next);
    setDraft(next);
  }, [ready, draft, product, defaults, sizes.data, prices.data, links.data, menus.data, menuItems.data]);

  const dirty = draft !== null && (JSON.stringify(draft) !== baseline.current || imageFile !== null);
  const editing = productRef.current !== null;
  const groupLabel = useMemo(() => uniqueLabels(groups.data ?? []), [groups.data]);
  const categoryLabel = useMemo(() => uniqueLabels(categories.data ?? []), [categories.data]);
  const menuInfo = useMemo<MenuInfo[]>(() => (menus.data ?? []).map(row => ({ id: row.id, name: text(row, "name"),
    channel: row.channel === "delivery" ? "delivery" : "salon" })), [menus.data]);
  const unitLabel = useMemo(() => uniqueLabels(units.data ?? []), [units.data]);

  function patch(change: Partial<ProductDraft>) { setDraft(current => current && { ...current, ...change }); setReport(null); }
  function patchSize(key: string, change: Partial<SizeDraft>) {
    setDraft(current => current && { ...current, sizes: current.sizes.map(size => size.key === key ? { ...size, ...change } : size) });
  }

  function go(target: number) {
    if (!draft || target === step) return;
    if (target > step && !editing) {
      for (let index = step; index < target; index += 1) {
        const issue = stepProblem(index, draft, menuInfo);
        if (issue) { setStep(index); setProblem(issue); return; }
      }
    }
    setProblem(""); setStep(target); setVisited(current => Math.max(current, target));
  }

  function close() { if (dirty && !busy) setDiscard(true); else onClose(); }

  async function putPrice(freshPrices: ResourceRow[], productIdValue: string, sizeId: string | null, channel: Channel, value: number) {
    const now = nowIso();
    const current = currentPrice(freshPrices, productIdValue, sizeId, channel, now);
    if (current && Number(current.amount_cents) === value) return;
    const body = { product_id: productIdValue, ...(sizeId ? { size_id: sizeId } : {}), channel,
      valid_from: current ? text(current, "valid_from") : now, amount_cents: value, active: true,
      ...(current && text(current, "valid_until") ? { valid_until: text(current, "valid_until") } : {}) };
    if (current) await adminApi.update(token, "establishment", establishmentId, "prices", current.id, body, Number(current.version ?? 1));
    else await adminApi.create(token, "establishment", establishmentId, "prices", body);
  }

  async function save() {
    if (!draft || busy) return;
    for (let index = 0; index <= last; index += 1) {
      const issue = stepProblem(index, draft, menuInfo);
      if (issue) { setStep(index); setProblem(issue); return; }
    }
    setBusy(true); setProblem(""); setReport(null);
    const saved: string[] = []; const failed: string[] = [];
    const attempt = async (label: string, work: () => Promise<void>) => {
      try { await work(); saved.push(label); } catch (failure) {
        failed.push(`${label}: ${failure instanceof ApiError || failure instanceof Error ? failure.message : "falhou"}`);
      }
    };
    let id = productId;
    const wasNew = !productRef.current;
    const sizeIds = new Map<string, string>();
    try {
      // 1. Produto — sem ele nada mais faz sentido.
      const body = { code: draft.code.trim(), description: draft.description.trim(), category_id: draft.categoryId,
        unit_id: draft.unitId, requires_preparation: draft.requiresPreparation, composition: draft.composition.trim(),
        active: draft.active };
      if (productRef.current) {
        productRef.current = await adminApi.update(token, "company", companyId, "products", productRef.current.id, body,
          Number(productRef.current.version ?? 1));
      } else {
        const created = await adminApi.create(token, "company", companyId, "products", body);
        productRef.current = created;
        id = created.id; setProductId(id);
      }
      saved.push("produto");
    } catch (failure) {
      setReport({ saved, failed: [`Produto: ${failure instanceof Error ? failure.message : "falhou"}. Nada foi gravado.`] });
      setBusy(false); return;
    }

    // 2. Imagem escolhida antes da primeira gravação (a API exige o id do produto).
    if (imageFile) {
      await attempt("imagem", async () => { await uploadProductImage(token, companyId, id, imageFile); setImageFile(null); });
    }

    const fresh = async (route: "product-sizes" | "prices" | "product-option-groups" | "menu-items") =>
      (await adminApi.lookup(token, route === "prices" || route === "menu-items" ? "establishment" : "company",
        route === "prices" || route === "menu-items" ? establishmentId : companyId, route)).filter(row => row.product_id === id);

    // Encerra (não apaga) um preço vigente: o histórico comercial permanece.
    const closePrice = async (row: ResourceRow) => {
      const now = nowIso();
      if (text(row, "valid_from") >= now) return;
      await adminApi.update(token, "establishment", establishmentId, "prices", row.id, {
        product_id: id, ...(text(row, "size_id") ? { size_id: text(row, "size_id") } : {}), channel: text(row, "channel"),
        valid_from: text(row, "valid_from"), valid_until: now, amount_cents: Number(row.amount_cents), active: true,
      }, Number(row.version ?? 1));
    };
    // Tamanho com preço não pode ser excluído (o servidor recusa); desativa e o histórico permanece.
    const deactivateSize = async (row: ResourceRow) => {
      await adminApi.update(token, "company", companyId, "product-sizes", row.id, {
        product_id: id, name: text(row, "name"), position: Number(row.position ?? 0), active: false,
        ...(text(row, "code") ? { code: text(row, "code") } : {}),
      }, Number(row.version ?? 1));
    };
    const isCurrent = (row: ResourceRow, sizeId: string | null) => row.active !== false && currentPrice([row], id, sizeId,
      row.channel === "delivery" ? "delivery" : "salon", nowIso()) !== null;

    if (canWrite) await attempt("tamanhos", async () => {
      const server = await fresh("product-sizes");
      if (draft.mode === "single") {
        if (canPrice) for (const price of await fresh("prices")) {
          const sizeId = text(price, "size_id");
          if (sizeId && isCurrent(price, sizeId)) await closePrice(price);
        }
        for (const row of server) await deactivateSize(row);
        return;
      }
      for (const [index, size] of draft.sizes.entries()) {
        const row = size.id ? server.find(entry => entry.id === size.id) : undefined;
        const payload = { product_id: id, name: size.name.trim(), position: index + 1, active: true,
          ...(row && text(row, "code") ? { code: text(row, "code") } : {}) };
        if (row) {
          if (text(row, "name") !== payload.name || Number(row.position) !== payload.position) {
            await adminApi.update(token, "company", companyId, "product-sizes", row.id, payload, Number(row.version ?? 1));
          }
          sizeIds.set(size.key, row.id);
        } else {
          const created = await adminApi.create(token, "company", companyId, "product-sizes", payload);
          sizeIds.set(size.key, created.id);
          setDraft(current => current && { ...current, sizes: current.sizes.map(entry => entry.key === size.key ? { ...entry, id: created.id } : entry) });
        }
      }
      const keep = new Set(draft.sizes.map(size => sizeIds.get(size.key)));
      for (const row of server) if (!keep.has(row.id)) await deactivateSize(row);
    });
    if (canPrice) await attempt("preços", async () => {
      const server = await fresh("prices");
      const rows = draft.mode === "single"
        ? [{ sizeId: null as string | null, name: "", values: draft.single }]
        : draft.sizes.map(size => ({ sizeId: sizeIds.get(size.key) ?? size.id ?? null, name: size.name, values: size }));
      for (const row of rows) {
        if (draft.mode === "sizes" && !row.sizeId) throw new Error(`o tamanho ${row.name} não foi gravado`);
        for (const channel of channels) {
          const value = row.values[channel.key];
          if (value !== null) await putPrice(server, id, row.sizeId, channel.key, value);
        }
      }
      // Com tamanhos não pode sobrar preço único vigente: ele é encerrado, não apagado.
      if (draft.mode === "sizes") for (const price of server) {
        if (!text(price, "size_id") && isCurrent(price, null)) await closePrice(price);
      }
    });
    if (canWrite) await attempt("perguntas", async () => {
      const server = await fresh("product-option-groups");
      for (const [index, groupId] of draft.groupIds.entries()) {
        const row = server.find(entry => entry.option_group_id === groupId);
        if (!row) await adminApi.create(token, "company", companyId, "product-option-groups",
          { product_id: id, option_group_id: groupId, position: index + 1 });
        else if (Number(row.position) !== index + 1) await adminApi.update(token, "company", companyId, "product-option-groups",
          row.id, { product_id: id, option_group_id: groupId, position: index + 1, active: true }, Number(row.version ?? 1));
      }
      for (const row of server) if (!draft.groupIds.includes(text(row, "option_group_id"))) {
        await adminApi.remove(token, "company", companyId, "product-option-groups", row.id, Number(row.version ?? 1));
      }
    });
    if (canMenu) await attempt("cardápios", async () => {
      const server = await fresh("menu-items");
      for (const menuId of draft.menuIds) if (!server.some(row => row.menu_id === menuId && row.active !== false)) {
        await adminApi.create(token, "establishment", establishmentId, "menu-items", { menu_id: menuId, product_id: id, position: 0, available: true });
      }
      for (const row of server) if (!draft.menuIds.includes(text(row, "menu_id"))) {
        await adminApi.remove(token, "establishment", establishmentId, "menu-items", row.id, Number(row.version ?? 1));
      }
    });

    await client.invalidateQueries({ queryKey: ["catalog"] });
    await client.invalidateQueries({ queryKey: ["admin-product-images"] });
    setSavedSomething(true);
    if (failed.length === 0) {
      onSaved(wasNew ? "Produto incluído." : "Produto atualizado.");
      onClose();
      return;
    }
    setReport({ saved, failed });
    setBusy(false);
  }

  const availableGroups = (groups.data ?? []).filter(row => !(draft?.groupIds ?? []).includes(row.id));
  const optionTexts = (groupId: string) => (groupItems.data ?? []).filter(row => row.option_group_id === groupId)
    .map(row => text(row, "description"));

  function selectorWithEditors(kind: "categories" | "units", label: string, value: string, onChange: (id: string) => void,
    rows: ResourceRow[] | undefined, labels: Map<string, string>) {
    return <Stack direction="row" spacing={0.5} alignItems="flex-start">
      <Box sx={{ flex: 1 }}>
        <SearchSelect label={label} required value={value} onChange={onChange} loading={!rows}
          options={(rows ?? []).map(row => ({ value: row.id, label: labels.get(row.id) ?? "" }))} />
      </Box>
      {canWrite && <Tooltip title={`Nova ${label.toLowerCase()}`}><IconButton aria-label={`Nova ${label.toLowerCase()}`}
        onClick={() => setContext({ resource: kind, row: null })}><AddRounded /></IconButton></Tooltip>}
      {canWrite && value && <Tooltip title={`Editar ${label.toLowerCase()} selecionada`}><IconButton
        aria-label={`Editar ${label.toLowerCase()} selecionada`}
        onClick={() => setContext({ resource: kind, row: rows?.find(row => row.id === value) ?? null })}>
        <EditRounded /></IconButton></Tooltip>}
    </Stack>;
  }

  function renderStep() {
    if (!draft) return null;
    switch (step) {
      case 0: return <Stack spacing={2.25}>
        <Box sx={{ display: "grid", gap: 2, gridTemplateColumns: { xs: "1fr", sm: "160px 1fr" } }}>
          <FormField label="Código" value={draft.code} required maxLength={30} onChange={value => patch({ code: value })} />
          <FormField label="Nome" value={draft.description} required maxLength={160} onChange={value => patch({ description: value })} />
        </Box>
        <Box sx={{ display: "grid", gap: 2, gridTemplateColumns: { xs: "1fr", sm: "1fr 1fr" } }}>
          {selectorWithEditors("categories", "Categoria", draft.categoryId, value => patch({ categoryId: value }), categories.data, categoryLabel)}
          {selectorWithEditors("units", "Unidade", draft.unitId, value => patch({ unitId: value }), units.data, unitLabel)}
        </Box>
        <FormField label="Descrição comercial" value={draft.composition} maxLength={500}
          onChange={value => patch({ composition: value })}
          helperText="Texto mostrado ao cliente no cardápio digital (ingredientes, modo de preparo)." />
        <Box sx={{ display: "grid", gap: 2, gridTemplateColumns: { xs: "1fr", sm: "1fr 1fr" } }}>
          <BooleanField label="Exige preparo na cozinha" value={draft.requiresPreparation}
            onChange={value => patch({ requiresPreparation: value })} helperText="Envia à produção mesmo sem setor mapeado." />
          <BooleanField label="Ativo" value={draft.active} onChange={value => patch({ active: value })}
            helperText="Inativos permanecem no histórico." />
        </Box>
        <ProductImageField token={token} companyId={companyId} productId={productId || undefined} canWrite={canWrite}
          pending={imageFile} onPending={setImageFile} />
        {canStock && <Button size="small" component="a" href={recipesHref} target="_blank" rel="noopener" startIcon={<OpenInNewRounded />}
          sx={{ alignSelf: "flex-start" }}>Ficha técnica no Estoque</Button>}
      </Stack>;
      case 1: return <Stack spacing={2.25}>
        <Box role="radiogroup" aria-label="Modalidade de preço"
          sx={{ display: "grid", gap: 1.5, gridTemplateColumns: { xs: "1fr", sm: "1fr 1fr" } }}>
          {([["single", "Preço único", "Um valor por canal para o produto inteiro."],
            ["sizes", "Tamanhos (variantes)", "Cada tamanho tem o seu preço por canal."]] as const).map(([mode, title, hint]) => {
            const selected = draft.mode === mode;
            return <Box key={mode} component="button" type="button" role="radio" aria-checked={selected}
              onClick={() => {
                if (selected) return;
                if (mode === "single" && draft.sizes.some(size => size.id)) { setPendingMode(true); return; }
                patch(mode === "single" ? { mode } : { mode, sizes: draft.sizes.length > 0 ? draft.sizes
                  : [{ key: `n${(sizeCounter += 1)}`, name: "", salon: draft.single.salon, delivery: draft.single.delivery }] });
              }}
              // Cores explícitas e aria-checked: a regra global button[aria-pressed] deixava o botão selecionado ilegível.
              sx={{ textAlign: "left", cursor: "pointer", font: "inherit", p: 1.5, borderRadius: 1.5, border: 2, borderStyle: "solid",
                borderColor: selected ? "primary.main" : "divider", color: "text.primary",
                backgroundColor: selected ? "action.selected" : "background.paper",
                transition: "border-color 160ms, background-color 160ms",
                "&:hover": { borderColor: "primary.main" },
                "&:focus-visible": { outline: "2px solid", outlineColor: "primary.main", outlineOffset: 2 },
                "@media (prefers-reduced-motion: reduce)": { transition: "none" } }}>
              <Typography sx={{ fontWeight: 600 }}>{selected ? "● " : "○ "}{title}</Typography>
              <Typography color="text.secondary" sx={{ fontSize: 13 }}>{hint}</Typography>
            </Box>;
          })}
        </Box>
        <Typography color="text.secondary" sx={{ fontSize: 12.5 }}>
          Preços da filial <strong>{establishmentName}</strong>; o produto e os tamanhos valem para toda a empresa.
          {!canPrice && " Seu perfil só consulta preços."}
        </Typography>
        {draft.mode === "single" && <Box sx={{ display: "grid", gap: 2, gridTemplateColumns: { xs: "1fr", sm: "1fr 1fr" }, maxWidth: 460 }}>
          {channels.map(channel => <CurrencyField key={channel.key} label={`Preço · ${channel.label}`} disabled={!canPrice}
            value={draft.single[channel.key]} onChange={value => patch({ single: { ...draft.single, [channel.key]: value } })} />)}
        </Box>}
        {draft.mode === "sizes" && <Box sx={{ border: 1, borderColor: "divider", borderRadius: 1.5, overflow: "hidden" }}>
          <Box role="row" sx={{ display: { xs: "none", sm: "grid" }, gridTemplateColumns: "1fr 150px 150px 44px", gap: 1.5, px: 1.5, py: 1,
            backgroundColor: "action.hover", fontSize: 12, fontWeight: 600, color: "text.secondary", textTransform: "uppercase" }}>
            <span>Tamanho</span><span>Salão</span><span>Delivery</span><span />
          </Box>
          {draft.sizes.map(size => <Box key={size.key} role="row" sx={{ display: "grid", gap: 1.5, px: 1.5, py: 1.25,
            gridTemplateColumns: { xs: "1fr 1fr", sm: "1fr 150px 150px 44px" }, alignItems: "center", borderTop: 1, borderColor: "divider" }}>
            <Box sx={{ gridColumn: { xs: "1 / -1", sm: "auto" } }}><FormField label="Tamanho" value={size.name} maxLength={40}
              disabled={!canWrite} onChange={value => patchSize(size.key, { name: value })} /></Box>
            {channels.map(channel => <CurrencyField key={channel.key} label={channel.label} disabled={!canPrice}
              value={size[channel.key]} onChange={value => patchSize(size.key, { [channel.key]: value })} />)}
            {canWrite && <Tooltip title="Remover tamanho"><IconButton aria-label={`Remover tamanho ${size.name}`.trim()} color="error"
              onClick={() => patch({ sizes: draft.sizes.filter(entry => entry.key !== size.key) })}>
              <DeleteOutlineRounded fontSize="small" /></IconButton></Tooltip>}
          </Box>)}
          {canWrite && <Box sx={{ p: 1, borderTop: 1, borderColor: "divider" }}>
            <Button startIcon={<AddRounded />} onClick={() => patch({ sizes: [...draft.sizes,
              { key: `n${(sizeCounter += 1)}`, name: "", salon: null, delivery: null }] })}>Adicionar tamanho</Button>
          </Box>}
        </Box>}
      </Stack>;
      case 2: return <Stack spacing={2}>
        {draft.groupIds.length === 0 && <Typography color="text.secondary">Nenhuma pergunta vinculada a este produto.</Typography>}
        {draft.groupIds.map(groupId => {
          const options = optionTexts(groupId);
          return <Box key={groupId} sx={{ border: 1, borderColor: "divider", borderRadius: 1.5, p: 1.5, display: "flex",
            alignItems: "center", gap: 1, transition: "border-color 160ms", "&:hover": { borderColor: "primary.main" },
            "@media (prefers-reduced-motion: reduce)": { transition: "none" } }}>
            <Box sx={{ flex: 1, minWidth: 0 }}>
              <Typography sx={{ fontWeight: 600 }}>{groupLabel.get(groupId) ?? "Registro indisponível"}</Typography>
              <Typography color="text.secondary" sx={{ fontSize: 13 }}>{options.length > 0 ? options.join(" · ") : "Sem opções"}</Typography>
            </Box>
            {canWrite && <Button size="small" startIcon={<EditRounded />} onClick={() => setDrawer({ groupId })}>Editar</Button>}
            {canWrite && <Tooltip title="Desvincular do produto"><IconButton aria-label="Desvincular pergunta" size="small"
              onClick={() => patch({ groupIds: draft.groupIds.filter(entry => entry !== groupId) })}>
              <DeleteOutlineRounded fontSize="small" /></IconButton></Tooltip>}
          </Box>;
        })}
        {canWrite && <Stack direction={{ xs: "column", sm: "row" }} spacing={1.5} alignItems={{ sm: "flex-start" }}>
          <Box sx={{ flex: 1, maxWidth: 420 }}>
            <SearchSelect label="Pesquisar pergunta" value={pickGroup} onChange={setPickGroup} loading={groups.isPending}
              emptyText="Nenhuma pergunta disponível" options={availableGroups.map(row => ({ value: row.id, label: groupLabel.get(row.id) ?? "" }))} />
          </Box>
          <Button variant="outlined" disabled={!pickGroup} sx={{ height: 40 }}
            onClick={() => { patch({ groupIds: [...draft.groupIds, pickGroup] }); setPickGroup(""); }}>Vincular</Button>
          <Button variant="outlined" startIcon={<AddRounded />} sx={{ height: 40 }}
            onClick={() => setDrawer({ groupId: null })}>Criar pergunta</Button>
        </Stack>}
      </Stack>;
      default: return <Stack spacing={1.5}>
        {(menus.data ?? []).length === 0 && <Typography color="text.secondary">Nenhum cardápio cadastrado nesta filial.</Typography>}
        {(menus.data ?? []).map(menu => {
          const channel: Channel = menu.channel === "delivery" ? "delivery" : "salon";
          const on = draft.menuIds.includes(menu.id);
          const priced = hasPrice(draft, channel);
          return <Box key={menu.id} sx={{ border: 1, borderColor: on ? "primary.main" : "divider", borderRadius: 1.5, px: 1.5, py: 0.5,
            transition: "border-color 160ms", "@media (prefers-reduced-motion: reduce)": { transition: "none" } }}>
            <FormControlLabel disabled={!canMenu || (!on && !priced)} sx={{ width: "100%" }}
              label={`${text(menu, "name")} · ${channel === "delivery" ? "delivery" : "salão"}`}
              control={<Switch checked={on} onChange={(_, checked) => patch({
                menuIds: checked ? [...draft.menuIds, menu.id] : draft.menuIds.filter(entry => entry !== menu.id) })} />} />
            {!priced && !on && <Typography color="text.secondary" sx={{ fontSize: 12.5, pb: 0.75 }}>
              Informe o preço de {channel === "delivery" ? "delivery" : "salão"} em Preços e tamanhos para publicar.</Typography>}
          </Box>;
        })}
        {!canMenu && <Typography color="text.secondary" sx={{ fontSize: 12.5 }}>Seu perfil não altera cardápios.</Typography>}
      </Stack>;
    }
  }

  function renderPreview() {
    if (!draft) return null;
    const salon = previewPrice(draft, "salon"); const delivery = previewPrice(draft, "delivery");
    const price = (value: { cents: number | null; from: boolean }) => value.cents === null ? "—"
      : `${value.from ? "a partir de " : ""}${formatCents(value.cents)}`;
    return <Box component="aside" aria-label="Prévia do produto" sx={{ border: 1, borderColor: "divider", borderRadius: 2, p: 2,
      backgroundColor: "background.default", position: { md: "sticky" }, top: 0, alignSelf: "start" }}>
      <Typography sx={{ fontSize: 12, fontWeight: 600, color: "text.secondary", textTransform: "uppercase", letterSpacing: "0.04em", mb: 1.5 }}>
        Prévia</Typography>
      <Stack spacing={1.25}>
        <Box sx={{ "& > div": { width: "100%" } }}>
          <ProductThumb token={token} companyId={companyId} productId={productId || undefined} size={150} pending={imageFile} />
        </Box>
        <Typography sx={{ fontWeight: 700, fontSize: 17, lineHeight: 1.25 }}>{draft.description || "Nome do produto"}</Typography>
        <Typography color="text.secondary" sx={{ fontSize: 13, minHeight: 20 }}>{draft.composition || "Sem descrição comercial"}</Typography>
        <Stack direction="row" spacing={0.75} useFlexGap flexWrap="wrap">
          {draft.categoryId && <Chip size="small" label={categoryLabel.get(draft.categoryId) ?? "Categoria"} />}
          {draft.mode === "sizes" && <Chip size="small" label={`${draft.sizes.length} tamanho(s)`} />}
          {!draft.active && <Chip size="small" color="warning" label="Inativo" />}
        </Stack>
        <Box sx={{ fontSize: 13.5 }}>
          <Box sx={{ display: "flex", justifyContent: "space-between" }}><span>Salão</span><strong>{price(salon)}</strong></Box>
          <Box sx={{ display: "flex", justifyContent: "space-between" }}><span>Delivery</span><strong>{price(delivery)}</strong></Box>
        </Box>
        {draft.groupIds.length > 0 && <Box>
          <Typography sx={{ fontSize: 12.5, fontWeight: 600, mb: 0.25 }}>Personalização</Typography>
          {draft.groupIds.map(id => <Typography key={id} color="text.secondary" sx={{ fontSize: 12.5 }}>
            • {groupLabel.get(id) ?? "Registro indisponível"}</Typography>)}
        </Box>}
        <Typography color="text.secondary" sx={{ fontSize: 12, pt: 0.5, borderTop: 1, borderColor: "divider" }}>
          {draft.menuIds.length} cardápio(s)
          {editing && draft.menuIds.length > 1 ? " · alterações de cadastro valem para todos" : ""}
        </Typography>
      </Stack>
    </Box>;
  }

  return <Dialog open fullWidth maxWidth="lg" fullScreen={compact} onClose={() => close()}
    aria-labelledby="product-stepper-title"
    PaperProps={{ sx: { maxWidth: 1080, ...(compact ? {} : { maxHeight: "90vh" }) } }}>
    <DialogTitle id="product-stepper-title" sx={{ fontWeight: 600, pb: 1 }}>
      {editing ? `Editar produto · ${draft?.description || text(product, "description")}` : "Novo produto"}
      {compact
        ? <Typography component="div" color="text.secondary" sx={{ fontSize: 13, fontWeight: 400 }}>
          Etapa {step + 1} de {stepLabels.length} · {stepLabels[step]}</Typography>
        : <Stepper nonLinear activeStep={step} sx={{ mt: 2 }}>
          {stepLabels.map((label, index) => {
            const state = draft ? stepState(index, step, visited, draft, editing, menuInfo) : (index === step ? "active" : "pending");
            return <Step key={label} completed={state === "valid"}>
              <StepButton icon={<StepMark state={state} index={index} />} onClick={() => go(index)}
                disabled={!draft || (!editing && index > Math.max(visited, step))}
                sx={{ "& .MuiStepLabel-label": { fontWeight: state === "active" ? 700 : 500,
                  color: state === "error" ? "error.main" : undefined } }}>{label}</StepButton>
            </Step>;
          })}
        </Stepper>}
    </DialogTitle>
    <DialogContent dividers sx={{ minHeight: compact ? undefined : 420 }}>
      {!draft && (categories.isError || units.isError
        ? <Alert severity="error">Não foi possível carregar os dados do catálogo.</Alert>
        : <Typography color="text.secondary">Carregando…</Typography>)}
      {draft && <Box sx={{ display: "grid", gap: 3, gridTemplateColumns: { xs: "1fr", md: "minmax(0, 1fr) 300px" } }}>
        <Box sx={{ minWidth: 0 }}>
          {problem && <Alert severity="error" role="alert" sx={{ mb: 2 }}>{problem}</Alert>}
          {report && <Alert severity={report.failed.length ? "warning" : "success"} role="alert" sx={{ mb: 2 }}>
            {report.saved.length > 0 && <div>Salvo: {report.saved.join(", ")}.</div>}
            {report.failed.map(item => <div key={item}>Não salvo — {item}</div>)}
            {report.failed.length > 0 && <div>O que já foi gravado permanece; corrija e salve de novo para concluir o restante.</div>}
          </Alert>}
          {renderStep()}
        </Box>
        {renderPreview()}
      </Box>}
    </DialogContent>
    <DialogActions sx={{ px: 3, py: 1.75, gap: 1 }}>
      <Button color="inherit" onClick={close} disabled={busy}>Cancelar</Button>
      <Box sx={{ flex: 1 }} />
      <Button color="inherit" disabled={busy || step === 0} onClick={() => go(step - 1)}>Voltar</Button>
      {step < last && <Button variant={editing ? "outlined" : "contained"} disabled={busy || !draft} onClick={() => go(step + 1)}>Continuar</Button>}
      {(step === last || editing) && canWrite && <Button variant="contained" disabled={busy || !draft || (editing && !dirty && !savedSomething)}
        onClick={() => void save()}>{busy ? "Salvando…" : "Salvar"}</Button>}
    </DialogActions>

    <ConfirmDialog open={discard} tone="danger" title="Descartar alterações?" confirmLabel="Descartar"
      message={savedSomething ? "Há alterações não salvas. O que já foi gravado permanece como está."
        : "As alterações deste produto ainda não foram salvas."}
      onClose={() => setDiscard(false)} onConfirm={onClose} />
    <ConfirmDialog open={pendingMode} title="Voltar para preço único?" confirmLabel="Usar preço único"
      message="Os tamanhos serão desativados ao salvar; o preço de cada um é encerrado e permanece no histórico."
      onClose={() => setPendingMode(false)}
      onConfirm={() => { setPendingMode(false); patch({ mode: "single", sizes: [] }); }} />
    {drawer && <QuestionDrawer groupId={drawer.groupId} productId={productId || undefined}
      onClose={() => setDrawer(null)}
      onSaved={(groupId, info) => {
        const previous = drawer.groupId;
        setDraft(current => current && {
          ...current,
          groupIds: previous && info.copied ? current.groupIds.map(entry => entry === previous ? groupId : entry)
            : current.groupIds.includes(groupId) ? current.groupIds : [...current.groupIds, groupId] });
        setDrawer(null);
      }} />}
    {context && <ResourceEditorDialog def={findResource(context.resource)} row={context.row}
      onClose={() => setContext(null)}
      onSaved={saved => {
        // Seleciona o registro criado/editado sem perder o rascunho do produto.
        patch(context.resource === "categories" ? { categoryId: saved.id } : { unitId: saved.id });
        setContext(null);
      }} />}
  </Dialog>;
}
