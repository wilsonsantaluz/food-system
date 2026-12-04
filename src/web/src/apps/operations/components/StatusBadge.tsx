import { Chip } from "@mui/material";
import { useTheme } from "@mui/material/styles";
import { AccessTime, Cancel, CheckCircle, DeliveryDining, LocalFireDepartment, PointOfSale } from "@mui/icons-material";
import type { SvgIconComponent } from "@mui/icons-material";
import { operationalStates } from "../../../shared/theme/tokens";
import type { OperationalState } from "../../../shared/theme/tokens";

const labels: Record<OperationalState, string> = {
  waiting: "Aguardando",
  preparing: "Em preparação",
  ready: "Pronto",
  delivered: "Entregue",
  cancelled: "Cancelado",
  closing: "Em fechamento",
};

const icons: Record<OperationalState, SvgIconComponent> = {
  waiting: AccessTime,
  preparing: LocalFireDepartment,
  ready: CheckCircle,
  delivered: DeliveryDining,
  cancelled: Cancel,
  closing: PointOfSale,
};

/** Estado sempre com texto e ícone; a cor é reforço, nunca a única informação. */
export function StatusBadge({ state }: { state: OperationalState }) {
  const theme = useTheme();
  const color = operationalStates[theme.palette.mode][state];
  const Icon = icons[state];
  return <Chip icon={<Icon aria-hidden="true" />} label={labels[state]} size="small"
    sx={{ color, borderColor: color, bgcolor: "transparent", fontWeight: 700,
      "& .MuiChip-icon": { color } }} variant="outlined" />;
}
