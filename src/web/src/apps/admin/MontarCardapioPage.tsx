import { useMemo, useState } from "react";
import {
  Alert, Box, Button, CircularProgress, Dialog, DialogActions, DialogContent, DialogTitle, Divider,
  FormControlLabel, IconButton, Stack, Switch, TextField, Typography,
} from "@mui/material";
import DeleteOutlineRounded from "@mui/icons-material/DeleteOutlineRounded";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import type { ResourceRow } from "../../shared/api/admin";
import { CurrencyField, SelectField } from "../../shared/components/admin/forms";
import { EmptyState, ErrorState, LoadingState, PageHeader, PermissionGuard } from "../../shared/components/admin/primitives";
import { useOperationsAuth } from "../operations/AuthContext";
import { adminApi } from "./adminApi";
import { ProductCard } from "./ProductCard";
import {
  groupByCategory, menuEntry, productQuestions, priceSummary, sizeLines,
} from "./montarCardapio";
import type { Channel } from "./montarCardapio";

const nowIso = () => new Date().toISOString().slice(0, 19) + "Z";
const text = (row: ResourceRow, field: string) => (typeof row[field] === "string" ? (row[field] as string) : "");

/**
 * Montar cardápio: categorias à esquerda e produtos à direita. Abrir o produto mostra descrição,
 * composição, tamanhos e preços do canal, perguntas e os cardápios em que ele aparece. Usa as mesmas
 * rotas dos cadastros (Produtos, Tamanhos, Preços, Perguntas do produto, Itens do cardápio): as telas
 * existentes continuam valendo.
 */
export function MontarCardapioPage() {
  const auth = useOperationsAuth();
  const token = auth.token;
  const companyId = auth.selected?.company.id ?? "";
  const establishmentId = auth.establishmentId;
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("catalog.read");
  const [channel, setChannel] = useState<Channel>("salon");
  const [categoryId, setCategoryId] = useState<string | null>(null);
  const [search, setSearch] = useState("");
  const [openId, setOpenId] = useState<string | null>(null);
  const enabled = canRead && Boolean(token) && Boolean(companyId);
  const lookup = (scope: "company" | "establishment", route: string) => ({
    queryKey: ["montar", scope, scope === "company" ? companyId : establishmentId, route],
    queryFn: () => adminApi.lookup(token!, scope, scope === "company" ? companyId : establishmentId, route),
    enabled: enabled && (scope === "company" || Boolean(establishmentId)),
  });
  const categories = useQuery(lookup("company", "categories"));
  const products = useQuery(lookup("company", "products"));
  const sizes = useQuery(lookup("company", "product-sizes"));
  const groups = useQuery(lookup("company", "option-groups"));
  const links = useQuery(lookup("company", "product-option-groups"));
  const prices = useQuery(lookup("establishment", "prices"));
  const menus = useQuery(lookup("establishment", "menus"));
  const menuItems = useQuery(lookup("establishment", "menu-items"));
  const all = [categories, products, sizes, groups, links, prices, menus, menuItems];
  const loading = all.some(query => query.isPending && query.fetchStatus !== "idle");
  const failed = all.find(query => query.isError);
  const now = nowIso();

  const grouped = useMemo(() => groupByCategory(categories.data ?? [], products.data ?? [], search),
    [categories.data, products.data, search]);
  const visible = grouped.filter(group => categoryId === null || group.id === categoryId);
  const opened = (products.data ?? []).find(product => product.id === openId) ?? null;

  return <PermissionGuard permissions={permissions} required="catalog.read"
    fallback={<Alert severity="warning">Você não tem permissão para ver o catálogo.</Alert>}>
    <PageHeader title="Montar cardápio"
      description="Escolha uma categoria, abra o produto e ajuste descrição, tamanhos, preços, perguntas e cardápios no mesmo lugar."
      actions={<Box sx={{ minWidth: 160 }}>
        <SelectField label="Canal dos preços" value={channel} required
          onChange={value => setChannel(value as Channel)}
          options={[{ value: "salon", label: "Salão" }, { value: "delivery", label: "Delivery" }]} />
      </Box>} />
    {loading && <LoadingState />}
    {failed && <ErrorState message="Não foi possível carregar o catálogo." onRetry={() => all.forEach(query => void query.refetch())} />}
    {!loading && !failed && <Box sx={{ display: "grid", gap: 2, gridTemplateColumns: { xs: "1fr", md: "240px 1fr" } }}>
      <Stack spacing={0.5} component="nav" aria-label="Categorias">
        <Button color={categoryId === null ? "primary" : "inherit"} variant={categoryId === null ? "contained" : "text"}
          onClick={() => setCategoryId(null)} sx={{ justifyContent: "space-between" }}>
          <span>Todas</span><span>{grouped.reduce((sum, group) => sum + group.products.length, 0)}</span>
        </Button>
        {grouped.map(group => <Button key={group.id} color={categoryId === group.id ? "primary" : "inherit"}
          variant={categoryId === group.id ? "contained" : "text"} onClick={() => setCategoryId(group.id)}
          sx={{ justifyContent: "space-between" }}>
          <span>{group.name}</span><span>{group.products.length}</span>
        </Button>)}
      </Stack>
      <Box>
        <TextField label="Buscar produto" value={search} onChange={event => setSearch(event.target.value)} size="small"
          fullWidth sx={{ mb: 2 }} />
        {visible.every(group => group.products.length === 0)
          ? <EmptyState title="Nenhum produto" description="Ajuste a busca ou cadastre produtos em Catálogo › Produtos." />
          : visible.map(group => group.products.length > 0 && <Box key={group.id} sx={{ mb: 3 }}>
            <Typography component="h2" sx={{ fontWeight: 600, fontSize: 16, mb: 1 }}>{group.name}</Typography>
            <Box sx={{ display: "grid", gap: 1.5, gridTemplateColumns: "repeat(auto-fill,minmax(240px,1fr))" }}>
              {group.products.map(product => <ProductCard key={product.id} product={product} channel={channel} now={now}
                sizes={sizes.data ?? []} prices={prices.data ?? []} menus={menus.data ?? []}
                menuItems={menuItems.data ?? []} onOpen={() => setOpenId(product.id)} />)}
            </Box>
          </Box>)}
      </Box>
    </Box>}
    {opened && token && <ProductEditor product={opened} channel={channel} now={now} token={token} companyId={companyId}
      establishmentId={establishmentId} permissions={permissions} sizes={sizes.data ?? []} prices={prices.data ?? []}
      groups={groups.data ?? []} links={links.data ?? []} menus={menus.data ?? []} menuItems={menuItems.data ?? []}
      onClose={() => setOpenId(null)} />}
  </PermissionGuard>;
}

