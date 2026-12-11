import { useMemo, useState } from "react";
import {
  Alert, Box, Button, Chip, Dialog, DialogActions, DialogContent, DialogTitle, IconButton, Stack, Switch,
  TextField, Tooltip, Typography,
} from "@mui/material";
import AddRounded from "@mui/icons-material/AddRounded";
import EditRounded from "@mui/icons-material/EditRounded";
import ArrowDownwardRounded from "@mui/icons-material/ArrowDownwardRounded";
import ArrowUpwardRounded from "@mui/icons-material/ArrowUpwardRounded";
import LinkOffRounded from "@mui/icons-material/LinkOffRounded";
import VisibilityRounded from "@mui/icons-material/VisibilityRounded";
import { useQueryClient } from "@tanstack/react-query";
import { useNavigate } from "react-router-dom";
import { ApiError, formatCents } from "../../shared/api/client";
import type { ResourceRow } from "../../shared/api/admin";
import { ConfirmDialog, EntityModal, FormField, SearchSelect, SelectField } from "../../shared/components/admin/forms";
import { EmptyState, ErrorState, LoadingState, PageHeader, PermissionGuard } from "../../shared/components/admin/primitives";
import { useOperationsAuth } from "../operations/AuthContext";
import { adminApi } from "./adminApi";
import { text, useCatalogLookup } from "./catalogData";
import { lookupLabel, uniqueLabels } from "./catalogLabels";
import { ProductCard } from "./ProductCard";
import { ProductThumb } from "./ProductImageField";
import { groupByCategory, priceSummary, productQuestions } from "./montarCardapio";
import type { Channel } from "./montarCardapio";
import { ProductStepper } from "./ProductStepper";

const nowIso = () => new Date().toISOString().slice(0, 19) + "Z";

/**
 * Menu Builder: categorias (com contagem) à esquerda e, ao centro, os itens do cardápio escolhido com
 * preço do canal, disponibilidade e indicadores de perguntas. Editar abre o mesmo `ProductStepper` dos
 * Produtos (sem duplicar editor); o estado da tela (cardápio, categoria, busca) sobrevive à edição.
 * Produto é global da empresa; o vínculo ao cardápio e o preço são da filial/canal.
 */
