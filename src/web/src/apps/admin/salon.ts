// Regras de apresentação do salão no console. A situação operacional vem inteira da API
// (SalonBoard/Orders); aqui só agrupamos mesas, rotulamos estados e formatamos tempo.
import type { Tone } from "../../shared/components/admin/primitives";
import type { Order, OrderChannel, OrderStatus, SalonTable } from "../../features/orders/api";

export type RoomGroup = { roomId: string; roomName: string; tables: SalonTable[] };

export type TableSignal = { key: "free" | "occupied" | "closing" | "call" | "bill";
  label: string; tone: Tone };

/** Agrupa na ordem em que o servidor devolveu (ambiente, posição da mesa). */
export function groupTablesByRoom(tables: readonly SalonTable[]): RoomGroup[] {
  const groups = new Map<string, RoomGroup>();
  for (const table of tables) {
    const group = groups.get(table.room_id);
    if (group) {
      group.tables.push(table);
    } else {
      groups.set(table.room_id, {
        roomId: table.room_id, roomName: table.room_name, tables: [table],
      });
    }
  }
  return [...groups.values()];
}

/** Sinal principal da mesa. Conta pedida e chamado têm prioridade sobre a ocupação. */
export function tableSignal(table: SalonTable): TableSignal {
  if (table.bill_requested) return { key: "bill", label: "Conta pedida", tone: "warning" };
  if (table.service_pending_count > 0) {
    return { key: "call", label: "Chamado", tone: "warning" };
  }
  if (table.order_id) {
    return table.order_status === "closing"
      ? { key: "closing", label: "Em fechamento", tone: "warning" }
      : { key: "occupied", label: "Comanda aberta", tone: "info" };
  }
  return { key: "free", label: "Livre", tone: "success" };
}

/** Marca a mesa apenas como ocupada (sem comanda aberta permanece livre). */
export function isOccupied(table: SalonTable): boolean {
  return Boolean(table.order_id);
}

/** Índice por id para cruzar a comanda do quadro com o valor em aberto da lista de pedidos. */
export function indexOrdersById(orders: readonly Order[]): Map<string, Order> {
  const map = new Map<string, Order>();
  for (const order of orders) map.set(order.id, order);
  return map;
}

/** Total da comanda em aberto; null quando a lista de pedidos não está disponível. */
export function orderValueCents(orderId: string | null,
  orders: ReadonlyMap<string, Order>): number | null {
  if (!orderId) return null;
  const order = orders.get(orderId);
  return typeof order?.total_cents === "number" ? order.total_cents : null;
}

const SECONDS_PER_MINUTE = 60;
const MINUTES_PER_HOUR = 60;
const HOURS_PER_DAY = 24;

/** Tempo desde a abertura, em linguagem curta: agora, 12 min, 1 h 05 min, 2 d 3 h. */
export function formatElapsed(openedAt: string | null | undefined, now: number): string {
  if (!openedAt) return "—";
  const started = Date.parse(openedAt);
  if (Number.isNaN(started)) return "—";
  const seconds = Math.max(0, Math.floor((now - started) / 1000));
  if (seconds < SECONDS_PER_MINUTE) return "agora";
  const minutes = Math.floor(seconds / SECONDS_PER_MINUTE);
  if (minutes < MINUTES_PER_HOUR) return `${minutes} min`;
  const hours = Math.floor(minutes / MINUTES_PER_HOUR);
  const restMinutes = minutes % MINUTES_PER_HOUR;
  if (hours < HOURS_PER_DAY) {
    return restMinutes > 0 ? `${hours} h ${restMinutes} min` : `${hours} h`;
  }
  const days = Math.floor(hours / HOURS_PER_DAY);
  const restHours = hours % HOURS_PER_DAY;
  return restHours > 0 ? `${days} d ${restHours} h` : `${days} d`;
}

const channelLabels: Record<OrderChannel, string> = {
  salon: "Salão",
  counter: "Balcão",
  pickup: "Retirada",
  delivery: "Delivery",
};

export function channelLabel(channel: OrderChannel | null | undefined): string {
  return channel ? channelLabels[channel] : "—";
}

const statusLabels: Record<OrderStatus, { label: string; tone: Tone }> = {
  open: { label: "Aberta", tone: "info" },
  closing: { label: "Em fechamento", tone: "warning" },
  paid: { label: "Paga", tone: "success" },
  cancelled: { label: "Cancelada", tone: "neutral" },
};

export function orderStatusLabel(status: OrderStatus | null | undefined): string {
  return status ? statusLabels[status].label : "—";
}

export function orderStatusTone(status: OrderStatus | null | undefined): Tone {
  return status ? statusLabels[status].tone : "neutral";
}

/** Busca local auxiliar da lista de atendimentos; o recorte oficial é o servidor. */
export function orderMatchesSearch(order: Order, term: string): boolean {
  const text = term.trim().toLocaleLowerCase("pt-BR");
  if (!text) return true;
  const haystack = [
    String(order.number),
    order.table_identification ?? "",
    order.customer_name ?? "",
    channelLabel(order.channel),
    orderStatusLabel(order.status),
  ].join(" ").toLocaleLowerCase("pt-BR");
  return haystack.includes(text);
}
