import { useState } from "react";
import type { ReactNode } from "react";
import {
  AppBar, Avatar, Box, Divider, Drawer, IconButton, List, ListItemButton, ListItemIcon,
  ListItemText, Menu, MenuItem, Stack, TextField, Toolbar, Tooltip, Typography,
} from "@mui/material";
import { alpha } from "@mui/material/styles";
import MenuRounded from "@mui/icons-material/MenuRounded";
import LogoutRounded from "@mui/icons-material/LogoutRounded";
import DarkModeRounded from "@mui/icons-material/DarkModeRounded";
import LightModeRounded from "@mui/icons-material/LightModeRounded";
import RestaurantRounded from "@mui/icons-material/RestaurantRounded";
import { Link as RouterLink, useLocation } from "react-router-dom";
import type { Theme } from "../../shared/theme/preference";
import { useOperationsAuth } from "../operations/AuthContext";
import { adminNavigation } from "./navigation";

const drawerWidth = 268;

function SidebarContent({ onNavigate }: { onNavigate?: () => void }) {
  const auth = useOperationsAuth();
  const location = useLocation();
  const permissions = auth.contexts?.permissions ?? [];

  function visible(permission?: string) {
    return !permission || permissions.includes(`${permission}.read`);
  }

  return <Box sx={{ display: "flex", flexDirection: "column", height: "100%" }}>
    <Stack direction="row" spacing={1.5} alignItems="center" sx={{ px: 2.5, py: 2.25 }}>
      <Box sx={{ width: 40, height: 40, borderRadius: 1.5, display: "grid", placeItems: "center",
        backgroundColor: theme => alpha(theme.palette.primary.main, 0.12),
        color: "primary.main" }}>
        <RestaurantRounded fontSize="small" />
      </Box>
      <Box sx={{ minWidth: 0 }}>
        <Typography sx={{ fontFamily: theme => theme.typography.h1.fontFamily, fontSize: 20,
          lineHeight: 1.1 }}>RhemAlice Food</Typography>
        <Typography sx={{ fontSize: 11.5, letterSpacing: "0.14em", textTransform: "uppercase",
          color: "text.secondary" }}>Console administrativo</Typography>
      </Box>
    </Stack>
    <Divider />
    <Box component="nav" sx={{ flex: 1, overflowY: "auto", px: 1.25, py: 1.5 }}>
      {adminNavigation.map(group => {
        const items = group.items.filter(item => visible(item.permission));
        if (items.length === 0) return null;
        return <Box key={group.label} sx={{ mb: 1.5 }}>
          <Typography sx={{ px: 1.5, py: 0.75, fontSize: 11, fontWeight: 700,
            letterSpacing: "0.12em", textTransform: "uppercase", color: "text.secondary" }}>
            {group.label}
          </Typography>
          <List disablePadding>
            {items.map(item => {
              const selected = item.path === "/admin"
                ? location.pathname === "/admin" || location.pathname === "/admin/"
                : location.pathname.startsWith(item.path);
              return <ListItemButton key={item.path} component={RouterLink} to={item.path}
                selected={selected} onClick={onNavigate}
                sx={{ borderRadius: 1.25, mb: 0.25, minHeight: 42,
                  "&.Mui-selected": {
                    backgroundColor: theme => alpha(theme.palette.primary.main, 0.13),
                    color: "primary.main",
                    "& .MuiListItemIcon-root": { color: "primary.main" },
                    "&:hover": { backgroundColor: theme => alpha(theme.palette.primary.main, 0.18) },
                  } }}>
                <ListItemIcon sx={{ minWidth: 38, color: "text.secondary" }}>
                  {item.icon}
                </ListItemIcon>
                <ListItemText primary={item.label}
                  primaryTypographyProps={{ fontSize: 14, fontWeight: selected ? 600 : 500 }} />
              </ListItemButton>;
            })}
          </List>
        </Box>;
      })}
    </Box>
    <Divider />
    <Box sx={{ p: 2 }}>
      <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>
        {auth.contexts?.display_name ?? auth.contexts?.login}
      </Typography>
      <Typography sx={{ fontSize: 12, color: "text.secondary" }}>
        {auth.selected?.unit.name}
      </Typography>
    </Box>
  </Box>;
}

