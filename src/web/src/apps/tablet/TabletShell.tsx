import Alert from "@mui/material/Alert";
import AppBar from "@mui/material/AppBar";
import Badge from "@mui/material/Badge";
import Avatar from "@mui/material/Avatar";
import Box from "@mui/material/Box";
import Button from "@mui/material/Button";
import Chip from "@mui/material/Chip";
import Tab from "@mui/material/Tab";
import Tabs from "@mui/material/Tabs";
import Toolbar from "@mui/material/Toolbar";
import useMediaQuery from "@mui/material/useMediaQuery";
import Typography from "@mui/material/Typography";
import ArrowBackIcon from "@mui/icons-material/ArrowBack";
import ShoppingBagIcon from "@mui/icons-material/ShoppingBag";
import SupportAgentIcon from "@mui/icons-material/SupportAgent";
import { alpha } from "@mui/material/styles";
import type { ReactNode } from "react";
import type { TerminalIdentity } from "../../features/terminals/api";
import { formatCents } from "../../shared/api/client";
import type { Theme } from "../../shared/theme/preference";
import { palettes } from "../../shared/theme/tokens";

/** Altura do cabeçalho: a barra lateral de categorias e as categorias fixas se prendem logo abaixo dela. */
export const tabletHeaderHeight = 56;

/** "Seu pedido": o carrinho, o que já foi pedido e a conta ficam juntos, num só lugar. */
export const orderTabs = [
  { path: "/tablet/cart", label: "Carrinho" },
  { path: "/tablet/orders", label: "Meus pedidos" },
  { path: "/tablet/bill", label: "Minha conta" },
] as const;

/** Moldura do atendimento: cabeçalho enxuto (empresa, mesa, chamar garçom, carrinho) e conteúdo. */
export function TabletShell({ identity, table, employeeName = "", path, online, theme, onNavigate,
  cartCount = 0, cartTotalCents = 0, openRequests = 0, onService, tabs, children }: {
  identity: TerminalIdentity; table?: { identification: string } | null; employeeName?: string;
  path: string; online: boolean; theme: Theme;
  /** Mantido por compatibilidade: o tablet usa só o tema escuro. */
  onToggleTheme?: () => void;
  onNavigate: (path: string) => void; cartCount?: number; cartTotalCents?: number;
  openRequests?: number; onService?: () => void; tabs?: ReactNode; children: ReactNode;
}) {
  const currentTable = table === undefined ? identity.table : table;
  const narrow = useMediaQuery("(max-width:599.95px)");
  const inOrder = orderTabs.some(item => path.startsWith(item.path));
  const orderTab = orderTabs.find(item => path.startsWith(item.path))?.path ?? false;
  return <Box sx={{ minHeight: "100dvh", display: "flex", flexDirection: "column", bgcolor: "background.default" }}>
    <AppBar position="sticky" color="inherit" elevation={0} sx={{
      borderBottom: 1, borderColor: "divider",
      bgcolor: alpha(palettes[theme].surface, 0.92),
      backdropFilter: "blur(16px)", WebkitBackdropFilter: "blur(16px)",
      "&::before": {
        content: '""', position: "absolute", inset: "0 0 auto", height: 2,
        background: `linear-gradient(90deg, ${palettes[theme].primary}, ${palettes[theme].sage} 58%, ${palettes[theme].champagne})`,
      },
    }}>
      <Toolbar sx={{ gap: { xs: 1, sm: 1.5 }, minHeight: { xs: tabletHeaderHeight }, px: { xs: 1.5, sm: 2 } }}>
        <Avatar src={identity.company.logo_url ?? undefined} alt="" variant="rounded"
          sx={{ width: 40, height: 40, bgcolor: "primary.main", color: "primary.contrastText",
            fontWeight: 700, border: `1px solid ${palettes[theme].champagne}` }}>
          {identity.company.name.slice(0, 1).toUpperCase()}
        </Avatar>
        <Box sx={{ minWidth: 0, flex: 1 }}>
          <Typography component="p" noWrap sx={{ fontSize: 18, lineHeight: 1.2, fontWeight: 600 }}>
            {identity.company.name}</Typography>
          <Typography color="text.secondary" noWrap sx={{ fontSize: 13, lineHeight: 1.2 }}>
            {identity.establishment.name}{employeeName ? ` · ${employeeName}` : ""}
          </Typography>
        </Box>
        <Chip color="primary" label={currentTable ? `Mesa ${currentTable.identification}` : "Sem mesa"}
          sx={{ fontSize: 16, fontWeight: 700, height: 36 }} />
        {tabs}
        {/* Fase 9.5: chamar o atendente, pedir a conta ou ajuda, de qualquer tela. */}
        {onService && <Badge badgeContent={openRequests} color="warning">
          <Button variant="contained" onClick={onService} startIcon={<SupportAgentIcon />}
            aria-label={openRequests > 0 ? "Atendimento, chamado em andamento" : "Chamar garçom"}
            sx={{ minHeight: 44, px: narrow ? 1 : 2, "& .MuiButton-startIcon": { mr: narrow ? 0 : 1 } }}>
            {narrow ? "" : "Chamar garçom"}</Button>
        </Badge>}
        {/* Fase 9.4: o carrinho (com o total) fica a um toque em qualquer tela do atendimento. */}
        <Button variant="outlined" onClick={() => onNavigate("/tablet/cart")} sx={{ minHeight: 44, px: 1.5 }}
          aria-label={cartCount > 0 ? `Seu pedido, ${cartCount} ${cartCount === 1 ? "item" : "itens"}` : "Seu pedido"}>
          <Badge badgeContent={cartCount} color="primary" max={99}><ShoppingBagIcon /></Badge>
          {cartCount > 0 && !narrow && <Box component="span" sx={{ ml: 1.5, fontWeight: 700 }}>
            {formatCents(cartTotalCents)}</Box>}
        </Button>
      </Toolbar>
      {!online && <Alert severity="warning" variant="filled" sx={{ borderRadius: 0 }}>
        Sem conexão com o servidor. Tentando reconectar... Os pedidos só são enviados com conexão.
      </Alert>}
    </AppBar>
    <Box component="main" id="tablet-content" sx={{ flex: 1, p: { xs: 1.5, md: 2.5 } }}>
      {inOrder && <Box sx={{ maxWidth: 880, mx: "auto", mb: 2, display: "flex", alignItems: "center", gap: 1,
        flexWrap: "wrap" }}>
        <Button startIcon={<ArrowBackIcon />} onClick={() => onNavigate("/tablet/menu")} sx={{ minHeight: 48 }}>
          Cardápio</Button>
        <Tabs value={orderTab} onChange={(_event, value: string) => onNavigate(value)} aria-label="Seu pedido">
          {orderTabs.map(item => <Tab key={item.path} value={item.path} label={item.label}
            sx={{ fontSize: 16, minHeight: 48 }} />)}
        </Tabs>
      </Box>}
      {children}
    </Box>
  </Box>;
}

/** Seção ainda sem conteúdo operacional (preenchida nas Fases 9.3 a 9.5). */
export function SectionPending({ title, children }: { title: string; children: ReactNode }) {
  return <Box sx={{ maxWidth: 720, mx: "auto", mt: 6, textAlign: "center" }}>
    <Typography variant="h2" component="h1" gutterBottom>{title}</Typography>
    <Typography color="text.secondary" sx={{ fontSize: 18 }}>{children}</Typography>
  </Box>;
}