export function MontarCardapioPage() {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const companyId = auth.selected?.company.id ?? "";
  const establishmentId = auth.establishmentId;
  const permissions = auth.contexts?.permissions ?? [];
  const canMenu = permissions.includes("menus.write");
  const canWrite = permissions.includes("catalog.write");
  const client = useQueryClient();
  const navigate = useNavigate();
  const categories = useCatalogLookup("categories");
  const products = useCatalogLookup("products");
  const sizes = useCatalogLookup("product-sizes");
  const groups = useCatalogLookup("option-groups");
  const groupItems = useCatalogLookup("option-group-items");
  const links = useCatalogLookup("product-option-groups");
  const prices = useCatalogLookup("prices");
  const menus = useCatalogLookup("menus");
  const menuItems = useCatalogLookup("menu-items");
  const all = [categories, products, sizes, groups, groupItems, links, prices, menus, menuItems];
  const loading = all.some(query => query.isPending && query.fetchStatus !== "idle");
  const failed = all.some(query => query.isError);

  const [menuChoice, setMenuChoice] = useState("");
  const [categoryId, setCategoryId] = useState<string | null>(null);
  const [search, setSearch] = useState("");
  const [editor, setEditor] = useState<{ product: ResourceRow | null; step: number; defaults?: { categoryId?: string; menuId?: string } } | null>(null);
  const [adding, setAdding] = useState(false);
  const [addId, setAddId] = useState("");
  const [removing, setRemoving] = useState<ResourceRow | null>(null);
  const [categoryDialog, setCategoryDialog] = useState(false);
  const [categoryName, setCategoryName] = useState("");
  const [preview, setPreview] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");

  const menuList = menus.data ?? [];
  const menu = menuList.find(row => row.id === menuChoice) ?? menuList[0] ?? null;
  const channel: Channel = menu?.channel === "delivery" ? "delivery" : "salon";
  const now = nowIso();
  const entries = useMemo(() => (menuItems.data ?? []).filter(entry => menu && entry.menu_id === menu.id
    && entry.active !== false), [menuItems.data, menu]);
  const inMenu = useMemo(() => new Map(entries.map(entry => [String(entry.product_id), entry])), [entries]);
  const menuProducts = useMemo(() => (products.data ?? []).filter(product => inMenu.has(product.id)), [products.data, inMenu]);
  const grouped = useMemo(() => groupByCategory(categories.data ?? [], menuProducts, search),
    [categories.data, menuProducts, search]);
  const totalVisible = grouped.reduce((sum, group) => sum + group.products.length, 0);
  const visible = grouped.filter(group => categoryId === null || group.id === categoryId);
  const counts = useMemo(() => groupByCategory(categories.data ?? [], menuProducts, ""), [categories.data, menuProducts]);

  const categoryNames = useMemo(() => uniqueLabels(categories.data ?? []), [categories.data]);
  const positionOf = (productId: string) => Number(inMenu.get(productId)?.position ?? 0);
  const ordered = (list: ResourceRow[]) => [...list].sort((a, b) =>
    positionOf(a.id) - positionOf(b.id) || text(a, "description").localeCompare(text(b, "description")));

  /** Troca a posição de dois itens vizinhos; antes normaliza 1..n para que a ordem fique explícita no servidor. */
  async function move(list: ResourceRow[], index: number, direction: -1 | 1) {
    const target = index + direction;
    if (target < 0 || target >= list.length) return;
    const next = [...list];
    [next[index], next[target]] = [next[target], next[index]];
    await run(async () => {
      for (const [place, product] of next.entries()) {
        const entry = inMenu.get(product.id);
        if (!entry || Number(entry.position ?? 0) === place + 1) continue;
        await adminApi.update(token, "establishment", establishmentId, "menu-items", entry.id,
          { menu_id: entry.menu_id, product_id: entry.product_id, position: place + 1,
            available: entry.available !== false, active: true }, Number(entry.version ?? 1));
      }
    }, "Ordem atualizada.");
  }

  async function run(work: () => Promise<void>, success: string) {
    setBusy(true); setError("");
    try {
      await work();
      await client.invalidateQueries({ queryKey: ["catalog"] });
      setNotice(success);
    } catch (failure) {
      setError(failure instanceof ApiError || failure instanceof Error ? failure.message : "Não foi possível concluir.");
    } finally { setBusy(false); }
  }

  function indicators(product: ResourceRow) {
    const asked = productQuestions(links.data ?? [], groups.data ?? [], product.id);
    const extras = asked.reduce((sum, { group }) => sum + (group
      ? (groupItems.data ?? []).filter(item => item.option_group_id === group.id && Number(item.additional_cents ?? 0) > 0).length : 0), 0);
    return { questions: asked.length, extras };
  }

  return <PermissionGuard permissions={permissions} required="catalog.read"
    fallback={<Alert severity="warning">Você não tem permissão para ver o catálogo.</Alert>}>
    <PageHeader title={`Montagem do cardápio${menu ? ` · ${text(menu, "name")}` : ""}`}
      description={`Preços do canal ${channel === "delivery" ? "delivery" : "salão"} · filial ${auth.selected?.unit.name ?? ""}`}
      actions={<Stack direction="row" spacing={1} alignItems="flex-end" useFlexGap>
        <Box sx={{ minWidth: 200 }}><SelectField label="Cardápio" value={menu?.id ?? ""} required
          onChange={setMenuChoice} options={menuList.map(row => ({ value: row.id, label: text(row, "name") }))} /></Box>
        {permissions.includes("menus.read") && <Button color="inherit" onClick={() => navigate("/admin/catalogo/cardapios/gerenciar")}>
          Gerenciar cardápios</Button>}
        <Button startIcon={<VisibilityRounded />} variant="outlined" disabled={!menu} onClick={() => setPreview(true)}>
          Prévia do cardápio</Button>
      </Stack>} />
    {notice && <Alert severity="success" role="status" onClose={() => setNotice("")} sx={{ mb: 2 }}>{notice}</Alert>}
    {error && <Alert severity="error" role="alert" onClose={() => setError("")} sx={{ mb: 2 }}>{error}</Alert>}
    {loading && <LoadingState />}
    {failed && !loading && <ErrorState message="Não foi possível carregar o catálogo."
      onRetry={() => all.forEach(query => void query.refetch())} />}
    {!loading && !failed && menuList.length === 0 && <EmptyState title="Nenhum cardápio nesta filial"
      description="Cadastre um cardápio em Cardápios › Gerenciar cardápios para montá-lo aqui." />}
    {!loading && !failed && menu && <Box sx={{ display: "grid", gap: 2, gridTemplateColumns: { xs: "1fr", md: "240px 1fr" } }}>
      <Stack spacing={0.5} component="nav" aria-label="Categorias">
        <Typography component="h2" sx={{ fontWeight: 600, fontSize: 13, color: "text.secondary", px: 1 }}>Categorias</Typography>
        <Button color={categoryId === null ? "primary" : "inherit"} variant={categoryId === null ? "contained" : "text"}
          onClick={() => setCategoryId(null)} sx={{ justifyContent: "space-between" }}>
          <span>Todas</span><span>{menuProducts.length}</span>
        </Button>
        {counts.map(group => <Button key={group.id} color={categoryId === group.id ? "primary" : "inherit"}
          variant={categoryId === group.id ? "contained" : "text"} onClick={() => setCategoryId(group.id)}
          sx={{ justifyContent: "space-between" }}>
          <span>{categoryNames.get(group.id) ?? group.name}</span><span>{group.products.length}</span>
        </Button>)}
        {canWrite && <Button startIcon={<AddRounded />} onClick={() => { setCategoryName(""); setCategoryDialog(true); }}
          sx={{ justifyContent: "flex-start" }}>Nova categoria</Button>}
      </Stack>
      <Box>
        <Stack direction={{ xs: "column", sm: "row" }} spacing={1} sx={{ mb: 2 }}>
          <TextField label="Buscar item" value={search} onChange={event => setSearch(event.target.value)} size="small" sx={{ flex: 1 }} />
          {canMenu && <Button startIcon={<AddRounded />} variant="outlined" onClick={() => { setAddId(""); setAdding(true); }}>
            {categoryId ? `Adicionar em ${categoryNames.get(categoryId) ?? "categoria"}` : "Adicionar produto"}</Button>}
          {canWrite && <Button startIcon={<AddRounded />} variant="contained" onClick={() => setEditor({ product: null, step: 0,
            defaults: { categoryId: categoryId ?? undefined, menuId: menu?.id } })}>
            Criar produto</Button>}
        </Stack>
        {totalVisible === 0
          ? <EmptyState title="Nenhum item neste cardápio" description="Adicione um produto existente ou crie um novo." />
          : visible.map(group => group.products.length > 0 && <Box key={group.id} sx={{ mb: 3 }}>
            <Typography component="h2" sx={{ fontWeight: 600, fontSize: 16, mb: 1 }}>{categoryNames.get(group.id) ?? group.name}</Typography>
            <Stack spacing={1}>
              {ordered(group.products).map((product, index, list) => {
                const entry = inMenu.get(product.id) as ResourceRow;
                const summary = priceSummary(sizes.data ?? [], prices.data ?? [], product.id, channel, now);
                const marks = indicators(product);
                const name = text(product, "description");
                return <Box key={product.id} sx={{ display: "flex", alignItems: "center", gap: 1.5, p: 1.25, border: 1,
                  borderColor: "divider", borderRadius: 1.5, backgroundColor: "background.paper", flexWrap: "wrap",
                  opacity: entry.available === false ? 0.7 : 1, transition: "border-color 160ms, box-shadow 160ms",
                  "&:hover": { borderColor: "primary.main", boxShadow: 1 },
                  "@media (prefers-reduced-motion: reduce)": { transition: "none" } }}>
                  <ProductThumb token={token} companyId={companyId} productId={product.id} size={52} />
                  <Box sx={{ flex: 1, minWidth: 180 }}>
                    <Typography sx={{ fontWeight: 600 }}>{name}</Typography>
                    <Stack direction="row" spacing={0.5} useFlexGap flexWrap="wrap" sx={{ mt: 0.25 }}>
                      {summary.sizeCount > 0
                        ? <Chip size="small" label={`${summary.sizeCount} variante(s)`} color="info" variant="outlined" />
                        : <Chip size="small" label="Preço único" variant="outlined" />}
                      {marks.questions > 0 && <Chip size="small" clickable color="primary" variant="outlined"
                        label={`${marks.questions} pergunta(s)`} onClick={() => setEditor({ product, step: 2 })}
                        aria-label={`Editar perguntas de ${name}`} />}
                      {marks.extras > 0 && <Chip size="small" color="warning" variant="outlined" label={`${marks.extras} complemento(s) pago(s)`} />}
                      {entry.available === false && <Chip size="small" label="Indisponível" />}
                    </Stack>
                  </Box>
                  {summary.cents === null
                    ? <Chip size="small" color="warning" variant="outlined" label="Sem preço" />
                    : <Typography sx={{ fontWeight: 700, minWidth: 96, textAlign: "right" }}>
                      {summary.fromPrice ? "a partir de " : ""}{formatCents(summary.cents)}</Typography>}
                  <Stack direction="row" alignItems="center" spacing={0.5}>
                    <Switch size="small" checked={entry.available !== false} disabled={!canMenu || busy}
                      slotProps={{ input: { "aria-label": `Disponível: ${name}` } }}
                      onChange={(_, checked) => void run(() => adminApi.update(token, "establishment", establishmentId, "menu-items",
                        entry.id, { menu_id: entry.menu_id, product_id: entry.product_id, position: Number(entry.position ?? 0),
                          available: checked, active: true }, Number(entry.version ?? 1)).then(() => undefined),
                      checked ? "Item disponível." : "Item indisponível.")} />
                    <Typography sx={{ fontSize: 12.5 }} color="text.secondary">Disponível</Typography>
                  </Stack>
                  {canMenu && <Stack direction="row">
                    <Tooltip title="Subir"><span><IconButton size="small" aria-label={`Subir ${name}`} disabled={busy || index === 0}
                      onClick={() => void move(list, index, -1)}><ArrowUpwardRounded fontSize="small" /></IconButton></span></Tooltip>
                    <Tooltip title="Descer"><span><IconButton size="small" aria-label={`Descer ${name}`} disabled={busy || index === list.length - 1}
                      onClick={() => void move(list, index, 1)}><ArrowDownwardRounded fontSize="small" /></IconButton></span></Tooltip>
                  </Stack>}
                  {canWrite && <Button size="small" startIcon={<EditRounded />}
                    onClick={() => setEditor({ product, step: 0 })}>Editar</Button>}
                  {canMenu && <Tooltip title="Tira o produto deste cardápio; o cadastro, os preços e as perguntas continuam.">
                    <Button size="small" color="inherit" startIcon={<LinkOffRounded />} onClick={() => setRemoving(entry)}
                      aria-label={`Desvincular ${name} do cardápio`}>Desvincular</Button></Tooltip>}
                </Box>;
              })}
            </Stack>
          </Box>)}
      </Box>
    </Box>}

    {editor && <ProductStepper product={editor.product} initialStep={editor.step} defaults={editor.defaults}
      onClose={() => setEditor(null)} onSaved={setNotice} />}

    <EntityModal open={adding} title="Adicionar produto ao cardápio" busy={busy}
      description={`Vincula um produto existente a “${text(menu, "name")}”.`}
      submitLabel="Adicionar" onClose={() => setAdding(false)}
      onSubmit={() => { if (!addId || !menu) return; void run(async () => {
        await adminApi.create(token, "establishment", establishmentId, "menu-items",
          { menu_id: menu.id, product_id: addId, position: entries.length + 1, available: true });
        setAdding(false);
      }, "Produto adicionado ao cardápio."); }}>
      <SearchSelect label="Produto" required value={addId} onChange={setAddId}
        emptyText="Todos os produtos já estão neste cardápio"
        options={(products.data ?? []).filter(product => !inMenu.has(product.id) && (categoryId === null || product.category_id === categoryId))
          .map(product => ({ value: product.id, label: lookupLabel(product) }))} />
    </EntityModal>

    <EntityModal open={categoryDialog} title="Nova categoria" maxWidth="xs" busy={busy}
      onClose={() => setCategoryDialog(false)}
      onSubmit={() => { if (!categoryName.trim()) return; void run(async () => {
        await adminApi.create(token, "company", companyId, "categories",
          { name: categoryName.trim(), position: (categories.data?.length ?? 0) + 1, active: true });
        setCategoryDialog(false);
      }, "Categoria criada."); }}>
      <FormField label="Nome" value={categoryName} required maxLength={80} onChange={setCategoryName} />
    </EntityModal>

    <ConfirmDialog open={removing !== null} busy={busy} title="Desvincular do cardápio?" confirmLabel="Desvincular"
      message="Só o vínculo com este cardápio é removido; o produto, os preços e as perguntas continuam cadastrados."
      onClose={() => setRemoving(null)}
      onConfirm={() => { const entry = removing; if (!entry) return; void run(async () => {
        await adminApi.remove(token, "establishment", establishmentId, "menu-items", entry.id, Number(entry.version ?? 1));
        setRemoving(null);
      }, "Produto desvinculado do cardápio."); }} />

    <Dialog open={preview} onClose={() => setPreview(false)} fullWidth maxWidth="md" aria-labelledby="preview-title">
      <DialogTitle id="preview-title" sx={{ fontWeight: 600 }}>
        Prévia · {text(menu, "name")} ({channel === "delivery" ? "delivery" : "salão"})</DialogTitle>
      <DialogContent dividers>
        {counts.every(group => group.products.length === 0) && <Typography color="text.secondary">Cardápio vazio.</Typography>}
        {counts.map(group => group.products.length > 0 && <Box key={group.id} sx={{ mb: 3 }}>
          <Typography component="h3" sx={{ fontWeight: 600, mb: 1 }}>{group.name}</Typography>
          <Box sx={{ display: "grid", gap: 1.5, gridTemplateColumns: "repeat(auto-fill,minmax(240px,1fr))" }}>
            {group.products.filter(product => inMenu.get(product.id)?.available !== false).map(product =>
              <ProductCard key={product.id} product={product} channel={channel} now={now} sizes={sizes.data ?? []}
                prices={prices.data ?? []} menus={menuList} menuItems={entries} />)}
          </Box>
        </Box>)}
      </DialogContent>
      <DialogActions><Button onClick={() => setPreview(false)}>Fechar</Button></DialogActions>
    </Dialog>
  </PermissionGuard>;
}
