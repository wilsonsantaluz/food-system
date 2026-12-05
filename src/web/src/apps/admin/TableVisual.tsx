// Representação vetorial de uma mesa do salão. Parametrizada pela capacidade cadastrada: a
// quantidade de cadeiras desenhadas acompanha os lugares da mesa, e a geometria do tampo se
// adapta para manter a composição equilibrada em qualquer capacidade. Sem imagens estáticas.
import { Box } from "@mui/material";

export type TableVisualColors = { background: string; accent: string };

const MAX_DRAWN_CHAIRS = 12;
const VIEW_WIDTH = 180;
const VIEW_HEIGHT = 132;
const CENTER_X = VIEW_WIDTH / 2;
const CENTER_Y = VIEW_HEIGHT / 2;

type Geometry = { width: number; height: number; radius: number };

/** Tampo por faixa de capacidade: pequeno, circular, oval e retangular alongado. */
export function tableGeometry(chairs: number): Geometry {
  if (chairs <= 2) return { width: 58, height: 46, radius: 14 };
  if (chairs <= 4) return { width: 66, height: 66, radius: 24 };
  if (chairs <= 6) return { width: 80, height: 58, radius: 16 };
  if (chairs <= 8) return { width: 92, height: 60, radius: 18 };
  return { width: 104, height: 54, radius: 16 };
}

/** Cadeiras efetivamente desenhadas (limite visual; a capacidade textual não é truncada). */
export function drawnChairs(capacity: number | null | undefined): number {
  if (capacity === null || capacity === undefined) return 0;
  return Math.max(0, Math.min(MAX_DRAWN_CHAIRS, Math.trunc(capacity)));
}

export function TableVisual({ identification, capacity, colors, label }: {
  identification: string; capacity: number | null | undefined; colors: TableVisualColors;
  label?: string;
}) {
  const chairs = drawnChairs(capacity);
  const geometry = tableGeometry(chairs);
  const radiusX = geometry.width / 2 + 17;
  const radiusY = geometry.height / 2 + 15;
  const seats = Array.from({ length: chairs }, (_unused, index) => {
    const angle = -90 + (360 / chairs) * index;
    const radians = (angle * Math.PI) / 180;
    return {
      x: CENTER_X + radiusX * Math.cos(radians),
      y: CENTER_Y + radiusY * Math.sin(radians),
      rotation: angle + 90,
    };
  });
  const idSize = chairs <= 4 ? 23 : chairs <= 6 ? 20 : 18;
  const places = capacity && capacity > 0
    ? `${capacity} ${capacity === 1 ? "lugar" : "lugares"}` : null;

  return <Box component="svg" viewBox={`0 0 ${VIEW_WIDTH} ${VIEW_HEIGHT}`} role="img"
    aria-label={label ?? `Mesa ${identification}`}
    sx={{ display: "block", width: "100%", height: "auto", overflow: "visible",
      fontFamily: "inherit", pointerEvents: "none" }}>
    {seats.map((seat, index) => <rect key={index} className="salon-chair"
      x={seat.x - 8.5} y={seat.y - 5} width={17} height={10} rx={4}
      transform={`rotate(${seat.rotation} ${seat.x} ${seat.y})`}
      fill={colors.accent} fillOpacity={0.24}
      stroke={colors.accent} strokeOpacity={0.55} strokeWidth={1} />)}
    <rect x={CENTER_X - geometry.width / 2} y={CENTER_Y - geometry.height / 2}
      width={geometry.width} height={geometry.height} rx={geometry.radius}
      fill={colors.background} stroke={colors.accent} strokeWidth={1.5} />
    <text x={CENTER_X} y={CENTER_Y + (places ? -1 : 6)} textAnchor="middle"
      fontSize={idSize} fontWeight={600} fill={colors.accent}>{identification}</text>
    {places && <text x={CENTER_X} y={CENTER_Y + 16} textAnchor="middle" fontSize={10.5}
      fill={colors.accent} fillOpacity={0.8}>{places}</text>}
  </Box>;
}
