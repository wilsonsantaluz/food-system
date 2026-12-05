// Cartão de mesa usado no mapa do salão. Componente puramente apresentacional:
// não dispara consultas e recebe a situação já resolvida pelas funções de salon.ts.
import { Box, Stack, Typography } from "@mui/material";
import { alpha } from "@mui/material/styles";
import type { Theme } from "@mui/material/styles";
import { formatCents } from "../../shared/api/client";
import type { SalonTable } from "../../features/orders/api";
import { StatusBadge } from "../../shared/components/admin/primitives";
import type { Tone } from "../../shared/components/admin/primitives";
import { channelLabel, formatElapsed, tableSignal } from "./salon";

function toneColor(theme: Theme, tone: Tone): string {
  switch (tone) {
    case "success": return theme.palette.success.main;
    case "warning": return theme.palette.warning.main;
    case "danger": return theme.palette.error.main;
    case "info": return theme.palette.secondary.main;
    default: return theme.palette.text.secondary;
  }
}

export function SalonTableCard({ table, valueCents, now }: {
  table: SalonTable; valueCents: number | null; now: number;
}) {
  const signal = tableSignal(table);
  const occupied = Boolean(table.order_id);
  const elapsed = formatElapsed(table.opened_at, now);
  const openedText = elapsed === "—" ? "aberta"
    : elapsed === "agora" ? "aberta agora" : `aberta há ${elapsed}`;
  return <Box component="article" aria-label={`Mesa ${table.identification}: ${signal.label}`}
    sx={theme => {
      const color = toneColor(theme, signal.tone);
      return {
        display: "flex", flexDirection: "column", gap: 1, minWidth: 0, minHeight: 172,
        p: 2, borderRadius: 2, border: 1, borderColor: alpha(color, 0.38),
        backgroundColor: alpha(color, 0.06),
      };
    }}>
    <Stack direction="row" justifyContent="space-between" alignItems="flex-start" spacing={1}>
      <Box sx={{ minWidth: 0 }}>
        <Typography sx={{ fontFamily: theme => theme.typography.h1.fontFamily,
          fontSize: 22, lineHeight: 1.1, fontWeight: 500 }}>{table.identification}</Typography>
        <Typography sx={{ fontSize: 12.5, color: "text.secondary" }}>
          {table.room_name}
        </Typography>
      </Box>
      <StatusBadge label={signal.label} tone={signal.tone} />
    </Stack>

    {occupied ? <>
      <Typography sx={{ fontSize: 13.5, color: "text.secondary" }}>
        {table.order_number ? `Comanda #${table.order_number}` : "Comanda aberta"}
        {table.channel ? ` · ${channelLabel(table.channel)}` : ""}
      </Typography>
      <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
        {table.opened_by_name ? `Atendente: ${table.opened_by_name}` : "Atendente não informado"}
        {" · "}{openedText}
      </Typography>
      {table.people !== null && table.people !== undefined &&
        <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
          {table.people} {table.people === 1 ? "pessoa" : "pessoas"}
        </Typography>}
      {(table.ready_count > 0 || table.preparing_count > 0) &&
        <Typography sx={{ fontSize: 13, color: "text.secondary" }}>
          {table.ready_count > 0 ? `${table.ready_count} pronto(s)` : ""}
          {table.ready_count > 0 && table.preparing_count > 0 ? " · " : ""}
          {table.preparing_count > 0 ? `${table.preparing_count} em preparo` : ""}
        </Typography>}
      <Box sx={{ mt: "auto", display: "flex", alignItems: "baseline",
        justifyContent: "space-between", gap: 1 }}>
        <Typography sx={{ fontSize: 12, letterSpacing: "0.06em", textTransform: "uppercase",
          fontWeight: 700, color: "text.secondary" }}>Em aberto</Typography>
        <Typography sx={{ fontSize: 16, fontWeight: 600, whiteSpace: "nowrap" }}>
          {valueCents === null ? "—" : formatCents(valueCents)}
        </Typography>
      </Box>
    </> : <Typography sx={{ mt: "auto", fontSize: 13, color: "text.secondary" }}>
      Disponível para atendimento.
    </Typography>}
  </Box>;
}