export function AdminShell({ theme, onToggleTheme, children }: {
  theme: Theme; onToggleTheme: () => void; children: ReactNode;
}) {
  const auth = useOperationsAuth();
  const [mobileOpen, setMobileOpen] = useState(false);
  const [userAnchor, setUserAnchor] = useState<HTMLElement | null>(null);
  const initials = (auth.contexts?.display_name ?? auth.contexts?.login ?? "?")
    .trim().split(/\s+/).slice(0, 2).map(part => part[0]?.toUpperCase()).join("");

  return <Box sx={{ display: "flex", minHeight: "100vh", backgroundColor: "background.default" }}>
    <Box component="nav" sx={{ width: { md: drawerWidth }, flexShrink: { md: 0 } }}
      aria-label="Navegação administrativa">
      <Drawer variant="temporary" open={mobileOpen} onClose={() => setMobileOpen(false)}
        ModalProps={{ keepMounted: true }}
        sx={{ display: { xs: "block", md: "none" },
          "& .MuiDrawer-paper": { width: drawerWidth } }}>
        <SidebarContent onNavigate={() => setMobileOpen(false)} />
      </Drawer>
      <Drawer variant="permanent" open
        sx={{ display: { xs: "none", md: "block" },
          "& .MuiDrawer-paper": { width: drawerWidth, boxSizing: "border-box",
            borderRight: 1, borderColor: "divider" } }}>
        <SidebarContent />
      </Drawer>
    </Box>

    <Box sx={{ flex: 1, minWidth: 0, display: "flex", flexDirection: "column" }}>
      <AppBar position="sticky" color="inherit" elevation={0}
        sx={{ borderBottom: 1, borderColor: "divider",
          backgroundColor: theme => alpha(theme.palette.background.paper, 0.92),
          backdropFilter: "blur(10px)" }}>
        <Toolbar sx={{ gap: 1.5, minHeight: 64 }}>
          <IconButton edge="start" onClick={() => setMobileOpen(true)}
            sx={{ display: { md: "none" } }} aria-label="Abrir menu">
            <MenuRounded />
          </IconButton>
          <Box sx={{ flex: 1 }} />
          {auth.establishments.length > 1 && <TextField select size="small"
            label="Filial" value={auth.establishmentId}
            onChange={event => auth.setEstablishmentId(event.target.value)}
            sx={{ minWidth: 220, display: { xs: "none", sm: "block" } }}>
            {auth.establishments.map(item => <MenuItem key={item.unit.id} value={item.unit.id}>
              {item.company.name} · {item.unit.name}
            </MenuItem>)}
          </TextField>}
          <Tooltip title={theme === "dark" ? "Tema claro" : "Tema escuro"}>
            <IconButton onClick={onToggleTheme} aria-label="Alternar tema">
              {theme === "dark" ? <LightModeRounded /> : <DarkModeRounded />}
            </IconButton>
          </Tooltip>
          <IconButton onClick={event => setUserAnchor(event.currentTarget)}
            aria-label="Menu do usuário">
            <Avatar sx={{ width: 34, height: 34, fontSize: 14, fontWeight: 600,
              backgroundColor: "primary.main" }}>{initials}</Avatar>
          </IconButton>
          <Menu anchorEl={userAnchor} open={userAnchor !== null}
            onClose={() => setUserAnchor(null)}>
            <Box sx={{ px: 2, py: 1 }}>
              <Typography sx={{ fontSize: 14, fontWeight: 600 }}>
                {auth.contexts?.display_name ?? auth.contexts?.login}
              </Typography>
              <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>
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
      </AppBar>

      <Box component="main" sx={{ flex: 1, minHeight: 0, p: { xs: 2, sm: 3 }, display: "flex",
        flexDirection: "column" }}>
        {children}
      </Box>
    </Box>
  </Box>;
}
