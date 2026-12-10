// Carrinho do tablet (Fase 9.4): só memória, preso ao atendimento (comanda) da mesa.
//
// - Os valores aqui são só para exibição. O servidor recalcula tudo no envio com as regras do
//   Desktop; o carrinho manda apenas o total que o consumidor viu (expected_total_cents) para o
//   servidor detectar mudança de preço e pedir nova confirmação. Nada de preço unitário vai no envio.
// - Validação e cálculo espelham TOptionRules (Delphi): limites de respostas e de quantidade por
//   pergunta; adicional cobrado por unidade do produto; grupo "average" troca o preço do item pela
//   média ponderada dos sabores (arredondamento só no valor final, meio para cima).
// - Produtos iguais com personalizações diferentes são linhas diferentes (assinatura); a mesma
//   personalização soma a quantidade.
import type { TabletMenuItem, TabletOptionGroup, TabletSize } from "../menu/api";

export const maxQuantity = 99;
export const maxNoteLength = 140;
export const maxLines = 50;

export type Selection = { optionId: string; quantity: number };

export type CartOption = { id: string; description: string; quantity: number; additionalCents: number };

export type CartLine = {
  lineId: string;
  productId: string;
  description: string;
  imageUrl: string | null;
  sizeId: string | null;          // tamanho escolhido (produto com tamanhos)
  sizeName: string | null;
  quantity: number;
  note: string;
  selections: Selection[];
  options: CartOption[];          // texto exibido (descrição e adicional por unidade)
  unitCents: number;              // preço do item (ou média dos sabores)
  addonsCents: number;            // adicionais por unidade
  totalCents: number;             // (unitCents + addonsCents) * quantity, ou o valor confirmado do servidor
  signature: string;
};

export type GroupCheck = { groupId: string; answers: number; quantity: number; ok: boolean; message: string };

/** Mínimo efetivo de respostas: a regra do servidor também exige quantidade mínima (min_quantity). */
export function requiredAnswers(group: TabletOptionGroup): number {
  return Math.max(group.min_answers, group.min_quantity > 0 ? 1 : 0);
}

export function checkGroup(group: TabletOptionGroup, selections: Selection[]): GroupCheck {
  const ids = new Set(group.options.map(option => option.id));
  const chosen = selections.filter(selection => ids.has(selection.optionId));
  const answers = chosen.length;
  const quantity = chosen.reduce((sum, selection) => sum + selection.quantity, 0);
  const ok = answers >= group.min_answers && answers <= group.max_answers &&
    quantity >= group.min_quantity && quantity <= group.max_quantity;
  let message = "";
  if (!ok) {
    if (answers < requiredAnswers(group) || quantity < group.min_quantity)
      message = requiredAnswers(group) === 1 && group.max_answers === 1 ? "Escolha uma opção"
        : `Escolha pelo menos ${Math.max(requiredAnswers(group), group.min_quantity)}`;
    else message = `Escolha no máximo ${Math.min(group.max_answers, group.max_quantity)}`;
  }
  return { groupId: group.id, answers, quantity, ok, message };
}

/** Todas as perguntas atendidas e nenhuma escolha fora das perguntas do produto. */
export function selectionsValid(groups: TabletOptionGroup[], selections: Selection[]): boolean {
  const known = new Set(groups.flatMap(group => group.options.map(option => option.id)));
  if (selections.some(s => !known.has(s.optionId) || s.quantity < 1 || !Number.isInteger(s.quantity))) return false;
  if (new Set(selections.map(s => s.optionId)).size !== selections.length) return false;
  return groups.every(group => checkGroup(group, selections).ok);
}

/**
 * Toque numa opção: escolha única troca a anterior; múltipla liga/desliga respeitando os máximos
 * de respostas e de quantidade (o toque além do limite não muda nada).
 */
export function toggleOption(group: TabletOptionGroup, selections: Selection[], optionId: string): Selection[] {
  if (selections.some(s => s.optionId === optionId)) return selections.filter(s => s.optionId !== optionId);
  const ids = new Set(group.options.map(option => option.id));
  if (!ids.has(optionId)) return selections;
  if (group.max_answers === 1) return [...selections.filter(s => !ids.has(s.optionId)), { optionId, quantity: 1 }];
  const check = checkGroup(group, selections);
  if (check.answers >= group.max_answers || check.quantity >= group.max_quantity) return selections;
  return [...selections, { optionId, quantity: 1 }];
}

/** Mais/menos de uma opção já escolhida (grupos que aceitam repetir, ex.: 2x o mesmo sabor). */
export function stepOption(group: TabletOptionGroup, selections: Selection[], optionId: string,
  delta: 1 | -1): Selection[] {
  const current = selections.find(s => s.optionId === optionId);
  if (!current) return delta > 0 ? toggleOption(group, selections, optionId) : selections;
  if (current.quantity + delta < 1) return selections.filter(s => s.optionId !== optionId);
  if (delta > 0 && checkGroup(group, selections).quantity >= group.max_quantity) return selections;
  return selections.map(s => s === current ? { ...s, quantity: s.quantity + delta } : s);
}

