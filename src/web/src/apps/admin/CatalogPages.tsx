import { useMemo, useState } from "react";
import type { ReactElement } from "react";
import { Alert, Box, Button, Chip, List, ListItemButton, ListItemText, ListSubheader, Typography } from "@mui/material";
import ArrowForwardRounded from "@mui/icons-material/ArrowForwardRounded";
import DeleteOutlineRounded from "@mui/icons-material/DeleteOutlineRounded";
import EditRounded from "@mui/icons-material/EditRounded";
import AddRounded from "@mui/icons-material/AddRounded";
import MenuBookRounded from "@mui/icons-material/MenuBookRounded";
import RestaurantMenuRounded from "@mui/icons-material/RestaurantMenuRounded";
import SellRounded from "@mui/icons-material/SellRounded";
import SettingsRounded from "@mui/icons-material/SettingsRounded";
import { useQueryClient } from "@tanstack/react-query";
import { Link as RouterLink, useSearchParams } from "react-router-dom";
import { ApiError } from "../../shared/api/client";
import type { ResourceRow } from "../../shared/api/admin";
import { ConfirmDialog } from "../../shared/components/admin/forms";
import { DataGrid } from "../../shared/components/admin/DataGrid";
import type { Column } from "../../shared/components/admin/DataGrid";
import { EmptyState, PageHeader, PermissionGuard, RowAction } from "../../shared/components/admin/primitives";
import { useOperationsAuth } from "../operations/AuthContext";
import { adminApi } from "./adminApi";
import { text, useCatalogLookup } from "./catalogData";
import { priceSummary } from "./montarCardapio";
import { ProductImagesPage } from "./ProductImagesPage";
import { QuestionDrawer } from "./QuestionDrawer";
import { ResourcePage } from "./ResourcePage";
import { findResource } from "./resources";

type Tone = "success" | "warning" | "info" | "neutral";

const toneColor: Record<Tone, string> = {
  success: "success.main", warning: "warning.main", info: "info.main", neutral: "text.secondary",
};

const areas: Array<{ label: string; description: string; path: string; permission: string; icon: ReactElement; tone: Tone }> = [
  { label: "Produtos", description: "Cadastro, preços e personalização", path: "/admin/catalogo/produtos",
    permission: "catalog", icon: <RestaurantMenuRounded fontSize="small" />, tone: "success" },
  { label: "Cardápios", description: "Montagem, canais e disponibilidade", path: "/admin/catalogo/cardapios",
    permission: "menus", icon: <MenuBookRounded fontSize="small" />, tone: "info" },
  { label: "Preços", description: "Por filial, tamanho e canal", path: "/admin/catalogo/precos",
    permission: "prices", icon: <SellRounded fontSize="small" />, tone: "warning" },
  { label: "Configurações", description: "Categorias, unidades e perguntas", path: "/admin/catalogo/configuracoes",
    permission: "catalog", icon: <SettingsRounded fontSize="small" />, tone: "neutral" },
];

function Indicator({ label, value, hint, to, tone }: { label: string; value: number | null; hint: string; to?: string; tone: Tone }) {
  const attention = tone === "warning" && (value ?? 0) > 0;
  const content = <>
    <Typography sx={{ fontSize: 28, fontWeight: 700, lineHeight: 1.1, color: attention ? "warning.main" : "text.primary" }}>
      {value === null ? "…" : value}</Typography>
    <Typography sx={{ fontWeight: 600, fontSize: 13.5 }}>{label}</Typography>
    <Typography color="text.secondary" sx={{ fontSize: 12.5 }}>{hint}</Typography>
  </>;
  const sx = (theme: import("@mui/material/styles").Theme) => ({
    display: "block", p: 2, borderRadius: 2, border: `1px solid ${attention ? theme.palette.warning.main : theme.palette.divider}`,
    borderLeft: `4px solid ${attention ? theme.palette.warning.main : theme.palette.primary.main}`,
    backgroundColor: theme.palette.background.paper, color: "inherit", textDecoration: "none",
    transition: "box-shadow 160ms, transform 160ms",
    "&:hover, &:focus-visible": to ? { boxShadow: theme.shadows[2], outline: "none" } : {},
    "@media (prefers-reduced-motion: reduce)": { transition: "none" },
  });
  return to ? <Box component={RouterLink} to={to} sx={sx}>{content}</Box> : <Box sx={sx}>{content}</Box>;
}

