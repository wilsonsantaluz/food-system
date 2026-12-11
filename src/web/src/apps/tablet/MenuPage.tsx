import Box from "@mui/material/Box";
import Button from "@mui/material/Button";
import ButtonBase from "@mui/material/ButtonBase";
import useMediaQuery from "@mui/material/useMediaQuery";
import Card from "@mui/material/Card";
import CardActionArea from "@mui/material/CardActionArea";
import CardContent from "@mui/material/CardContent";
import Chip from "@mui/material/Chip";
import InputAdornment from "@mui/material/InputAdornment";
import Skeleton from "@mui/material/Skeleton";
import Stack from "@mui/material/Stack";
import TextField from "@mui/material/TextField";
import Typography from "@mui/material/Typography";
import Alert from "@mui/material/Alert";
import Paper from "@mui/material/Paper";
import Snackbar from "@mui/material/Snackbar";
import RestaurantIcon from "@mui/icons-material/Restaurant";
import SearchIcon from "@mui/icons-material/Search";
import SearchOffIcon from "@mui/icons-material/SearchOff";
import ShoppingBagIcon from "@mui/icons-material/ShoppingBag";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { useEffect, useState } from "react";
import type { ReactNode } from "react";
import { orderBlocker } from "../../features/cart/api";
import { useCart } from "../../features/cart/CartContext";
import { canOrder, menuQueryKey, menuSections, optionRule, priceCaption } from "../../features/menu/api";
import type { TabletMenu, TabletMenuApi, TabletMenuItem, TabletOptionGroup } from "../../features/menu/api";
import { useActivity } from "../../features/pwa/updatePolicy";
import { ApiError, formatCents } from "../../shared/api/client";
import { categoryIcon } from "./categoryIcons";
import { tabletHeaderHeight } from "./TabletShell";
import { ProductDialog } from "./ProductDialog";
import { ProductPhoto } from "./ProductPhoto";
import { terminalQueryKey } from "./queryKeys";

/** Cardápio da mesa: busca o menu do salão vigente e reage a credencial revogada (volta ao pareamento). */
export function MenuPage({ menuApi }: { menuApi: TabletMenuApi }) {
  const queryClient = useQueryClient();
  const cart = useCart();
  const [added, setAdded] = useState("");
  const [category, setCategory] = useState<string | null>(null);
  const [search, setSearch] = useState("");
  const [selected, setSelected] = useState<TabletMenuItem | null>(null);
  // Preço e disponibilidade mudam no Desktop: o cardápio é reconsultado a cada minuto e ao voltar o foco.
  const menu = useQuery({
    queryKey: menuQueryKey,
    queryFn: ({ signal }) => menuApi.menu(signal),
    refetchInterval: 60_000,
    retry: (count, error) => error instanceof ApiError && error.status === 0 && count < 2,
  });
  const denied = menu.error instanceof ApiError && menu.error.status === 401;
  useEffect(() => {
    if (denied) void queryClient.invalidateQueries({ queryKey: terminalQueryKey });
  }, [denied, queryClient]);
  useActivity("menu-detail", selected !== null);

  if (menu.isPending) return <MenuLoading />;
  if (menu.isError && !menu.data) {
    const offline = menu.error instanceof ApiError && menu.error.status === 0;
    return <MenuMessage tone="error" title={offline ? "Sem conexão com o servidor" : "Não foi possível abrir o cardápio"}
      action={<Button variant="contained" size="large" onClick={() => void menu.refetch()}>Tentar novamente</Button>}>
      {offline ? "Verifique a rede Wi-Fi do restaurante. O tablet tenta reconectar sozinho." : menu.error.message}
    </MenuMessage>;
  }
  // Item aberto que saiu do cardápio (indisponível ou sem preço) é atualizado ou fechado na reconsulta.
  const current = selected ? menu.data.items.find(item => item.product_id === selected.product_id) ?? null : null;
  const attendanceId = cart.attendance?.id ?? null;
  return <Box>
    {cart.notice && <Alert severity="success" onClose={cart.clearNotice} sx={{ maxWidth: 1280, mx: "auto", mb: 2 }}>
      {cart.notice}</Alert>}
    <MenuView menu={menu.data} category={category} search={search} onCategory={setCategory}
      onSearch={setSearch} onSelect={setSelected} />
    {selected && <ProductDialog item={current ?? { ...selected, available: false, amount_cents: null }}
      menuApi={menuApi} blocked={orderBlocker(cart.attendance, cart.selfOpen, cart.codeRequired)}
      onClose={() => setSelected(null)}
      onConfirm={line => {
        if (attendanceId === null && !cart.selfOpen && !cart.codeRequired) return;
        cart.dispatch({ type: "add", line, attendanceId });
        setSelected(null);
        setAdded(`${line.quantity}× ${line.description} adicionado ao pedido`);
      }} />}
    <Snackbar open={added !== ""} autoHideDuration={2500} onClose={() => setAdded("")} message={added}
      anchorOrigin={{ vertical: "top", horizontal: "center" }} />
  </Box>;
}

