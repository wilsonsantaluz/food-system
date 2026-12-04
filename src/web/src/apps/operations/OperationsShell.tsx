import { Box, Button, FormControl, IconButton, InputLabel, MenuItem, Select, Stack, Toolbar, Typography } from "@mui/material";
import { alpha } from "@mui/material/styles";
import { DarkMode, LightMode, Logout, PointOfSale, ReceiptLong, SoupKitchen } from "@mui/icons-material";
import type { SvgIconComponent } from "@mui/icons-material";
import type { ReactNode } from "react";
import { Link as RouterLink, useLocation } from "react-router-dom";
import { useOnlineStatus } from "../../shared/hooks/useOnlineStatus";
import type { Theme } from "../../shared/theme/preference";
import { palettes, typography } from "../../shared/theme/tokens";
import { useOperationsAuth } from "./AuthContext";
import { visibleModules } from "./moduleAccess";
import type { ModuleId, OperationalModule } from "./moduleAccess";
import { ConnectionBanner, ConnectionStatus } from "./components/ConnectionBanner";

const moduleIcons: Record<ModuleId, SvgIconComponent> = {
  pdv: PointOfSale,
  pedidos: ReceiptLong,
  cozinha: SoupKitchen,
};

export function OperationsShell({ module, theme, onToggleTheme, headerExtra, children }: {
  module: OperationalModule;
  theme: Theme;
  onToggleTheme: () => void;
  headerExtra?: ReactNode;
  children: ReactNode;
}) {
  const auth = useOperationsAuth();
  const online = useOnlineStatus();
  const location = useLocation();
  const modules = auth.contexts ? visibleModules(auth.contexts.permissions) : [];

  return <Box sx={{ minHeight: "100vh", bgcolor: "background.default" }}>
    <Box component="a" href="#content" sx={{
      position: "fixed", top: -64, left: 8, zIndex: 2000, bgcolor: "background.paper",
      px: 2, py: 1, borderRadius: 1, border: 1, borderColor: "divider",
      "&:focus": { top: 8 },
    }}>Ir ao conteúdo</Box>
    <Box component="header" sx={{
      position: "sticky", top: 0, zIndex: 1100,
      bgcolor: alpha(theme === "light" ? "#fffdf7" : "#17231d", 0.86),
      backdropFilter: "blur(16px)", WebkitBackdropFilter: "blur(16px)",
      borderBottom: 1, borderColor: "divider",
      boxShadow: "0 10px 30px -26px rgba(16,38,29,0.6)",
      "&::before": {
        content: '""', position: "absolute", inset: "0 0 auto", height: 3,
        background: `linear-gradient(90deg, ${palettes[theme].primary}, ${palettes[theme].sage} 58%, ${palettes[theme].champagne})`,
      },
    }}>
      <Toolbar disableGutters sx={{ maxWidth: 1440, mx: "auto", width: "100%", minHeight: 64,
        px: { xs: 2, md: 3 }, py: 1, gap: 1, flexWrap: "wrap", alignItems: "center" }}>
        <Typography component="span" sx={{ fontSize: 21, fontWeight: 400,
          fontFamily: typography.headingFamily, letterSpacing: "0.01em", color: "primary.main",
          whiteSpace: "nowrap" }}>RhemAlice-Food</Typography>
        <Box component="span" sx={{ width: 4, height: 4, borderRadius: "50%", bgcolor: "secondary.main",
          display: { xs: "none", sm: "inline-block" } }} aria-hidden="true" />
        <Typography component="span" sx={{ fontSize: 15, fontWeight: 600, whiteSpace: "nowrap",
          color: "text.secondary" }}>
          {module.label}
        </Typography>
        <Box component="span" sx={{ display: { xs: "none", sm: "inline" }, color: "text.secondary" }}>
          {auth.contexts?.display_name}
        </Box>
        <Box sx={{ flex: 1, minWidth: 8 }} />
        {auth.establishments.length > 1 && <FormControl size="small"
          sx={{ minWidth: { xs: "100%", sm: 220 }, order: { xs: 3, sm: 0 } }}>
          <InputLabel id="establishment-label">Estabelecimento</InputLabel>
          <Select labelId="establishment-label" label="Estabelecimento" value={auth.establishmentId}
            onChange={event => auth.setEstablishmentId(event.target.value)}>
            {auth.establishments.map(item => <MenuItem key={item.unit.id} value={item.unit.id}>
              {item.company.name} · {item.unit.name}
            </MenuItem>)}
          </Select>
        </FormControl>}
        {headerExtra}
        <ConnectionStatus online={online} />
        <IconButton aria-label={`Tema ${theme === "light" ? "claro" : "escuro"}`} onClick={onToggleTheme}
          sx={{ minWidth: 48, minHeight: 48 }}>
          {theme === "light" ? <DarkMode /> : <LightMode />}
        </IconButton>
        <Button onClick={() => void auth.signOut()} startIcon={<Logout />} sx={{ minHeight: 48 }}>
          Sair
        </Button>
      </Toolbar>
      <Box component="nav" aria-label="Módulos operacionais" sx={{ maxWidth: 1440, mx: "auto",
        width: "100%", px: { xs: 2, md: 3 }, pb: 1, display: "flex", gap: 1, flexWrap: "wrap" }}>
        {modules.map(item => {
          const Icon = moduleIcons[item.id];
          const active = location.pathname === item.path || location.pathname.startsWith(`${item.path}/`);
          return <Button key={item.id} component={RouterLink} to={item.path} startIcon={<Icon />}
            aria-current={active ? "page" : undefined}
            variant={active ? "contained" : "text"} sx={{ minHeight: 48 }}>
            {item.label}
          </Button>;
        })}
      </Box>
    </Box>
    <Box component="main" id="content" sx={{ maxWidth: 1440, mx: "auto", px: { xs: 2, md: 3 },
      py: { xs: 2, md: 3 } }}>
      <ConnectionBanner online={online} />
      {children}
    </Box>
  </Box>;
}

export function AccessDeniedPage({ module, theme, onToggleTheme }: {
  module: OperationalModule;
  theme: Theme;
  onToggleTheme: () => void;
}) {
  const auth = useOperationsAuth();
  const online = useOnlineStatus();
  const allowed = auth.contexts ? visibleModules(auth.contexts.permissions) : [];
  return <OperationsShell module={module} theme={theme} onToggleTheme={onToggleTheme}>
    <Stack spacing={2} sx={{ maxWidth: 640 }}>
      <Typography variant="h2" sx={{ fontSize: 24 }}>Acesso não autorizado</Typography>
      <Typography color="text.secondary">
        Seu perfil não tem as permissões necessárias para o módulo {module.label}.
      </Typography>
      {allowed.length > 0 && <Box sx={{ display: "flex", gap: 1, flexWrap: "wrap" }}>
        {allowed.map(item => <Button key={item.id} component={RouterLink} to={item.path}
          variant="outlined" sx={{ minHeight: 48 }}>{item.label}</Button>)}
      </Box>}
      {allowed.length === 0 && <Typography color="text.secondary">
        Seu perfil não tem nenhum módulo operacional liberado. Fale com o administrador.
      </Typography>}
      {!online && <Typography color="warning.main">Sem conexão com a rede.</Typography>}
    </Stack>
  </OperationsShell>;
}