/** A pergunta aceita repetir a mesma opção (quantidade por opção)? */
export function allowsRepeat(group: TabletOptionGroup): boolean {
  return group.max_quantity > group.max_answers;
}

/** Média ponderada dos sabores, arredondada só no final (meio para cima), como TOptionRules.Average. */
export function averageCents(prices: number[], quantities: number[]): number {
  if (prices.length === 0 || prices.length !== quantities.length) throw new RangeError("Sabores inválidos.");
  let total = 0;
  let count = 0;
  prices.forEach((price, index) => { total += price * quantities[index]; count += quantities[index]; });
  let result = Math.floor(total / count);
  if (total % count >= Math.floor((count + 1) / 2)) result += 1;
  return result;
}

export type LinePrice = { unitCents: number; addonsCents: number; totalCents: number; priced: boolean };

/** Preço exibido de uma linha (o servidor recalcula no envio). priced=false: sabor sem preço vigente. */
export function priceLine(baseCents: number, groups: TabletOptionGroup[], selections: Selection[],
  quantity: number): LinePrice {
  let unitCents = baseCents;
  let addonsCents = 0;
  let priced = true;
  let averaged = false;
  for (const group of groups) {
    const chosen = group.options.flatMap(option => {
      const selection = selections.find(s => s.optionId === option.id);
      return selection ? [{ option, quantity: selection.quantity }] : [];
    });
    if (group.pricing === "average") {
      if (chosen.length === 0 || averaged) continue;
      if (chosen.some(c => c.option.amount_cents === null || c.option.amount_cents === undefined)) {
        priced = false;
        continue;
      }
      unitCents = averageCents(chosen.map(c => c.option.amount_cents as number), chosen.map(c => c.quantity));
      averaged = true;
    } else {
      for (const c of chosen)
        if (!c.option.included) addonsCents += c.option.additional_cents * c.quantity;
    }
  }
  return { unitCents, addonsCents, totalCents: (unitCents + addonsCents) * quantity, priced };
}

/** Mesma assinatura = mesma personalização (produto, escolhas e observação). */
export function lineSignature(productId: string, selections: Selection[], note: string, sizeId: string | null = null): string {
  const options = [...selections].sort((a, b) => a.optionId.localeCompare(b.optionId))
    .map(s => `${s.optionId}*${s.quantity}`).join(",");
  return `${productId}${sizeId ? `@${sizeId}` : ""}|${options}|${note.trim().toLowerCase()}`;
}

export type LineDraft = {
  item: TabletMenuItem; groups: TabletOptionGroup[]; selections: Selection[]; quantity: number; note: string;
  size?: TabletSize | null;
};

export function buildLine(draft: LineDraft, lineId: string): CartLine {
  const note = draft.note.trim().slice(0, maxNoteLength);
  const size = draft.size ?? null;
  const price = priceLine(size ? size.amount_cents : draft.item.amount_cents ?? 0, draft.groups, draft.selections, draft.quantity);
  const options = draft.groups.flatMap(group => group.options.flatMap(option => {
    const selection = draft.selections.find(s => s.optionId === option.id);
    if (!selection) return [];
    const additionalCents = group.pricing === "average" || option.included ? 0 : option.additional_cents;
    return [{ id: option.id, description: option.description, quantity: selection.quantity, additionalCents }];
  }));
  // Ordem estável: a das perguntas e opções do produto.
  const selections = options.map(option => ({ optionId: option.id, quantity: option.quantity }));
  return {
    lineId, productId: draft.item.product_id, description: draft.item.description, imageUrl: draft.item.image_url,
    sizeId: size ? size.id : null, sizeName: size ? size.name : null, quantity: draft.quantity, note, selections, options, unitCents: price.unitCents, addonsCents: price.addonsCents,
    totalCents: price.totalCents, signature: lineSignature(draft.item.product_id, selections, note, size ? size.id : null),
  };
}

export function cartTotal(lines: CartLine[]): number {
  return lines.reduce((sum, line) => sum + line.totalCents, 0);
}

export function cartCount(lines: CartLine[]): number {
  return lines.reduce((sum, line) => sum + line.quantity, 0);
}

// ---- estado -----------------------------------------------------------------------------------

/** Envio pendente: a mesma chave é reaproveitada enquanto o conteúdo não mudar (reenvio idempotente). */
export type PendingKey = { key: string; content: string };

export type CartState = {
  attendanceId: string | null;
  lines: CartLine[];
  pending: PendingKey | null;
};

export const emptyCart: CartState = { attendanceId: null, lines: [], pending: null };

export type PriceChange = { index: number; expected_total_cents: number; total_cents: number; unit_price_cents: number };

export type CartAction =
  | { type: "add"; line: CartLine; attendanceId: string | null }
  | { type: "replace"; lineId: string; line: CartLine }
  | { type: "quantity"; lineId: string; quantity: number }
  | { type: "remove"; lineId: string }
  | { type: "prices"; changes: PriceChange[] }
  | { type: "pending"; pending: PendingKey }
  | { type: "attendance"; attendanceId: string | null }
  | { type: "restore"; state: CartState }
  | { type: "clear" };