/** Atalho fixo para o carrinho enquanto houver itens (acima da navegação inferior). */
export function CartBar({ count, totalCents, onOpen }: { count: number; totalCents: number; onOpen: () => void }) {
  if (count === 0) return null;
  return <Paper elevation={6} sx={{ position: "fixed", left: 16, right: 16, bottom: 72, zIndex: 3, maxWidth: 720,
    mx: "auto", borderRadius: 3 }}>
    <Button fullWidth size="large" variant="contained" onClick={onOpen} startIcon={<ShoppingBagIcon />}
      sx={{ minHeight: 60, fontSize: 18, justifyContent: "space-between", px: 3 }}>
      <span>Ver pedido · {count} {count === 1 ? "item" : "itens"}</span>
      <span>{formatCents(totalCents)}</span>
    </Button>
  </Paper>;
}

/** Conteúdo do cardápio (sem busca de dados): categorias na lateral (chips no celular), busca e cartões. */
export function MenuView({ menu, category, search, onCategory, onSearch, onSelect, stickyOffset = tabletHeaderHeight }: {
  menu: TabletMenu; category: string | null; search: string;
  onCategory: (category: string | null) => void; onSearch: (text: string) => void;
  onSelect: (item: TabletMenuItem) => void;
  /** Distância do topo onde as categorias ficam fixas; fora do tablet (prévia do admin) não há cabeçalho. */
  stickyOffset?: number;
}) {
  const wide = useMediaQuery("(min-width:600px)");
  if (menu.items.length === 0)
    return <MenuMessage tone="empty" title="Cardápio indisponível no momento">
      Nenhum produto está disponível para esta mesa agora. Chame um atendente.
    </MenuMessage>;
  const sections = menuSections(menu, category, search);
  const names = [null, ...menu.categories];
  const list = <Box sx={{ flex: 1, minWidth: 0, maxWidth: 1100 }}>
    <TextField value={search} onChange={event => onSearch(event.target.value)} placeholder="Buscar no cardápio"
      type="search" autoComplete="off" fullWidth size="small" sx={{ mb: 2 }}
      slotProps={{
        htmlInput: { "aria-label": "Buscar no cardápio", maxLength: 60 },
        input: { startAdornment: <InputAdornment position="start"><SearchIcon /></InputAdornment> },
      }} />
    {sections.length === 0
      ? <MenuMessage tone="search" title="Nada encontrado">
          Nenhum produto corresponde à busca. Tente outra palavra ou escolha "Todos".
        </MenuMessage>
      : sections.map(section => <Box component="section" key={section.category} sx={{ mb: 3 }}
          aria-labelledby={`categoria-${section.category}`}>
          <Typography variant="h3" component="h2" id={`categoria-${section.category}`} sx={{ mb: 1.5 }}>
            {section.category}
          </Typography>
          <Box sx={{ display: "grid", gap: 1.5, gridTemplateColumns: "1fr" }}>
            {section.items.map(item => <ProductCard key={item.product_id} item={item} onSelect={onSelect} />)}
          </Box>
        </Box>)}
  </Box>;
  if (!wide)
    return <Box>
      <Box role="tablist" aria-label="Categorias" sx={{ display: "flex", gap: 1, overflowX: "auto", py: 1, mb: 1,
        position: "sticky", top: stickyOffset, zIndex: 1, bgcolor: "background.default" }}>
        {names.map(name => <Chip key={name ?? "*"} role="tab" aria-selected={category === name}
          icon={categoryIcon(name)} label={name ?? "Todos"} clickable color={category === name ? "primary" : "default"}
          variant={category === name ? "filled" : "outlined"} onClick={() => onCategory(name)}
          sx={{ fontSize: 16, height: 44, px: 0.5, flexShrink: 0 }} />)}
      </Box>
      {list}
    </Box>;
  // Barra lateral fixa: só a lista de produtos rola.
  return <Box sx={{ display: "flex", gap: 2, alignItems: "flex-start", maxWidth: 1280, mx: "auto" }}>
    <Box component="nav" role="tablist" aria-label="Categorias" sx={{
      position: "sticky", top: stickyOffset + 16, flexShrink: 0, width: { sm: 96, md: 128 },
      maxHeight: `calc(100dvh - ${stickyOffset + 32}px)`, overflowY: "auto", display: "flex",
      flexDirection: "column", gap: 0.5,
    }}>
      {names.map(name => {
        const active = category === name;
        return <ButtonBase key={name ?? "*"} role="tab" aria-selected={active} onClick={() => onCategory(name)}
          sx={{ flexDirection: "column", gap: 0.5, px: 0.5, py: 1.25, borderRadius: 2, minHeight: 72, textAlign: "center",
            color: active ? "primary.contrastText" : "text.secondary", bgcolor: active ? "primary.main" : "transparent",
            border: 1, borderColor: active ? "primary.main" : "divider",
            "&:hover": { bgcolor: active ? "primary.main" : "action.hover" } }}>
          {categoryIcon(name)}
          <Typography component="span" sx={{ fontSize: 13, fontWeight: 700, lineHeight: 1.15, overflowWrap: "anywhere" }}>
            {name ?? "Todos"}</Typography>
        </ButtonBase>;
      })}
    </Box>
    {list}
  </Box>;
}