function ProductEditor({ product, channel, now, token, companyId, establishmentId, permissions, sizes, prices, groups,
  links, menus, menuItems, onClose }: {
  product: ResourceRow; channel: Channel; now: string; token: string; companyId: string; establishmentId: string;
  permissions: string[]; sizes: ResourceRow[]; prices: ResourceRow[]; groups: ResourceRow[]; links: ResourceRow[];
  menus: ResourceRow[]; menuItems: ResourceRow[]; onClose: () => void;
}) {
  const client = useQueryClient();
  const canWrite = permissions.includes("catalog.write");
  const canPrice = permissions.includes("prices.write");
  const canMenu = permissions.includes("menus.write");
  const [description, setDescription] = useState(text(product, "description"));
  const [composition, setComposition] = useState(text(product, "composition"));
  const [newSize, setNewSize] = useState("");
  const [newSizeCents, setNewSizeCents] = useState<number | null>(null);
  const [singleCents, setSingleCents] = useState<number | null>(null);
  const [newGroup, setNewGroup] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const lines = sizeLines(sizes, prices, product.id, channel, now);
  const single = priceSummary([], prices, product.id, channel, now);
  const questions = productQuestions(links, groups, product.id);
  const linked = new Set(questions.map(entry => entry.link.option_group_id));

  async function run(action: () => Promise<unknown>) {
    setBusy(true); setError("");
    try {
      await action();
      await client.invalidateQueries({ queryKey: ["montar"] });
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "Não foi possível concluir.");
    } finally { setBusy(false); }
  }
  const putPrice = async (sizeId: string | null, cents: number) => {
    const current = prices.find(price => price.product_id === product.id && (price.size_id ?? null) === sizeId &&
      price.channel === channel && price.active !== false && text(price, "valid_from") <= now &&
      (!text(price, "valid_until") || now < text(price, "valid_until")));
    const body = { product_id: product.id, ...(sizeId ? { size_id: sizeId } : {}), channel,
      valid_from: current ? text(current, "valid_from") : nowIso(), amount_cents: cents, active: true,
      ...(current && text(current, "valid_until") ? { valid_until: text(current, "valid_until") } : {}) };
    if (current) await adminApi.update(token, "establishment", establishmentId, "prices", current.id, body, Number(current.version));
    else await adminApi.create(token, "establishment", establishmentId, "prices", body);
  };

  return <Dialog open onClose={busy ? undefined : onClose} fullWidth maxWidth="md" aria-labelledby="montar-produto">
    <DialogTitle id="montar-produto" sx={{ fontWeight: 600 }}>{text(product, "description")}</DialogTitle>
    <DialogContent dividers>
      {error && <Alert severity="error" sx={{ mb: 2 }}>{error}</Alert>}
      <Stack spacing={3}>
        <Section title="Descrição e composição">
          <TextField label="Descrição" value={description} onChange={event => setDescription(event.target.value)}
            disabled={!canWrite} inputProps={{ maxLength: 160 }} fullWidth size="small" />
          <TextField label="Composição" value={composition} onChange={event => setComposition(event.target.value)}
            disabled={!canWrite} multiline minRows={2} inputProps={{ maxLength: 500 }} fullWidth
            helperText="Mostrada ao cliente no cardápio digital." />
          {canWrite && <Button variant="outlined" disabled={busy} sx={{ alignSelf: "flex-start" }}
            onClick={() => void run(() => adminApi.update(token, "company", companyId, "products", product.id, {
              code: text(product, "code"), description: description.trim(), category_id: text(product, "category_id"),
              unit_id: text(product, "unit_id"), requires_preparation: product.requires_preparation === true,
              composition: composition.trim(), active: product.active !== false,
            }, Number(product.version)))}>Salvar descrição</Button>}
        </Section>
        <Section title={`Tamanhos e preços (${channel === "salon" ? "salão" : "delivery"})`}>
          {lines.length === 0 && <>
            <Typography color="text.secondary" sx={{ fontSize: 14 }}>
              Produto sem tamanhos: vale um preço único. Cadastre tamanhos abaixo para vender em Pequena, Grande etc.</Typography>
            {canPrice && <Stack direction="row" spacing={1} alignItems="flex-end">
              <Box sx={{ width: 200 }}><CurrencyField label="Preço único" value={singleCents ?? single.cents}
                onChange={setSingleCents} /></Box>
              <Button variant="outlined" disabled={busy || singleCents === null}
                onClick={() => void run(() => putPrice(null, singleCents as number))}>Salvar preço</Button>
            </Stack>}
          </>}
          {lines.map(line => <SizeRow key={line.size.id} name={text(line.size, "name")}
            cents={line.price ? Number(line.price.amount_cents) : null} disabled={busy || !canPrice}
            canRemove={canWrite}
            onSave={cents => void run(() => putPrice(line.size.id, cents))}
            onRemove={() => void run(() => adminApi.remove(token, "company", companyId, "product-sizes", line.size.id,
              Number(line.size.version)))} />)}
          {canWrite && canPrice && <Stack direction="row" spacing={1} alignItems="flex-end" useFlexGap flexWrap="wrap">
            <TextField label="Novo tamanho" value={newSize} onChange={event => setNewSize(event.target.value)} size="small"
              inputProps={{ maxLength: 40 }} />
            <Box sx={{ width: 180 }}><CurrencyField label="Preço" value={newSizeCents} onChange={setNewSizeCents} /></Box>
            <Button variant="outlined" disabled={busy || newSize.trim() === "" || newSizeCents === null}
              onClick={() => void run(async () => {
                const size = await adminApi.create(token, "company", companyId, "product-sizes", {
                  product_id: product.id, name: newSize.trim(), position: lines.length + 1 });
                await putPrice(size.id, newSizeCents as number);
                setNewSize(""); setNewSizeCents(null);
              })}>Adicionar tamanho</Button>
          </Stack>}
        </Section>
        <Section title="Perguntas do produto">
          {questions.length === 0 && <Typography color="text.secondary" sx={{ fontSize: 14 }}>Nenhuma pergunta vinculada.</Typography>}
          {questions.map(({ link, group }) => <Stack key={link.id} direction="row" alignItems="center" spacing={1}>
            <Typography sx={{ flex: 1 }}>{group ? text(group, "description") || text(group, "name") : "Pergunta removida"}</Typography>
            {canWrite && <IconButton size="small" aria-label="Desvincular pergunta" disabled={busy} color="error"
              onClick={() => void run(() => adminApi.remove(token, "company", companyId, "product-option-groups", link.id,
                Number(link.version)))}><DeleteOutlineRounded fontSize="small" /></IconButton>}
          </Stack>)}
          {canWrite && <Stack direction="row" spacing={1} alignItems="flex-end">
            <Box sx={{ flex: 1, maxWidth: 360 }}><SelectField label="Vincular pergunta" value={newGroup} onChange={setNewGroup}
              options={groups.filter(group => !linked.has(group.id)).map(group => ({
                value: group.id, label: text(group, "description") || text(group, "name") || group.id }))} /></Box>
            <Button variant="outlined" disabled={busy || newGroup === ""}
              onClick={() => void run(async () => {
                await adminApi.create(token, "company", companyId, "product-option-groups", {
                  product_id: product.id, option_group_id: newGroup, position: questions.length + 1 });
                setNewGroup("");
              })}>Vincular</Button>
          </Stack>}
        </Section>
        <Section title="Cardápios e canais">
          {menus.length === 0 && <Typography color="text.secondary" sx={{ fontSize: 14 }}>Nenhum cardápio cadastrado nesta filial.</Typography>}
          {menus.map(menu => {
            const entry = menuEntry(menuItems, menu.id, product.id);
            return <FormControlLabel key={menu.id} disabled={busy || !canMenu} label={`${text(menu, "name")} (${
              menu.channel === "delivery" ? "delivery" : "salão"})`}
              control={<Switch checked={entry !== null} onChange={(_, checked) => void run(() => checked
                ? adminApi.create(token, "establishment", establishmentId, "menu-items", {
                  menu_id: menu.id, product_id: product.id, position: 0 })
                : adminApi.remove(token, "establishment", establishmentId, "menu-items", (entry as ResourceRow).id,
                  Number((entry as ResourceRow).version)))} />} />;
          })}
        </Section>
      </Stack>
    </DialogContent>
    <DialogActions sx={{ p: 2 }}>
      {busy && <CircularProgress size={20} />}
      <Button onClick={onClose} disabled={busy}>Fechar</Button>
    </DialogActions>
  </Dialog>;
}

