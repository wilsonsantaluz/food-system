import Box from "@mui/material/Box";
import Button from "@mui/material/Button";
import Card from "@mui/material/Card";
import CardActionArea from "@mui/material/CardActionArea";
import CardContent from "@mui/material/CardContent";
import Chip from "@mui/material/Chip";
import CircularProgress from "@mui/material/CircularProgress";
import Dialog from "@mui/material/Dialog";
import DialogActions from "@mui/material/DialogActions";
import DialogContent from "@mui/material/DialogContent";
import DialogTitle from "@mui/material/DialogTitle";
import InputAdornment from "@mui/material/InputAdornment";
import Skeleton from "@mui/material/Skeleton";
import Stack from "@mui/material/Stack";
import TextField from "@mui/material/TextField";
import Typography from "@mui/material/Typography";
import Alert from "@mui/material/Alert";
import RestaurantIcon from "@mui/icons-material/Restaurant";
import SearchIcon from "@mui/icons-material/Search";
import SearchOffIcon from "@mui/icons-material/SearchOff";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { useEffect, useState } from "react";
import type { ReactNode } from "react";
import { canOrder, menuQueryKey, menuSections, optionRule, optionsQueryKey } from "../../features/menu/api";
import type { TabletMenu, TabletMenuApi, TabletMenuItem, TabletOptionGroup } from "../../features/menu/api";
import { useActivity } from "../../features/pwa/updatePolicy";
import { ApiError, formatCents } from "../../shared/api/client";
import { terminalQueryKey } from "./queryKeys";

/** Cardápio da mesa: busca o menu do salão vigente e reage a credencial revogada (volta ao pareamento). */
export function MenuPage({ menuApi }: { menuApi: TabletMenuApi }) {
  const queryClient = useQueryClient();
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
  return <>
    <MenuView menu={menu.data} category={category} search={search} onCategory={setCategory}
      onSearch={setSearch} onSelect={setSelected} />
    {selected && <ProductDialog item={current ?? { ...selected, available: false, amount_cents: null }}
      menuApi={menuApi} onClose={() => setSelected(null)} />}
  </>;
}

/** Conteúdo do cardápio (sem busca de dados): categorias, busca e cards com foto. */
export function MenuView({ menu, category, search, onCategory, onSearch, onSelect }: {
  menu: TabletMenu; category: string | null; search: string;
  onCategory: (category: string | null) => void; onSearch: (text: string) => void;
  onSelect: (item: TabletMenuItem) => void;
}) {
  if (menu.items.length === 0)
    return <MenuMessage tone="empty" title="Cardápio indisponível no momento">
      Nenhum produto está disponível para esta mesa agora. Chame um atendente.
    </MenuMessage>;
  const sections = menuSections(menu, category, search);
  return <Box sx={{ maxWidth: 1280, mx: "auto" }}>
    <Stack spacing={2} sx={{ mb: 3 }}>
      <TextField value={search} onChange={event => onSearch(event.target.value)} placeholder="Buscar no cardápio"
        type="search" autoComplete="off" fullWidth
        slotProps={{
          htmlInput: { "aria-label": "Buscar no cardápio", maxLength: 60 },
          input: { startAdornment: <InputAdornment position="start"><SearchIcon /></InputAdornment> },
        }} />
      <Box role="tablist" aria-label="Categorias" sx={{ display: "flex", gap: 1, overflowX: "auto", pb: 1 }}>
        {[null, ...menu.categories].map(name => <Chip key={name ?? "*"} role="tab" aria-selected={category === name}
          label={name ?? "Todos"} clickable color={category === name ? "primary" : "default"}
          variant={category === name ? "filled" : "outlined"} onClick={() => onCategory(name)}
          sx={{ fontSize: 17, height: 44, px: 1, flexShrink: 0 }} />)}
      </Box>
    </Stack>
    {sections.length === 0
      ? <MenuMessage tone="search" title="Nada encontrado">
          Nenhum produto corresponde à busca. Tente outra palavra ou escolha "Todos".
        </MenuMessage>
      : sections.map(section => <Box component="section" key={section.category} sx={{ mb: 4 }}
          aria-labelledby={`categoria-${section.category}`}>
          <Typography variant="h3" component="h2" id={`categoria-${section.category}`} sx={{ mb: 2 }}>
            {section.category}
          </Typography>
          <Box sx={{ display: "grid", gap: 2, gridTemplateColumns: "repeat(auto-fill, minmax(220px, 1fr))" }}>
            {section.items.map(item => <ProductCard key={item.product_id} item={item} onSelect={onSelect} />)}
          </Box>
        </Box>)}
  </Box>;
}