/** Um cartão por linha, como nos cardápios digitais: foto grande, nome, composição completa e preço. */
function ProductCard({ item, onSelect }: { item: TabletMenuItem; onSelect: (item: TabletMenuItem) => void }) {
  const orderable = canOrder(item);
  return <Card variant="outlined" sx={{ opacity: orderable ? 1 : 0.6 }}>
    <CardActionArea onClick={() => onSelect(item)} sx={{ height: "100%", display: "flex", alignItems: "stretch",
      flexDirection: { xs: "column", sm: "row" } }}
      aria-label={`${item.description}, ${orderable ? `${priceCaption(item) ? `${priceCaption(item)} ` : ""}${formatCents(item.amount_cents)}` : "indisponível"}`}>
      <Box sx={{ width: { xs: "100%", sm: 280 }, flexShrink: 0, overflow: "hidden" }}>
        <ProductPhoto url={item.image_url} height={180} />
      </Box>
      <CardContent sx={{ flex: 1, display: "flex", flexDirection: { xs: "column", md: "row" }, gap: 2,
        alignItems: { md: "center" }, justifyContent: "space-between" }}>
        <Box sx={{ minWidth: 0 }}>
          <Typography sx={{ fontWeight: 700, fontSize: 20 }}>{item.description}</Typography>
          {item.composition && <Typography color="text.secondary" sx={{ fontSize: 16, mt: 0.5, lineHeight: 1.4 }}>
            {item.composition}</Typography>}
        </Box>
        <Box sx={{ flexShrink: 0, textAlign: { md: "right" } }}>
          {orderable
            ? <>
              {priceCaption(item) && <Typography color="text.secondary" sx={{ fontSize: 13, lineHeight: 1.2 }}>
                {priceCaption(item)}</Typography>}
              <Typography color="primary" sx={{ fontWeight: 700, fontSize: 22 }}>{formatCents(item.amount_cents)}</Typography>
              <Button component="span" variant="contained" aria-hidden tabIndex={-1} sx={{ mt: 1, minHeight: 44 }}>
                Adicionar ao carrinho</Button>
            </>
            : <Chip size="small" label="Indisponível" />}
        </Box>
      </CardContent>
    </CardActionArea>
  </Card>;
}

export function OptionGroups({ groups }: { groups: TabletOptionGroup[] }) {
  return <Stack spacing={2}>
    {groups.map(group => <Box key={group.id}>
      <Typography sx={{ fontWeight: 600, fontSize: 18 }}>
        {group.question} <Typography component="span" color="text.secondary">({optionRule(group)})</Typography>
      </Typography>
      <Box component="ul" sx={{ m: 0, pl: 3 }}>
        {group.options.map(option => <li key={option.id}>
          <Typography component="span" sx={{ fontSize: 17 }}>{option.description}</Typography>
          {option.additional_cents > 0 && <Typography component="span" color="text.secondary">
            {" "}+ {formatCents(option.additional_cents)}</Typography>}
        </li>)}
      </Box>
    </Box>)}
  </Stack>;
}

function MenuLoading() {
  return <Box role="status" aria-label="Carregando o cardápio" sx={{ maxWidth: 1280, mx: "auto" }}>
    <Skeleton variant="rounded" height={56} sx={{ mb: 2 }} />
    <Box sx={{ display: "grid", gap: 2, gridTemplateColumns: "repeat(auto-fill, minmax(220px, 1fr))" }}>
      {Array.from({ length: 8 }, (_, index) => <Skeleton key={index} variant="rounded" height={240} />)}
    </Box>
  </Box>;
}

function MenuMessage({ tone, title, children, action }: {
  tone: "empty" | "search" | "error"; title: string; children: ReactNode; action?: ReactNode;
}) {
  const Icon = tone === "search" ? SearchOffIcon : RestaurantIcon;
  return <Box role={tone === "error" ? "alert" : "status"} sx={{ maxWidth: 640, mx: "auto", mt: 6, textAlign: "center" }}>
    <Icon sx={{ fontSize: 64, color: tone === "error" ? "error.main" : "text.disabled" }} aria-hidden />
    <Typography variant="h2" component="h1" gutterBottom>{title}</Typography>
    <Typography color="text.secondary" sx={{ fontSize: 18, mb: 2 }}>{children}</Typography>
    {action}
  </Box>;
}
