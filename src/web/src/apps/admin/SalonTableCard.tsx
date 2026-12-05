// Cartão de mesa do mapa do salão. Componente apresentacional puro: recebe a situação já
// resolvida e só compõe a representação visual (mesa com cadeiras, situação e eventos).
import { Box, Stack, Tooltip, Typography } from "@mui/material";
import { alpha } from "@mui/material/styles";
import { useTheme } from "@mui/material/styles";
import type { ReactNode } from "react";
import CheckCircleRounded from "@mui/icons-material/CheckCircleRounded";
import NotificationsActiveRounded from "@mui/icons-material/NotificationsActiveRounded";
import ReceiptLongRounded from "@mui/icons-material/ReceiptLongRounded";
import WarningAmberRounded from "@mui/icons-material/WarningAmberRounded";
import { formatCents } from "../../shared/api/client";
import type { SalonTable } from "../../features/orders/api";
import { salonStatePalettes } from "../../shared/theme/tokens";
import type { SalonStateKey } from "../../shared/theme/tokens";
import { formatElapsed } from "./salon";
import { TableVisual } from "./TableVisual";

const pulse = {
  "@keyframes salonCallPulse": {
    "0%, 100%": { opacity: 1 },
    "50%": { opacity: 0.45 },
  },
};

function EventBadge({ label, color, children, pulse: animate }: {
  label: string; color: string; children: ReactNode; pulse?: boolean;
}) {
  return <Tooltip title={label}>
    <Box aria-label={label} sx={{ width: 21, height: 21, borderRadius: "50%", display: "grid",
      placeItems: "center", color, backgroundColor: alpha(color, 0.16),
      border: `1px solid ${alpha(color, 0.34)}`,
      "& svg": { fontSize: 13 },
      ...(animate && { ...pulse, animation: "salonCallPulse 1.8s ease-in-out infinite",
        "@media (prefers-reduced-motion: reduce)": { animation: "none" } }) }}>
      {children}
    </Box>
  </Tooltip>;
}

/** Situação textual principal: a ocupação manda na cor; a conta pedida tem precedência no texto. */
export function tableStatus(table: SalonTable): { key: SalonStateKey; label: string } {
  if (!table.order_id) return { key: "free", label: "Livre" };
  if (table.bill_requested) return { key: "bill", label: "Conta pedida" };
  if (table.order_status === "closing") return { key: "occupied", label: "Em fechamento" };
  return { key: "occupied", label: "Ocupada" };
}

export function SalonTableCard({ table, capacity, valueCents, now, onOpen, compact = false }: {
  table: SalonTable; capacity?: number | null; valueCents: number | null; now: number;
  onOpen?: (table: SalonTable) => void; compact?: boolean;
}) {
  const theme = useTheme();
  const status = tableStatus(table);
  const occupied = Boolean(table.order_id);
  // Cor base = ocupação; eventos simultâneos aparecem como indicadores sem sobrescrever o estado.
  const baseKey: SalonStateKey = occupied ? "occupied" : "free";
  const colors = salonStatePalettes[theme.palette.mode][baseKey];
  const elapsed = formatElapsed(table.opened_at, now);
  const places = capacity && capacity > 0
    ? `${capacity} ${capacity === 1 ? "lugar" : "lugares"}` : null;
  const statusColor = status.key === "bill"
    ? salonStatePalettes[theme.palette.mode].bill.accent : colors.accent;
  const elapsedText = elapsed === "—" ? "Comanda aberta"
    : elapsed === "agora" ? "agora" : `há ${elapsed}`;

  return <Box component="button" type="button" onClick={onOpen ? () => onOpen(table) : undefined}
    aria-label={`Mesa ${table.identification}: ${status.label}`}
    sx={{
      position: "relative", display: "flex", flexDirection: "column", gap: 0.5,
      minWidth: 0, p: 1.25, pt: 1.75, height: compact ? 158 : 176,
      font: "inherit", textAlign: "left", color: "inherit", cursor: onOpen ? "pointer" : "default",
      borderRadius: 2, border: 1, borderColor: "divider",
      backgroundColor: "background.paper",
      transition: "transform .18s ease, box-shadow .18s ease, border-color .18s ease",
      "&:hover": onOpen ? {
        transform: "translateY(-2px)", boxShadow: "0 8px 20px rgba(0, 0, 0, 0.10)",
        borderColor: alpha(colors.accent, 0.5),
      } : undefined,
      "&:focus-visible": { outline: `2px solid ${colors.accent}`, outlineOffset: 2 },
      "@media (prefers-reduced-motion: reduce)": {
        transition: "none", "&:hover": { transform: "none" },
      },
    }}>
    <Stack direction="row" spacing={0.5} sx={{ position: "absolute", top: 7, right: 7,
      zIndex: 1 }}>
      {table.service_pending_count > 0 && <EventBadge label="Chamado de garçom"
        color={salonStatePalettes[theme.palette.mode].call.accent} pulse>
        <NotificationsActiveRounded />
      </EventBadge>}
      {table.ready_count > 0 && <EventBadge label={`${table.ready_count} pedido(s) pronto(s)`}
        color={salonStatePalettes[theme.palette.mode].ready.accent}>
        <CheckCircleRounded />
      </EventBadge>}
      {table.bill_requested && <EventBadge label="Conta solicitada"
        color={salonStatePalettes[theme.palette.mode].bill.accent}>
        <ReceiptLongRounded />
      </EventBadge>}
      {table.commercial_pending_count > 0 && <EventBadge label="Pendência comercial"
        color={salonStatePalettes[theme.palette.mode].pending.accent}>
        <WarningAmberRounded />
      </EventBadge>}
    </Stack>

    <Box sx={{ px: 0.5, pt: 0.25 }}>
      <TableVisual identification={table.identification} capacity={capacity}
        colors={colors} label={`Mesa ${table.identification}${places ? `, ${places}` : ""}`} />
    </Box>

    <Stack direction="row" alignItems="center" justifyContent="space-between"
      spacing={1} sx={{ mt: "auto", px: 0.25 }}>
      <Typography sx={{ fontSize: 12.5, fontWeight: 600, color: statusColor }} noWrap>
        {status.label}
      </Typography>
      <Typography sx={{ fontSize: 11.5, color: "text.secondary" }} noWrap>
        {occupied ? elapsedText : places ?? "—"}
      </Typography>
    </Stack>
    {occupied && <Stack direction="row" alignItems="baseline" justifyContent="space-between"
      spacing={0.75} sx={{ px: 0.25, pb: 0.25 }}>
      <Typography sx={{ fontSize: 11.5, color: "text.secondary", minWidth: 0 }} noWrap>
        {table.people ? `${table.people} ${table.people === 1 ? "pessoa" : "pessoas"}` : "Em aberto"}
      </Typography>
      <Typography sx={{ fontSize: 13.5, fontWeight: 700, whiteSpace: "nowrap", flex: "none" }}>
        {valueCents === null ? "—" : formatCents(valueCents)}
      </Typography>
    </Stack>}
  </Box>;
}
