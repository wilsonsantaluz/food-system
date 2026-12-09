import Alert from "@mui/material/Alert";
import AppBar from "@mui/material/AppBar";
import Badge from "@mui/material/Badge";
import Avatar from "@mui/material/Avatar";
import BottomNavigation from "@mui/material/BottomNavigation";
import BottomNavigationAction from "@mui/material/BottomNavigationAction";
import Box from "@mui/material/Box";
import Chip from "@mui/material/Chip";
import IconButton from "@mui/material/IconButton";
import Paper from "@mui/material/Paper";
import Toolbar from "@mui/material/Toolbar";
import useMediaQuery from "@mui/material/useMediaQuery";
import Typography from "@mui/material/Typography";
import DarkModeIcon from "@mui/icons-material/DarkMode";
import LightModeIcon from "@mui/icons-material/LightMode";
import ReceiptLongIcon from "@mui/icons-material/ReceiptLong";
import RestaurantMenuIcon from "@mui/icons-material/RestaurantMenu";
import RoomServiceIcon from "@mui/icons-material/RoomService";
import ShoppingBagIcon from "@mui/icons-material/ShoppingBag";
import SupportAgentIcon from "@mui/icons-material/SupportAgent";
import Button from "@mui/material/Button";
import { alpha } from "@mui/material/styles";
import type { ReactNode } from "react";
import type { TerminalIdentity } from "../../features/terminals/api";
import type { Theme } from "../../shared/theme/preference";
import { palettes } from "../../shared/theme/tokens";

export const tabletNavigation = [
  { path: "/tablet/menu", label: "Cardápio", icon: <RestaurantMenuIcon /> },
  { path: "/tablet/orders", label: "Meus pedidos", icon: <RoomServiceIcon /> },
  { path: "/tablet/service", label: "Chamar garçom", icon: <SupportAgentIcon /> },
  { path: "/tablet/bill", label: "Minha conta", icon: <ReceiptLongIcon /> },
] as const;