/** Central operacional do catálogo: indicadores calculados dos cadastros reais e atalhos para as quatro áreas. */
export function CatalogHomePage() {
  const permissions = useOperationsAuth().contexts?.permissions ?? [];
  const can = (permission: string) => permissions.includes(`${permission}.read`);
  const canCatalog = can("catalog");
  const products = useCatalogLookup("products", canCatalog);
  const sizes = useCatalogLookup("product-sizes", canCatalog);
  const groups = useCatalogLookup("option-groups", canCatalog);
  const groupItems = useCatalogLookup("option-group-items", canCatalog);
  const prices = useCatalogLookup("prices", can("prices"));
  const menus = useCatalogLookup("menus", can("menus"));
  const menuItems = useCatalogLookup("menu-items", can("menus"));
  const availability = useCatalogLookup("product-availability", can("availability"));

  const now = new Date().toISOString().slice(0, 19) + "Z";
  const stats = useMemo(() => {
    const list = products.data ?? [];
    const inMenu = new Set((menuItems.data ?? []).filter(row => row.active !== false).map(row => String(row.product_id)));
    const noPrice = prices.data ? list.filter(product => ["salon", "delivery"].every(channel =>
      priceSummary(sizes.data ?? [], prices.data ?? [], product.id, channel as "salon" | "delivery", now).cents === null)).length : null;
    const attention = list.flatMap(product => {
      const issues: string[] = [];
      if (prices.data && ["salon", "delivery"].every(channel =>
        priceSummary(sizes.data ?? [], prices.data ?? [], product.id, channel as "salon" | "delivery", now).cents === null)) issues.push("Sem preço vigente");
      if (menuItems.data && !inMenu.has(product.id)) issues.push("Fora dos cardápios");
      return issues.length > 0 ? [{ product, issues }] : [];
    });
    return {
      attention,
      active: products.data ? list.length : null,
      noPrice,
      outOfMenu: menuItems.data && products.data ? list.filter(product => !inMenu.has(product.id)).length : null,
      unavailable: availability.data ? availability.data.filter(row => row.available === false).length : null,
      emptyQuestions: groups.data && groupItems.data
        ? groups.data.filter(group => !groupItems.data!.some(item => item.option_group_id === group.id)).length : null,
    };
  }, [products.data, sizes.data, prices.data, menuItems.data, availability.data, groups.data, groupItems.data, now]);

  const visible = areas.filter(area => can(area.permission));
  return <>
    <PageHeader title="Gerenciamento do catálogo" description="Visão operacional do que está pronto e do que precisa de atenção." />
    {visible.length === 0 && <EmptyState title="Sem acesso" description="Seu perfil não consulta o catálogo." />}
    <Box sx={{ display: "grid", gap: 1.5, mb: 3, gridTemplateColumns: { xs: "1fr 1fr", md: "repeat(3, 1fr)", lg: "repeat(6, 1fr)" } }}>
      {canCatalog && <Indicator label="Produtos ativos" value={stats.active} hint="Cadastrados na empresa" tone="success" to="/admin/catalogo/produtos" />}
      {can("menus") && <Indicator label="Cardápios" value={menus.data ? menus.data.length : null} hint="Nesta filial" tone="info" to="/admin/catalogo/cardapios" />}
      {can("prices") && <Indicator label="Sem preço vigente" value={stats.noPrice} hint="Nenhum canal com preço" tone="warning" to="/admin/catalogo/precos" />}
      {can("menus") && <Indicator label="Fora dos cardápios" value={stats.outOfMenu} hint="Não aparecem a quem pede" tone="warning" to="/admin/catalogo/cardapios" />}
      {can("availability") && <Indicator label="Indisponíveis" value={stats.unavailable} hint="Desligados nesta filial" tone="warning"
        to="/admin/catalogo/configuracoes?aba=disponibilidade" />}
      {canCatalog && <Indicator label="Perguntas sem opções" value={stats.emptyQuestions} hint="Precisam de respostas" tone="warning"
        to="/admin/catalogo/configuracoes?aba=perguntas" />}
    </Box>
    <Box sx={{ display: "grid", gap: 1.5, gridTemplateColumns: { xs: "1fr", sm: "repeat(2, minmax(0, 1fr))", lg: "repeat(4, minmax(0, 1fr))" } }}>
      {visible.map(area => <Box key={area.path} component={RouterLink} to={area.path}
        sx={theme => ({ display: "flex", alignItems: "center", gap: 1.5, p: 1.5, borderRadius: 2,
          border: `1px solid ${theme.palette.divider}`, backgroundColor: "background.paper", color: "inherit", textDecoration: "none",
          transition: "border-color 160ms, box-shadow 160ms",
          "&:hover, &:focus-visible": { borderColor: theme.palette.primary.main, boxShadow: theme.shadows[1], outline: "none" },
          "@media (prefers-reduced-motion: reduce)": { transition: "none" } })}>
        <Box sx={{ width: 36, height: 36, borderRadius: 1.5, display: "grid", placeItems: "center", flex: "none",
          color: toneColor[area.tone], backgroundColor: "action.hover" }}>{area.icon}</Box>
        <Box sx={{ flex: 1, minWidth: 0 }}>
          <Typography sx={{ fontWeight: 600, fontSize: 14.5 }}>{area.label}</Typography>
          <Typography color="text.secondary" noWrap sx={{ fontSize: 12.5 }}>{area.description}</Typography>
        </Box>
        <ArrowForwardRounded sx={{ fontSize: 18, color: "text.secondary" }} />
      </Box>)}
    </Box>
    {canCatalog && <Box component="section" aria-label="Produtos que precisam de atenção" sx={{ mt: 3, border: 1, borderColor: "divider",
      borderRadius: 2, backgroundColor: "background.paper", overflow: "hidden" }}>
      <Box sx={{ px: 2, py: 1.25, borderBottom: 1, borderColor: "divider" }}>
        <Typography component="h2" sx={{ fontWeight: 600, fontSize: 14.5 }}>Precisam de atenção</Typography>
      </Box>
      {stats.attention.length === 0
        ? <Typography color="text.secondary" sx={{ p: 2, fontSize: 13.5 }}>
          {products.data && menuItems.data ? "Nenhuma pendência encontrada nos produtos." : "Carregando…"}</Typography>
        : stats.attention.slice(0, 8).map(({ product, issues }) => <Box key={product.id} sx={{ display: "flex", alignItems: "center",
          gap: 1, px: 2, py: 1, borderTop: 1, borderColor: "divider", flexWrap: "wrap" }}>
          <Typography sx={{ flex: 1, minWidth: 160, fontSize: 13.5, fontWeight: 600 }}>{text(product, "description")}</Typography>
          {issues.map(issue => <Chip key={issue} size="small" color="warning" variant="outlined" label={issue} />)}
        </Box>)}
      {stats.attention.length > 8 && <Typography color="text.secondary" sx={{ px: 2, py: 1, fontSize: 12.5, borderTop: 1, borderColor: "divider" }}>
        e mais {stats.attention.length - 8} produto(s). Abra Produtos ou Cardápios para resolver.</Typography>}
    </Box>}
  </>;
}