function ProductPhoto({ item, height }: { item: TabletMenuItem; height: number }) {
  const [failed, setFailed] = useState(false);
  if (!item.image_url || failed)
    return <Box aria-hidden sx={{ height, display: "grid", placeItems: "center", bgcolor: "action.hover" }}>
      <RestaurantIcon sx={{ fontSize: 48, color: "text.disabled" }} />
    </Box>;
  return <Box component="img" src={item.image_url} alt="" loading="lazy" decoding="async"
    onError={() => setFailed(true)} sx={{ display: "block", width: "100%", height, objectFit: "cover" }} />;
}

function ProductCard({ item, onSelect }: { item: TabletMenuItem; onSelect: (item: TabletMenuItem) => void }) {
  const orderable = canOrder(item);
  return <Card variant="outlined" sx={{ opacity: orderable ? 1 : 0.6 }}>
    <CardActionArea onClick={() => onSelect(item)} sx={{ height: "100%" }}
      aria-label={`${item.description}, ${orderable ? formatCents(item.amount_cents) : "indisponível"}`}>
      <ProductPhoto item={item} height={150} />
      <CardContent>
        <Typography sx={{ fontWeight: 600, fontSize: 18, minHeight: 50, display: "-webkit-box",
          WebkitLineClamp: 2, WebkitBoxOrient: "vertical", overflow: "hidden" }}>{item.description}</Typography>
        {orderable
          ? <Typography color="primary" sx={{ fontWeight: 700, fontSize: 20 }}>{formatCents(item.amount_cents)}</Typography>
          : <Chip size="small" label="Indisponível" />}
      </CardContent>
    </CardActionArea>
  </Card>;
}

/** Detalhe do produto: foto, preço e perguntas/complementos (a escolha e o envio entram na 9.4). */
function ProductDialog({ item, menuApi, onClose }: { item: TabletMenuItem; menuApi: TabletMenuApi; onClose: () => void }) {
  const orderable = canOrder(item);
  const options = useQuery({
    queryKey: optionsQueryKey(item.product_id),
    queryFn: ({ signal }) => menuApi.options(item.product_id, signal),
    enabled: orderable,
  });
  return <Dialog open onClose={onClose} fullWidth maxWidth="sm" aria-labelledby="produto-titulo">
    <ProductPhoto item={item} height={260} />
    <DialogTitle id="produto-titulo" sx={{ fontSize: 24 }}>{item.description}</DialogTitle>
    <DialogContent>
      {orderable
        ? <Typography color="primary" sx={{ fontWeight: 700, fontSize: 22, mb: 2 }}>{formatCents(item.amount_cents)}</Typography>
        : <Alert severity="info" sx={{ mb: 2 }}>Produto indisponível no momento.</Alert>}
      {orderable && options.isPending && <CircularProgress size={28} aria-label="Carregando opções" />}
      {orderable && options.isError && <Alert severity="warning">Não foi possível carregar as opções deste produto.</Alert>}
      {options.data && <OptionGroups groups={options.data} />}
    </DialogContent>
    <DialogActions sx={{ p: 2 }}>
      <Button size="large" variant="contained" onClick={onClose}>Fechar</Button>
    </DialogActions>
  </Dialog>;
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
