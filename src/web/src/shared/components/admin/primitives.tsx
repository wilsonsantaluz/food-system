import type { ReactNode } from "react";
import {
  Alert, Box, Button, CircularProgress, IconButton, Menu, MenuItem, Skeleton, Stack, Toolbar,
  Tooltip, Typography,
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
  return <Stack direction={{ xs: "column", sm: "row" }} spacing={1.5}
    justifyContent="space-between" alignItems={{ xs: "flex-start", sm: "center" }}
    useFlexGap sx={{ mb: 2 }}>
    <Box sx={{ minWidth: 0 }}>
      <Typography component="h1" sx={{ fontWeight: 600, fontSize: 23, lineHeight: 1.25,
        letterSpacing: "-0.01em", color: "text.primary" }}>{title}</Typography>
      {description && <Typography sx={{ mt: 0.25, color: "text.secondary", fontSize: 13.5,
        maxWidth: 820, lineHeight: 1.5 }}>{description}</Typography>}
    </Box>
    {actions && <Stack direction="row" spacing={1} useFlexGap flexWrap="wrap">{actions}</Stack>}
  </Stack>;
}

export function SearchInput({ value, onChange, placeholder = "Buscar…", label = "Buscar" }: {
  value: string; onChange: (value: string) => void; placeholder?: string; label?: string;
}) {
  return <Box sx={{ position: "relative", display: "flex", alignItems: "center", minWidth: 210 }}>
    <SearchRounded sx={{ position: "absolute", left: 10, color: "text.secondary",
      pointerEvents: "none", fontSize: 18 }} />
    <Box component="input" type="search" aria-label={label} value={value}
      placeholder={placeholder} onChange={event => onChange(event.target.value)}
      sx={theme => ({
        width: "100%", height: 34, pl: 4, pr: 1.25, fontSize: 13, color: "text.primary",
        border: `1px solid ${theme.palette.divider}`, borderRadius: 1,
        backgroundColor: theme.palette.background.paper, outline: "none",
        "&:focus-visible": { borderColor: theme.palette.primary.main,
          boxShadow: `0 0 0 2px ${alpha(theme.palette.primary.main, 0.16)}` },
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

export function EmptyState({ title, description, action, icon }: {
  title: string; description?: ReactNode; action?: ReactNode; icon?: ReactNode;
}) {
  return <Stack alignItems="center" justifyContent="center" spacing={0.75} sx={{
    px: 3, py: 5, textAlign: "center", color: "text.secondary" }}>
    <Box aria-hidden="true" sx={{ width: 38, height: 38, mb: 0.5, borderRadius: "50%",
      border: 1, borderColor: "divider", display: "grid", placeItems: "center",
      fontSize: 17, color: "text.secondary", "& svg": { fontSize: 20 } }}>
      {icon ?? "⌂"}
    </Box>
    <Typography sx={{ color: "text.primary", fontWeight: 600, fontSize: 14 }}>{title}</Typography>
    {description && <Typography sx={{ fontSize: 12.5, maxWidth: 420, lineHeight: 1.5 }}>
      {description}</Typography>}
    {action && <Box sx={{ mt: 1 }}>{action}</Box>}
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
    return {
      px: 1.75, py: 1.5, height: "100%", minHeight: 94, borderRadius: 1.5,
      border: `1px solid ${theme.palette.divider}`,
      backgroundColor: theme.palette.background.paper,
      display: "flex", alignItems: "flex-start", gap: 1.25,
    };
  }}>
    {icon && <Box sx={theme => {
      const color = toneColor(theme, tone);
      return { width: 30, height: 30, borderRadius: 1, flex: "none", display: "grid",
        placeItems: "center", color, backgroundColor: alpha(color, 0.1),
        "& svg": { fontSize: 18 } };
    }}>{icon}</Box>}
    <Box sx={{ minWidth: 0, flex: 1 }}>
      <Typography sx={{ fontSize: 11.5, fontWeight: 600, letterSpacing: "0.02em",
        color: "text.secondary", lineHeight: 1.3 }} noWrap>{label}</Typography>
      <Typography sx={{ fontSize: 22, fontWeight: 600, lineHeight: 1.3, color: "text.primary",
        mt: 0.25, whiteSpace: "nowrap" }}>{value}</Typography>
      {hint && <Typography sx={{ fontSize: 11.5, color: "text.secondary", lineHeight: 1.35,
        mt: 0.25, overflow: "hidden", textOverflow: "ellipsis", display: "-webkit-box",
        WebkitLineClamp: 2, WebkitBoxOrient: "vertical" }}>{hint}</Typography>}
    </Box>
  </Box>;
}

export type ContextMenuAction = { label: string; onClick: () => void; disabled?: boolean;
  tone?: "danger" };

/** Ação de linha compacta com ícone e tooltip; nunca texto repetido em cada linha. */
export function RowAction({ label, icon, onClick, tone = "neutral", disabled }: {
  label: string; icon: ReactNode; onClick: () => void; tone?: "danger" | "neutral";
  disabled?: boolean;
}) {
  return <Tooltip title={label}>
    <span>
      <IconButton size="small" aria-label={label} disabled={disabled} onClick={onClick}
        sx={{ p: 0.5, color: tone === "danger" ? "error.main" : "text.secondary",
          "&:hover": { color: tone === "danger" ? "error.main" : "text.primary",
            backgroundColor: "action.hover" }, "& svg": { fontSize: 18 } }}>
        {icon}
      </IconButton>
    </span>
  </Tooltip>;
}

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