/** Manutenção centralizada de perguntas e opções: a mesma edição (QuestionDrawer) usada no editor do produto. */
function QuestionsPage() {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const companyId = auth.selected?.company.id ?? "";
  const permissions = auth.contexts?.permissions ?? [];
  const client = useQueryClient();
  const groups = useCatalogLookup("option-groups");
  const items = useCatalogLookup("option-group-items");
  const links = useCatalogLookup("product-option-groups");
  const [drawer, setDrawer] = useState<{ groupId: string | null } | null>(null);
  const [deleting, setDeleting] = useState<ResourceRow | null>(null);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const [busy, setBusy] = useState(false);

  const columns: Column<ResourceRow>[] = [
    { key: "question", header: "Pergunta", render: row => <Box component="span" sx={{ fontWeight: 600 }}>{text(row, "question")}</Box>,
      value: row => text(row, "question") },
    { key: "options", header: "Opções", minWidth: 240, sortable: false,
      value: row => (items.data ?? []).filter(item => item.option_group_id === row.id).map(item => text(item, "description")).join(" · "),
      render: row => {
        const list = (items.data ?? []).filter(item => item.option_group_id === row.id).map(item => text(item, "description"));
        return list.length > 0 ? list.join(" · ") : <Chip size="small" color="warning" variant="outlined" label="Sem opções" />;
      } },
    { key: "products", header: "Produtos", width: 110, align: "right",
      value: row => new Set((links.data ?? []).filter(link => link.option_group_id === row.id).map(link => link.product_id)).size,
      render: row => new Set((links.data ?? []).filter(link => link.option_group_id === row.id).map(link => link.product_id)).size },
    { key: "answers", header: "Respostas", width: 120, render: row => `${row.min_answers ?? 0} a ${row.max_answers ?? 1}`,
      value: row => `${row.min_answers ?? 0} a ${row.max_answers ?? 1}` },
  ];

  async function confirmDelete() {
    if (!deleting) return;
    setBusy(true); setError("");
    try {
      await adminApi.remove(token, "company", companyId, "option-groups", deleting.id, Number(deleting.version ?? 1));
      setDeleting(null); setNotice("Pergunta excluída.");
      await client.invalidateQueries({ queryKey: ["catalog"] });
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : "Não foi possível excluir.");
    } finally { setBusy(false); }
  }

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <PageHeader title="Perguntas e opções de resposta"
      description="Perguntas reutilizáveis (ponto da carne, adicionais) e suas opções. Podem ser vinculadas a vários produtos."
      actions={<PermissionGuard permissions={permissions} required="catalog.write">
        <Button variant="contained" startIcon={<AddRounded />} onClick={() => setDrawer({ groupId: null })}>Nova pergunta</Button>
      </PermissionGuard>} />
    {notice && <Alert severity="success" role="status" onClose={() => setNotice("")} sx={{ mb: 2 }}>{notice}</Alert>}
    <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0, border: 1, borderColor: "divider",
      borderRadius: 1.5, backgroundColor: "background.paper", overflow: "hidden" }}>
      <DataGrid columns={columns} rows={groups.data ?? []} getKey={row => row.id} loading={groups.isPending}
        error={groups.error instanceof Error ? groups.error.message : null} onRetry={() => void groups.refetch()}
        emptyTitle="Nenhuma pergunta cadastrada" emptyDescription="Use “Nova pergunta” para começar."
        rowActions={row => <PermissionGuard permissions={permissions} required="catalog.write">
          <RowAction label="Editar pergunta" icon={<EditRounded />} onClick={() => setDrawer({ groupId: row.id })} />
          <RowAction label="Excluir pergunta" tone="danger" icon={<DeleteOutlineRounded />}
            onClick={() => { setError(""); setDeleting(row); }} />
        </PermissionGuard>} />
    </Box>
    {drawer && <QuestionDrawer groupId={drawer.groupId} onClose={() => setDrawer(null)}
      onSaved={() => { setDrawer(null); setNotice("Pergunta salva."); }} />}
    <ConfirmDialog open={deleting !== null} busy={busy} error={error} title="Excluir pergunta?" confirmLabel="Excluir"
      message="A pergunta e suas opções serão removidas. Se estiver vinculada a produtos, o servidor recusará a exclusão."
      onClose={() => setDeleting(null)} onConfirm={() => void confirmDelete()} />
  </Box>;
}

