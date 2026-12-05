import type { ReactNode } from "react";
import {
  Alert, Box, Button, CircularProgress, IconButton, Menu, MenuItem, Skeleton, Stack, Toolbar,
  Typography,
} from "@mui/material";
import { alpha } from "@mui/material/styles";
import MoreVertRounded from "@mui/icons-material/MoreVertRounded";
import SearchRounded from "@mui/icons-material/SearchRounded";
import { useState } from "react";
import type { Theme } from "@mui/material/styles";

export type Tone = "success" | "warning" | "danger" | "neutral" | "info";

function toneColor(theme: Theme, tone: Tone): string {
  switch (tone) {
    case "success": return theme.palette.success.main;
    case "warning": return theme.palette.warning.main;
    case "danger": return theme.palette.error.main;
    case "info": return theme.palette.secondary.main;
    default: return theme.palette.text.secondary;
  }
}

export function StatusBadge({ label, tone = "neutral" }: { label: string; tone?: Tone }) {
  return <Box component="span" sx={theme => {
    const color = toneColor(theme, tone);
    return {
      display: "inline-flex", alignItems: "center", gap: 0.75, px: 1.1, py: 0.3,
      borderRadius: 999, border: `1px solid ${alpha(color, 0.42)}`,
      backgroundColor: alpha(color, 0.1), color, fontSize: 12.5, fontWeight: 600,
      lineHeight: 1.4, whiteSpace: "nowrap",
      "&::before": { content: '""', width: 6, height: 6, borderRadius: "50%",
        backgroundColor: color, flex: "none" },
    };
  }}>{label}</Box>;
}

export function PageHeader({ title, description, actions }: {
  title: string; description?: ReactNode; actions?: ReactNode;
}) {
  return <Stack direction={{ xs: "column", sm: "row" }} spacing={2}
    justifyContent="space-between" alignItems={{ xs: "flex-start", sm: "center" }}
    useFlexGap sx={{ mb: 3 }}>
    <Box sx={{ minWidth: 0 }}>
      <Typography component="h1" sx={{
        fontFamily: theme => theme.typography.h1.fontFamily, fontWeight: 400,
        fontSize: { xs: 24, sm: 28 }, lineHeight: 1.2, color: "text.primary",
      }}>{title}</Typography>
      {description && <Typography sx={{ mt: 0.5, color: "text.secondary", fontSize: 14.5,
        maxWidth: 720, lineHeight: 1.55 }}>{description}</Typography>}
    </Box>
    {actions && <Stack direction="row" spacing={1} useFlexGap flexWrap="wrap">{actions}</Stack>}
  </Stack>;
}

export function SearchInput({ value, onChange, placeholder = "Buscar…", label = "Buscar" }: {
  value: string; onChange: (value: string) => void; placeholder?: string; label?: string;
}) {
  return <Box sx={{ position: "relative", display: "flex", alignItems: "center", minWidth: 220 }}>
    <SearchRounded fontSize="small" sx={{ position: "absolute", left: 12, color: "text.secondary",
      pointerEvents: "none" }} />
    <Box component="input" type="search" aria-label={label} value={value}
      placeholder={placeholder} onChange={event => onChange(event.target.value)}
      sx={theme => ({
        width: "100%", height: 40, pl: 4.5, pr: 1.5, fontSize: 14.5, color: "text.primary",
        border: `1px solid ${theme.palette.divider}`, borderRadius: 1,
        backgroundColor: theme.palette.background.paper, outline: "none",
        "&:focus-visible": { borderColor: theme.palette.primary.main,
          boxShadow: `0 0 0 3px ${alpha(theme.palette.primary.main, 0.14)}` },
        "&::placeholder": { color: theme.palette.text.secondary },
      })} />
  </Box>;
}

export function GridToolbar({ search, onSearch, children, actions }: {
  search?: string; onSearch?: (value: string) => void; children?: ReactNode; actions?: ReactNode;
}) {
  return <Toolbar disableGutters sx={{ gap: 1.25, flexWrap: "wrap", px: 2, py: 1.25,
    minHeight: "unset !important", borderBottom: 1, borderColor: "divider",
    backgroundColor: theme => alpha(theme.palette.background.default, 0.5) }}>
    {onSearch && <SearchInput value={search ?? ""} onChange={onSearch} />}
    {children}
    <Box sx={{ flex: 1 }} />
    {actions}
  </Toolbar>;
}

export function EmptyState({ title, description, action }: {
  title: string; description?: ReactNode; action?: ReactNode;
}) {
  return <Stack alignItems="center" justifyContent="center" spacing={1} sx={{
    px: 4, py: 7, textAlign: "center", color: "text.secondary" }}>
    <Box aria-hidden="true" sx={{ width: 44, height: 44, mb: 1, borderRadius: "50%",
      border: 1, borderColor: "divider", display: "grid", placeItems: "center",
      fontFamily: theme => theme.typography.h1.fontFamily, fontSize: 20, color: "secondary.main" }}>
      ⌂
    </Box>
    <Typography sx={{ color: "text.primary", fontWeight: 600, fontSize: 15.5 }}>{title}</Typography>
    {description && <Typography sx={{ fontSize: 14, maxWidth: 460, lineHeight: 1.55 }}>
      {description}</Typography>}
    {action && <Box sx={{ mt: 1.5 }}>{action}</Box>}
  </Stack>;
}

