import { useEffect, useState } from "react";
import type { ReactNode } from "react";
import {
  AppBar, Avatar, Box, Divider, Drawer, IconButton, List, ListItemButton, ListItemIcon,
  ListItemText, Menu, MenuItem, Stack, Tab, Tabs, TextField, Toolbar, Tooltip, Typography,
} from "@mui/material";
import { alpha } from "@mui/material/styles";
import MenuRounded from "@mui/icons-material/MenuRounded";
import MenuOpenRounded from "@mui/icons-material/MenuOpenRounded";
import ChevronLeftRounded from "@mui/icons-material/ChevronLeftRounded";
import ChevronRightRounded from "@mui/icons-material/ChevronRightRounded";
import LogoutRounded from "@mui/icons-material/LogoutRounded";
import DarkModeRounded from "@mui/icons-material/DarkModeRounded";
import LightModeRounded from "@mui/icons-material/LightModeRounded";
import MenuBookRounded from "@mui/icons-material/MenuBookRounded";
import SupportAgentRounded from "@mui/icons-material/SupportAgentRounded";
import RestaurantRounded from "@mui/icons-material/RestaurantRounded";
import { Link as RouterLink, useLocation, useNavigate } from "react-router-dom";
import type { Theme } from "../../shared/theme/preference";
import { adminDensity, adminPalettes } from "../../shared/theme/tokens";
import { useOperationsAuth } from "../operations/AuthContext";
import {
  moduleForPath, visibleModules, type AdminNavItem, type AdminNavModule,
} from "./navigation";

const COLLAPSE_KEY = "rhemalice.admin.sidebar";

function readCollapsed(): boolean {
  try { return window.localStorage.getItem(COLLAPSE_KEY) === "rail"; } catch { return false; }
}

function saveCollapsed(value: boolean) {
  try { window.localStorage.setItem(COLLAPSE_KEY, value ? "rail" : "wide"); } catch { /* opcional */ }
}

function isItemSelected(item: AdminNavItem, pathname: string): boolean {
  return item.path === "/admin"
    ? pathname === "/admin" || pathname === "/admin/"
    : pathname === item.path || pathname.startsWith(`${item.path}/`);
}

function SidebarContent({ collapsed, onNavigate, onToggleCollapse }: {
  collapsed: boolean; onNavigate?: () => void; onToggleCollapse?: () => void;
}) {
  const auth = useOperationsAuth();
  const location = useLocation();
  const modules = visibleModules(auth.contexts?.permissions ?? []);
  const active = moduleForPath(location.pathname, auth.contexts?.permissions ?? []);

  return <Box sx={{ display: "flex", flexDirection: "column", height: "100%" }}>
    <Stack direction="row" spacing={1.25} alignItems="center"
      sx={{ px: collapsed ? 0 : 2, py: 1.75, minHeight: adminDensity.appBarHeight,
        justifyContent: collapsed ? "center" : "flex-start" }}>
      <Box sx={{ width: 34, height: 34, borderRadius: 1.5, display: "grid", placeItems: "center",
        backgroundColor: "primary.main", color: "primary.contrastText", flex: "none" }}>
        <RestaurantRounded sx={{ fontSize: 19 }} />
      </Box>
      {!collapsed && <Box sx={{ minWidth: 0 }}>
        <Typography sx={{ fontSize: 14, fontWeight: 600, lineHeight: 1.2 }} noWrap>
          RhemAlice Food
        </Typography>
        <Typography sx={{ fontSize: 10.5, letterSpacing: "0.1em", textTransform: "uppercase",
          color: "text.secondary" }} noWrap>Administração</Typography>
      </Box>}
    </Stack>
    <Divider />
    <Box component="nav" aria-label="Módulos administrativos"
      sx={{ flex: 1, overflowY: "auto", overflowX: "hidden", px: collapsed ? 0.75 : 1, py: 1 }}>
      <List disablePadding>
        {modules.map(module => {
          const selected = module.key === active?.key;
          const button = <ListItemButton key={module.key} component={RouterLink} to={module.path}
            selected={selected} onClick={onNavigate}
            aria-label={module.label}
            sx={{
              minHeight: 38, mb: 0.25, px: collapsed ? 1.25 : 1.5, borderRadius: 1,
              justifyContent: collapsed ? "center" : "flex-start",
              color: selected ? "primary.main"
                : collapsed ? "text.primary" : "text.secondary",
              "&.Mui-selected": {
                backgroundColor: theme => alpha(theme.palette.primary.main, 0.12),
                color: "primary.main",
                "& .MuiListItemIcon-root": { color: "primary.main" },
                "&:hover": { backgroundColor: theme => alpha(theme.palette.primary.main, 0.16) },
              },
            }}>
            <ListItemIcon sx={{ minWidth: collapsed ? 0 : 32, color: "inherit",
              justifyContent: "center",
              "& .MuiSvgIcon-root": { fontSize: collapsed ? 22 : 20 } }}>
              {module.icon}
            </ListItemIcon>
            {!collapsed && <ListItemText primary={module.label}
              primaryTypographyProps={{ fontSize: 13, fontWeight: selected ? 600 : 500 }} />}
          </ListItemButton>;
          return collapsed
            ? <Tooltip key={module.key} title={module.label} placement="right">{button}</Tooltip>
            : button;
        })}
      </List>
    </Box>
    <Divider />
    <Stack direction="row" alignItems="center" spacing={1}
      sx={{ p: 1, justifyContent: collapsed ? "center" : "space-between" }}>
      {!collapsed && <Box sx={{ minWidth: 0, pl: 0.75 }}>
        <Typography sx={{ fontSize: 12, fontWeight: 600 }} noWrap>
          {auth.contexts?.display_name ?? auth.contexts?.login}
        </Typography>
        <Typography sx={{ fontSize: 11, color: "text.secondary" }} noWrap>
          {auth.selected?.unit.name}
        </Typography>
      </Box>}
      {onToggleCollapse && <Tooltip title={collapsed ? "Expandir menu" : "Recolher menu"}>
        <IconButton size="small" onClick={onToggleCollapse} aria-label="Alternar largura do menu">
          {collapsed ? <ChevronRightRounded fontSize="small" />
            : <ChevronLeftRounded fontSize="small" />}
        </IconButton>
      </Tooltip>}
    </Stack>
  </Box>;
}