function withQuantity(line: CartLine, quantity: number): CartLine {
  const clamped = Math.min(maxQuantity, Math.max(1, quantity));
  const unitTotal = line.unitCents + line.addonsCents;
  return { ...line, quantity: clamped, totalCents: unitTotal * clamped };
}

export function cartReducer(state: CartState, action: CartAction): CartState {
  switch (action.type) {
    case "add": {
      // Item de outro atendimento nunca se mistura: o carrinho começa do zero.
      const base = state.attendanceId === action.attendanceId ? state : { ...emptyCart, attendanceId: action.attendanceId };
      const same = base.lines.find(line => line.signature === action.line.signature);
      if (same)
        return { ...base, pending: null, lines: base.lines.map(line => line === same
          ? withQuantity(line, line.quantity + action.line.quantity) : line) };
      if (base.lines.length >= maxLines) return base;
      return { ...base, pending: null, lines: [...base.lines, action.line] };
    }
    case "replace": {
      const merged = state.lines.find(line => line.lineId !== action.lineId && line.signature === action.line.signature);
      const lines = merged
        ? state.lines.filter(line => line.lineId !== action.lineId)
            .map(line => line === merged ? withQuantity(line, line.quantity + action.line.quantity) : line)
        : state.lines.map(line => line.lineId === action.lineId ? { ...action.line, lineId: action.lineId } : line);
      return { ...state, pending: null, lines };
    }
    case "quantity":
      return { ...state, pending: null,
        lines: state.lines.map(line => line.lineId === action.lineId ? withQuantity(line, action.quantity) : line) };
    case "remove": {
      const lines = state.lines.filter(line => line.lineId !== action.lineId);
      return { ...state, pending: null, lines };
    }
    case "prices":
      // Valores oficiais do servidor; o consumidor confirma de novo (nova chave, conteúdo novo).
      return { ...state, pending: null, lines: state.lines.map((line, index) => {
        const change = action.changes.find(c => c.index === index);
        if (!change) return line;
        const unitTotal = Math.round(change.total_cents / line.quantity);
        return { ...line, totalCents: change.total_cents, unitCents: change.unit_price_cents,
          addonsCents: Math.max(0, unitTotal - change.unit_price_cents) };
      }) };
    case "pending":
      return { ...state, pending: action.pending };
    case "attendance":
      // Atendimento encerrado ou trocado: o carrinho não passa para a próxima pessoa da mesa.
      if (state.attendanceId === action.attendanceId) return state;
      if (state.attendanceId === null) return { ...state, attendanceId: action.attendanceId };
      return { ...emptyCart, attendanceId: action.attendanceId };
    case "restore":
      return action.state;
    case "clear":
      return { ...emptyCart, attendanceId: state.attendanceId };
  }
}

// ---- envio ------------------------------------------------------------------------------------

export type SubmissionItem = {
  product_id: string; size_id?: string; quantity: number; note?: string;
  options: { option_id: string; quantity: number }[]; expected_total_cents: number;
};
/** attendance_id null: mesa sem comanda; o servidor abre a mesa (autoatendimento) ou recusa. */
export type SubmissionBody = {
  idempotency_key: string; attendance_id: string | null; items: SubmissionItem[];
  /** Código do cartão-comanda (filial com cartões); então attendance_id vai null. */
  tab_code?: string;
};

export function submissionItems(lines: CartLine[]): SubmissionItem[] {
  return lines.map(line => ({
    product_id: line.productId, ...(line.sizeId ? { size_id: line.sizeId } : {}), quantity: line.quantity,
    ...(line.note ? { note: line.note } : {}),
    options: line.selections.map(s => ({ option_id: s.optionId, quantity: s.quantity })),
    expected_total_cents: line.totalCents,
  }));
}

/** Conteúdo canônico do envio (sem a chave): decide se a chave pendente pode ser reaproveitada. */
export function submissionContent(attendanceId: string | null, lines: CartLine[]): string {
  return JSON.stringify([attendanceId, submissionItems(lines)]);
}

/**
 * UUID v4 aleatório. crypto.randomUUID só existe em contexto seguro (HTTPS/localhost); na rede local
 * por HTTP (antes da Fase 9.6) usa getRandomValues, disponível em qualquer contexto.
 */
export function newKey(random: (bytes: Uint8Array) => Uint8Array = bytes => crypto.getRandomValues(bytes)): string {
  const bytes = random(new Uint8Array(16));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  const hex = [...bytes].map(b => b.toString(16).padStart(2, "0")).join("");
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
}

/** Chave do envio: a mesma enquanto o conteúdo não mudar (duplo toque, timeout); nova se mudou. */
export function submissionKey(state: CartState, attendanceId: string | null, newKey: () => string): PendingKey {
  const content = submissionContent(attendanceId, state.lines);
  if (state.pending && state.pending.content === content) return state.pending;
  return { key: newKey(), content };
}