export function LoadingState({ label = "Carregando…", rows = 5 }: { label?: string; rows?: number }) {
  return <Stack spacing={1.25} sx={{ p: 2.5 }} aria-busy="true" aria-label={label}>
    {Array.from({ length: rows }, (_, index) =>
      <Skeleton key={index} variant="rounded" height={38} />)}
  </Stack>;
}

export function ErrorState({ message, onRetry }: { message: string; onRetry?: () => void }) {
  return <Box sx={{ p: 2.5 }}>
    <Alert severity="error" action={onRetry
      ? <Button color="inherit" size="small" onClick={onRetry}>Tentar novamente</Button> : undefined}>
      {message}
    </Alert>
  </Box>;
}

export function PermissionGuard({ permissions, required, children, fallback = null }: {
  permissions: readonly string[]; required: string | readonly string[];
  children: ReactNode; fallback?: ReactNode;
}) {
  const list = typeof required === "string" ? [required] : required;
  return <>{list.every(permission => permissions.includes(permission)) ? children : fallback}</>;
}

export function DashboardCard({ label, value, hint, tone = "neutral", icon }: {
  label: string; value: ReactNode; hint?: ReactNode; tone?: Tone; icon?: ReactNode;
}) {
  return <Box sx={theme => {
    const color = toneColor(theme, tone);
    return {
      p: 2.5, height: "100%", borderRadius: 2,
      border: `1px solid ${theme.palette.divider}`,
      backgroundColor: theme.palette.background.paper,
      boxShadow: theme.palette.mode === "light" ? "0 10px 30px -24px rgba(32,48,42,0.45)" : "none",
      borderTop: `3px solid ${alpha(color, tone === "neutral" ? 0.35 : 0.8)}`,
      display: "flex", flexDirection: "column", gap: 0.5,
    };
  }}>
    <Stack direction="row" alignItems="center" spacing={1} sx={{ color: "text.secondary" }}>
      {icon}
      <Typography sx={{ fontSize: 12.5, letterSpacing: "0.08em", textTransform: "uppercase",
        fontWeight: 700 }}>{label}</Typography>
    </Stack>
    <Typography sx={{ fontFamily: theme => theme.typography.h1.fontFamily, fontSize: 32,
      lineHeight: 1.15, color: "text.primary" }}>{value}</Typography>
    {hint && <Typography sx={{ fontSize: 13.5, color: "text.secondary", lineHeight: 1.5 }}>
      {hint}</Typography>}
  </Box>;
}

export type ContextMenuAction = { label: string; onClick: () => void; disabled?: boolean;
  tone?: "danger" };

export function ContextMenu({ actions, label = "Ações" }: {
  actions: ContextMenuAction[]; label?: string;
}) {
  const [anchor, setAnchor] = useState<HTMLElement | null>(null);
  return <>
    <IconButton size="small" aria-label={label} onClick={event => setAnchor(event.currentTarget)}>
      <MoreVertRounded fontSize="small" />
    </IconButton>
    <Menu anchorEl={anchor} open={anchor !== null} onClose={() => setAnchor(null)}>
      {actions.map(action => <MenuItem key={action.label} disabled={action.disabled}
        onClick={() => { setAnchor(null); action.onClick(); }}
        sx={action.tone === "danger" ? { color: "error.main" } : undefined}>
        {action.label}
      </MenuItem>)}
    </Menu>
  </>;
}

export function SectionCard({ title, description, children, actions }: {
  title: string; description?: ReactNode; children: ReactNode; actions?: ReactNode;
}) {
  return <Box component="section" sx={{
    border: 1, borderColor: "divider", borderRadius: theme => `${theme.shape.borderRadius}px`,
    backgroundColor: "background.paper", overflow: "hidden",
  }}>
    <Stack direction="row" justifyContent="space-between" alignItems="center"
      sx={{ px: 2.5, py: 1.75, borderBottom: 1, borderColor: "divider" }} spacing={2}>
      <Box>
        <Typography sx={{ fontWeight: 600, fontSize: 15.5 }}>{title}</Typography>
        {description && <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
          {description}</Typography>}
      </Box>
      {actions}
    </Stack>
    {children}
  </Box>;
}

export function BusyOverlay({ label = "Salvando…" }: { label?: string }) {
  return <Stack direction="row" spacing={1.25} alignItems="center" sx={{ color: "text.secondary",
    fontSize: 14 }}>
    <CircularProgress size={16} /> {label}
  </Stack>;
}