export function AdminShell({ theme, onToggleTheme, children }: {
  theme: Theme; onToggleTheme: () => void; children: ReactNode;
}) {
  const auth = useOperationsAuth();
  const location = useLocation();
  const navigate = useNavigate();
  const [mobileOpen, setMobileOpen] = useState(false);
  const [collapsed, setCollapsed] = useState(readCollapsed);
  const [userAnchor, setUserAnchor] = useState<HTMLElement | null>(null);
  const permissions = auth.contexts?.permissions ?? [];
  const activeModule = moduleForPath(location.pathname, permissions);
  const width = collapsed ? adminDensity.railWidth : adminDensity.sidebarWidth;
  const sidebar = adminPalettes[theme].sidebar;
  const initials = (auth.contexts?.display_name ?? auth.contexts?.login ?? "?")
    .trim().split(/\s+/).slice(0, 2).map(part => part[0]?.toUpperCase()).join("");
  const tabs: AdminNavModule["items"] = activeModule?.items ?? [];
  const selectedTab = tabs.find(item => isItemSelected(item, location.pathname))?.path ?? false;

  useEffect(() => { saveCollapsed(collapsed); }, [collapsed]);

  function toggleCollapsed() {
    setCollapsed(current => !current);
  }

  return <Box sx={{ display: "flex", minHeight: "100vh", backgroundColor: "background.default" }}>
    <Box component="nav" sx={{ width: { md: width }, flexShrink: { md: 0 } }}
      aria-label="Navegação administrativa">
      <Drawer variant="temporary" open={mobileOpen} onClose={() => setMobileOpen(false)}
        ModalProps={{ keepMounted: true }}
        sx={{ display: { xs: "block", md: "none" },
          "& .MuiDrawer-paper": { width: adminDensity.sidebarWidth, backgroundColor: sidebar,
            backgroundImage: "none" } }}>
        <SidebarContent collapsed={false} onNavigate={() => setMobileOpen(false)} />
      </Drawer>
      <Drawer variant="permanent" open
        sx={{ display: { xs: "none", md: "block" },
          "& .MuiDrawer-paper": { width, boxSizing: "border-box", borderRight: 1,
            borderColor: "divider", backgroundColor: sidebar, backgroundImage: "none",
            transition: "width .18s ease" } }}>
        <SidebarContent collapsed={collapsed} onToggleCollapse={toggleCollapsed} />
      </Drawer>
    </Box>

    <Box sx={{ flex: 1, minWidth: 0, display: "flex", flexDirection: "column" }}>
      <AppBar position="sticky" color="inherit" elevation={0}
        sx={{ borderBottom: 1, borderColor: "divider",
          backgroundColor: theme2 => theme2.palette.background.paper }}>
        <Toolbar sx={{ gap: 1, minHeight: `${adminDensity.appBarHeight}px !important`, px: 2 }}>
          <IconButton edge="start" onClick={() => setMobileOpen(true)}
            sx={{ display: { md: "none" } }} aria-label="Abrir menu">
            <MenuOpenRounded fontSize="small" />
          </IconButton>
          {activeModule && collapsed && <Tooltip title="Expandir menu">
            <IconButton onClick={toggleCollapsed}
              sx={{ display: { xs: "none", md: "inline-flex" } }}
              aria-label="Expandir menu"><MenuRounded fontSize="small" /></IconButton>
          </Tooltip>}
          <Typography sx={{ fontSize: 14, fontWeight: 600, minWidth: 0 }} noWrap>
            {activeModule?.label ?? "Administração"}
          </Typography>
          <Box sx={{ flex: 1 }} />
          {auth.establishments.length > 1 && <TextField select size="small"
            label="Filial" value={auth.establishmentId}
            onChange={event => auth.setEstablishmentId(event.target.value)}
            sx={{ minWidth: 210, display: { xs: "none", sm: "block" },
              "& .MuiOutlinedInput-root": { minHeight: 34 } }}>
            {auth.establishments.map(item => <MenuItem key={item.unit.id} value={item.unit.id}>
              {item.company.name} · {item.unit.name}
            </MenuItem>)}
          </TextField>}
          <Tooltip title="Docs: tutoriais e ajuda">
            <IconButton onClick={() => navigate("/admin/docs")} aria-label="Docs" size="small">
              <MenuBookRounded fontSize="small" />
            </IconButton>
          </Tooltip>
          <Tooltip title="Suporte: abrir e acompanhar chamados">
            <IconButton onClick={() => navigate("/admin/suporte")} aria-label="Suporte" size="small">
              <SupportAgentRounded fontSize="small" />
            </IconButton>
          </Tooltip>
          <Tooltip title={theme === "dark" ? "Tema claro" : "Tema escuro"}>
            <IconButton onClick={onToggleTheme} aria-label="Alternar tema" size="small">
              {theme === "dark" ? <LightModeRounded fontSize="small" />
                : <DarkModeRounded fontSize="small" />}
            </IconButton>
          </Tooltip>
          <IconButton onClick={event => setUserAnchor(event.currentTarget)}
            aria-label="Menu do usuário" size="small">
            <Avatar sx={{ width: 30, height: 30, fontSize: 12.5,
              backgroundColor: "primary.main", color: "primary.contrastText" }}>{initials}</Avatar>
          </IconButton>
          <Menu anchorEl={userAnchor} open={userAnchor !== null}
            onClose={() => setUserAnchor(null)}>
            <Box sx={{ px: 2, py: 1 }}>
              <Typography sx={{ fontSize: 13, fontWeight: 600 }}>
                {auth.contexts?.display_name ?? auth.contexts?.login}
              </Typography>
              <Typography sx={{ fontSize: 11.5, color: "text.secondary" }}>
                {auth.selected?.company.name}
              </Typography>
            </Box>
            <Divider />
            <MenuItem onClick={() => { setUserAnchor(null); void auth.signOut(); }}>
              <ListItemIcon><LogoutRounded fontSize="small" /></ListItemIcon>
              Sair
            </MenuItem>
          </Menu>
        </Toolbar>
        {tabs.length > 1 && <Box sx={{ px: 1.5, py: 0.75, borderTop: 1, borderColor: "divider",
          display: "flex", minWidth: 0 }}>
          {/* Abas em pílulas dentro de uma trilha: seleção clara, ícones e hover. */}
          <Box sx={{ display: "flex", minWidth: 0, maxWidth: "100%", p: 0.5, borderRadius: 2,
            border: 1, borderColor: "divider",
            backgroundColor: theme => theme.palette.mode === "light"
              ? theme.palette.background.default : theme.palette.action.hover }}>
            <Tabs value={selectedTab} variant="scrollable" scrollButtons="auto"
              allowScrollButtonsMobile
              onChange={(_event, value: string) => navigate(value)}
              aria-label={`Abas de ${activeModule?.label ?? "administração"}`}
              TabIndicatorProps={{ sx: { display: "none" } }}
              sx={{ minHeight: 32, "& .MuiTabs-flexContainer": { gap: 0.5 },
                "& .MuiTabs-scroller": { minHeight: 32 },
                "& .MuiTabs-scrollButtons": { width: 28 },
                "& .MuiTabs-scrollButtons.Mui-disabled": { opacity: 0.25 } }}>
              {tabs.map((item, index) => {
                const startsGroup = index > 0 && item.group !== tabs[index - 1].group;
                return <Tab key={item.path} value={item.path} component={RouterLink}
                  to={item.path} label={item.label} icon={item.icon} iconPosition="start"
                  sx={{
                    minHeight: 30, height: 30, px: 1.25, py: 0, borderRadius: 1.5,
                    fontSize: 12.5, lineHeight: 1, color: "text.secondary",
                    textTransform: "none", whiteSpace: "nowrap",
                    "& .MuiTab-iconWrapper": { mr: 0.75, mb: "0 !important" },
                    "& .MuiSvgIcon-root": { fontSize: 17 },
                    "&:hover": {
                      backgroundColor: theme => alpha(theme.palette.text.primary, 0.06),
                      color: "text.primary",
                    },
                    "&.Mui-selected": {
                      backgroundColor: theme => theme.palette.mode === "light"
                        ? theme.palette.background.paper : "#343A3F",
                      color: "primary.main", fontWeight: 600,
                      boxShadow: "0 1px 2px rgba(0, 0, 0, 0.08)",
                    },
                    ...(startsGroup && { ml: 0.75, pl: 1.75,
                      borderLeft: 1, borderColor: "divider" }),
                  }} />;
              })}
            </Tabs>
          </Box>
        </Box>}
      </AppBar>

      <Box component="main" id="content" sx={{ flex: 1, minHeight: 0,
        p: `${adminDensity.pagePadding}px`, display: "flex", flexDirection: "column" }}>
        {children}
      </Box>
    </Box>
  </Box>;
}