function Section({ title, children }: { title: string; children: React.ReactNode }) {
  return <Box component="section">
    <Typography component="h3" sx={{ fontWeight: 600, fontSize: 15, mb: 1 }}>{title}</Typography>
    <Divider sx={{ mb: 1.5 }} />
    <Stack spacing={1.25}>{children}</Stack>
  </Box>;
}

function SizeRow({ name, cents, disabled, canRemove, onSave, onRemove }: {
  name: string; cents: number | null; disabled: boolean; canRemove: boolean; onSave: (cents: number) => void; onRemove: () => void;
}) {
  const [value, setValue] = useState<number | null>(cents);
  return <Stack direction="row" spacing={1} alignItems="flex-end">
    <Typography sx={{ width: 160, pb: 1 }}>{name}</Typography>
    <Box sx={{ width: 180 }}><CurrencyField label="Preço" value={value} onChange={setValue} disabled={disabled} /></Box>
    <Button variant="outlined" disabled={disabled || value === null || value === cents} onClick={() => onSave(value as number)}>
      Salvar preço</Button>
    {canRemove && <IconButton aria-label={`Remover tamanho ${name}`} color="error" disabled={disabled}
      onClick={onRemove}><DeleteOutlineRounded fontSize="small" /></IconButton>}
  </Stack>;
}