const groupsNav: Array<{ title: string; items: Array<{ key: string; label: string; permission: string; resource?: string }> }> = [
  { title: "Cadastros básicos", items: [
    { key: "categorias", label: "Categorias", permission: "catalog", resource: "categories" },
    { key: "unidades", label: "Unidades", permission: "catalog", resource: "units" }] },
  { title: "Personalização", items: [
    { key: "perguntas", label: "Perguntas e opções", permission: "catalog" }] },
  { title: "Operação", items: [
    { key: "regioes", label: "Regiões de entrega", permission: "delivery_zones", resource: "delivery-zones" },
    { key: "disponibilidade", label: "Disponibilidade", permission: "availability", resource: "product-availability" }] },
  { title: "Recursos", items: [
    { key: "imagens", label: "Imagens", permission: "catalog" }] },
];

/** Cadastros de apoio do catálogo em navegação vertical agrupada; a seção fica na URL (?aba=). */
export function CatalogSettingsPage() {
  const permissions = useOperationsAuth().contexts?.permissions ?? [];
  const [params, setParams] = useSearchParams();
  const allowedGroups = useMemo(() => groupsNav
    .map(group => ({ ...group, items: group.items.filter(item => permissions.includes(`${item.permission}.read`)) }))
    .filter(group => group.items.length > 0), [permissions]);
  const all = allowedGroups.flatMap(group => group.items);
  // "opcoes" era uma aba própria; agora vive junto das perguntas.
  const requested = params.get("aba") === "opcoes" ? "perguntas" : params.get("aba");
  const current = all.find(item => item.key === requested) ?? all[0];
  if (!current) return <EmptyState title="Sem acesso" description="Seu perfil não consulta as configurações do catálogo." />;
  return <Box sx={{ display: "grid", gap: 3, flex: 1, minHeight: 0, gridTemplateColumns: { xs: "1fr", md: "220px minmax(0, 1fr)" } }}>
    <List component="nav" aria-label="Configurações do catálogo" dense sx={{ alignSelf: "start", border: 1, borderColor: "divider",
      borderRadius: 2, backgroundColor: "background.paper", py: 0.5 }}>
      {allowedGroups.map(group => <li key={group.title}>
        <List disablePadding subheader={<ListSubheader sx={{ lineHeight: "30px", fontSize: 11.5, textTransform: "uppercase",
          letterSpacing: "0.05em", backgroundColor: "transparent" }}>{group.title}</ListSubheader>}>
          {group.items.map(item => <ListItemButton key={item.key} selected={item.key === current.key}
            onClick={() => setParams({ aba: item.key }, { replace: true })}
            sx={{ mx: 0.75, borderRadius: 1, transition: "background-color 160ms",
              "@media (prefers-reduced-motion: reduce)": { transition: "none" } }}>
            <ListItemText primary={item.label} primaryTypographyProps={{ fontSize: 13.5, fontWeight: item.key === current.key ? 600 : 400 }} />
          </ListItemButton>)}
        </List>
      </li>)}
    </List>
    <Box sx={{ display: "flex", flexDirection: "column", minHeight: 0, minWidth: 0 }}>
      {current.key === "perguntas" ? <QuestionsPage />
        : current.resource ? <ResourcePage key={current.key} def={findResource(current.resource)} />
          : <ProductImagesPage key={current.key} />}
    </Box>
  </Box>;
}