/** Moldura do atendimento: cabeçalho com empresa/filial/mesa, conteúdo e navegação por toque. */
export function TabletShell({ identity, table, employeeName = "", path, online, theme, onToggleTheme, onNavigate,
  cartCount = 0, openRequests = 0, onService, tabs, children }: {
  identity: TerminalIdentity; table?: { identification: string } | null; employeeName?: string;
  path: string; online: boolean; theme: Theme;
  onToggleTheme: () => void; onNavigate: (path: string) => void; cartCount?: number;
  openRequests?: number; onService?: () => void; tabs?: ReactNode; children: ReactNode;
}) {
  const current = tabletNavigation.find(item => path.startsWith(item.path))?.path ?? false;
  const currentTable = table === undefined ? identity.table : table;
  // Um único chip no DOM: no cabeçalho em telas largas e na segunda linha no celular.
  const compact = useMediaQuery("(max-width:599.95px)");
  return <Box sx={{ minHeight: "100dvh", display: "flex", flexDirection: "column", bgcolor: "background.default" }}>
    <AppBar position="sticky" color="inherit" elevation={0} sx={{
      borderBottom: 1, borderColor: "divider",
      bgcolor: alpha(palettes[theme].surface, 0.9),
      backdropFilter: "blur(16px)", WebkitBackdropFilter: "blur(16px)",
      boxShadow: "0 10px 30px -26px rgba(16,38,29,0.6)",
      "&::before": {
        content: '""', position: "absolute", inset: "0 0 auto", height: 3,
        background: `linear-gradient(90deg, ${palettes[theme].primary}, ${palettes[theme].sage} 58%, ${palettes[theme].champagne})`,
      },
    }}>
      <Toolbar sx={{ gap: { xs: 1, sm: 2 }, minHeight: { xs: 72 }, px: { xs: 1.5, sm: 2 } }}>
        <Avatar src={identity.company.logo_url ?? undefined} alt="" variant="rounded"
          sx={{ width: 48, height: 48, bgcolor: "primary.main", color: "primary.contrastText",
            fontWeight: 700, border: `1px solid ${palettes[theme].champagne}` }}>
          {identity.company.name.slice(0, 1).toUpperCase()}
        </Avatar>
        <Box sx={{ minWidth: 0, flex: 1 }}>
          <Typography variant="h3" component="p" noWrap>{identity.company.name}</Typography>
          <Typography color="text.secondary" noWrap>
            {identity.establishment.name}{employeeName ? ` · ${employeeName}` : ""}
          </Typography>
        </Box>
        {!compact && <Chip color="primary" label={currentTable ? `Mesa ${currentTable.identification}` : "Sem mesa"}
          sx={{ fontSize: 18, fontWeight: 700, height: 44, px: 1 }} />}
        {!compact && tabs}
        {/* Fase 9.5: chamar o atendente, pedir a conta ou ajuda, de qualquer tela. */}
        {onService && <Badge badgeContent={openRequests} color="warning">
          <Button variant="outlined" onClick={onService} startIcon={<SupportAgentIcon />}
            aria-label={openRequests > 0 ? "Atendimento, chamado em andamento" : "Chamar garçom"}
            sx={{ minHeight: 48, display: { xs: "none", sm: "inline-flex" } }}>Chamar garçom</Button>
        </Badge>}
        {/* Fase 9.4: o carrinho fica a um toque em qualquer tela do atendimento. */}
        <IconButton onClick={() => onNavigate("/tablet/cart")} sx={{ width: 52, height: 52 }}
          aria-label={cartCount > 0 ? `Seu pedido, ${cartCount} ${cartCount === 1 ? "item" : "itens"}` : "Seu pedido"}>
          <Badge badgeContent={cartCount} color="primary" max={99}><ShoppingBagIcon /></Badge>
        </IconButton>
        <IconButton onClick={onToggleTheme} aria-label={theme === "light" ? "Usar tema escuro" : "Usar tema claro"}>
          {theme === "light" ? <DarkModeIcon /> : <LightModeIcon />}
        </IconButton>
      </Toolbar>
      {compact && <Box sx={{ display: "flex", alignItems: "center", gap: 1.5, px: 2, pb: 1,
        borderTop: 1, borderColor: "divider", pt: 1 }}>
        <Chip color="primary" label={currentTable ? `Mesa ${currentTable.identification}` : "Sem mesa"}
          sx={{ fontSize: 16, fontWeight: 700, height: 40, px: 0.5 }} />
        {tabs}
        <Typography color="text.secondary" noWrap sx={{ fontSize: 14 }}>
          {identity.establishment.name}{employeeName ? ` · ${employeeName}` : ""}
        </Typography>
      </Box>}
      {!online && <Alert severity="warning" variant="filled" sx={{ borderRadius: 0 }}>
        Sem conexão com o servidor. Tentando reconectar... Os pedidos só são enviados com conexão.
      </Alert>}
    </AppBar>
    <Box component="main" id="tablet-content" sx={{ flex: 1, p: { xs: 2, md: 3 }, pb: 12 }}>{children}</Box>
    <Paper component="nav" aria-label="Navegação do atendimento" elevation={8}
      sx={{ position: "fixed", left: 0, right: 0, bottom: 0, zIndex: 2 }}>
      <BottomNavigation showLabels value={current} onChange={(_event, value: string) => onNavigate(value)}
        sx={{ "& .MuiBottomNavigationAction-label": { fontSize: { xs: 12, sm: 14 } },
          "& .MuiBottomNavigationAction-root": { minWidth: 0, px: { xs: 0.5, sm: 2 } } }}>
        {tabletNavigation.map(item => <BottomNavigationAction key={item.path} value={item.path}
          label={item.label} icon={item.icon} />)}
      </BottomNavigation>
    </Paper>
  </Box>;
}

/** Seção ainda sem conteúdo operacional (preenchida nas Fases 9.3 a 9.5). */
export function SectionPending({ title, children }: { title: string; children: ReactNode }) {
  return <Box sx={{ maxWidth: 720, mx: "auto", mt: 6, textAlign: "center" }}>
    <Typography variant="h2" component="h1" gutterBottom>{title}</Typography>
    <Typography color="text.secondary" sx={{ fontSize: 18 }}>{children}</Typography>
  </Box>;
}
