/** Códigos de uma faixa de cartões-comanda, no mesmo formato que o servidor cadastra (prefixo + número com zeros). */
export const maxTabCardBatch = 500;
export const maxTabCardCodeLength = 20;

export type TabCardRange = { prefix: string; from: number; to: number; width: number };

/** Erro em português para a faixa informada; "" quando válida. */
export function tabCardRangeError(range: TabCardRange): string {
  const prefix = range.prefix.trim();
  if (!Number.isInteger(range.from) || !Number.isInteger(range.to)) return "Informe os números inicial e final.";
  if (range.from < 0 || range.to < range.from) return "O número final deve ser maior ou igual ao inicial.";
  if (range.to - range.from + 1 > maxTabCardBatch) return `No máximo ${maxTabCardBatch} cartões por vez.`;
  if (range.width < 0 || range.width > 8) return "Use de 0 a 8 dígitos.";
  if (prefix.length > maxTabCardCodeLength - 1) return "Prefixo muito longo.";
  const last = tabCardCode(range, range.to);
  if (last.length > maxTabCardCodeLength) return `O código passaria de ${maxTabCardCodeLength} caracteres.`;
  return "";
}

export function tabCardCode(range: TabCardRange, number: number): string {
  return range.prefix.trim().toUpperCase() + String(number).padStart(range.width, "0");
}

export function tabCardCodes(range: TabCardRange): string[] {
  const codes: string[] = [];
  for (let number = range.from; number <= range.to; number++) codes.push(tabCardCode(range, number));
  return codes;
}
