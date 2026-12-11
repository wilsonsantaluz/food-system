// Conversões puras do console administrativo. Nada de ponto flutuante em quantidade ou
// dinheiro: entra texto em pt-BR e sai inteiro escalado (milésimos ou centavos).
import { formatCents } from "../../api/client";

function scaledDigits(text: string, decimals: number): { negative: boolean; digits: number } | null {
  let clean = text.replace(/[^\d.,-]/g, "").trim();
  if (!clean || !/\d/.test(clean)) return null;
  const negative = clean.startsWith("-");
  clean = clean.replace(/-/g, "");
  let integerPart: string;
  let fractionPart = "";
  if (clean.includes(",")) {
    const [whole, fraction = ""] = clean.split(",");
    integerPart = whole.replace(/\./g, "");
    fractionPart = fraction;
  } else if (/^\d{1,3}(\.\d{3})+$/.test(clean)) {
    integerPart = clean.replace(/\./g, "");
  } else if (clean.includes(".")) {
    const index = clean.lastIndexOf(".");
    integerPart = clean.slice(0, index);
    fractionPart = clean.slice(index + 1);
  } else {
    integerPart = clean;
  }
  if (!/^\d*$/.test(integerPart) || !/^\d*$/.test(fractionPart)) return null;
  if (integerPart.length > 15) return null;
  let digits = Number(integerPart || "0") * 10 ** decimals +
    Number((fractionPart.slice(0, decimals) + "0".repeat(decimals)).slice(0, decimals) || "0");
  if (Number(fractionPart.charAt(decimals) || "0") >= 5) digits += 1;
  if (!Number.isSafeInteger(digits)) return null;
  return { negative, digits };
}

function formatScaled(value: number, decimals: number, keepZeros = false): string {
  if (!Number.isSafeInteger(value)) throw new RangeError("Valor escalado inválido.");
  const factor = 10 ** decimals;
  const absolute = Math.abs(value);
  const integer = Math.floor(absolute / factor);
  const fraction = absolute % factor;
  const sign = value < 0 ? "-" : "";
  const integerText = integer.toLocaleString("pt-BR");
  if (decimals === 0) return sign + integerText;
  const padded = String(fraction).padStart(decimals, "0");
  const fractionText = keepZeros ? padded : padded.replace(/0+$/, "");
  return `${sign}${integerText}${fractionText ? `,${fractionText}` : ""}`;
}

/** Quantidade (milésimos da unidade) digitada em pt-BR. */
export function parseMilli(text: string): number | null {
  const result = scaledDigits(text, 3);
  return result ? (result.negative ? -result.digits : result.digits) : null;
}

export function formatMilli(milli: number): string {
  return formatScaled(milli, 3);
}

/** Dinheiro (centavos) digitado em pt-BR. */
export function parseCents(text: string): number | null {
  const result = scaledDigits(text, 2);
  return result ? (result.negative ? -result.digits : result.digits) : null;
}

export function formatCentsInput(cents: number): string {
  return formatScaled(cents, 2, true);
}

/** Diferença de inventário com sinal explícito para sobras. */
export function formatSignedMilli(milli: number): string {
  return milli > 0 ? `+${formatMilli(milli)}` : formatMilli(milli);
}

export type CountDifferenceSummary = {
  lineCount: number;
  divergenceCount: number;
  totalDifferenceMilli: number;
};

/** Resumo de uma contagem: linhas, linhas divergentes e soma das diferenças. */
export function summarizeCountDifferences(
  lines: ReadonlyArray<{ difference_milli: number }>,
): CountDifferenceSummary {
  return lines.reduce<CountDifferenceSummary>((summary, line) => ({
    lineCount: summary.lineCount + 1,
    divergenceCount: summary.divergenceCount + (line.difference_milli === 0 ? 0 : 1),
    totalDifferenceMilli: summary.totalDifferenceMilli + line.difference_milli,
  }), { lineCount: 0, divergenceCount: 0, totalDifferenceMilli: 0 });
}

const dateFormat = new Intl.DateTimeFormat("pt-BR", {
  day: "2-digit", month: "2-digit", year: "numeric", hour: "2-digit", minute: "2-digit",
});

export function formatDateTime(value: string | null | undefined): string {
  if (!value) return "—";
  const date = new Date(value);
  return Number.isNaN(date.getTime()) ? value : dateFormat.format(date);
}

/** Instante da API (UTC) no formato local de um input datetime-local. */
export function toLocalInput(value: string): string {
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return "";
  return new Date(date.getTime() - date.getTimezoneOffset() * 60_000).toISOString().slice(0, 16);
}

/** Valor local do input para o instante UTC com segundos exigido pela API; vazio vira null. */
export function fromLocalInput(value: string): string | null {
  const date = new Date(value);
  if (!value || Number.isNaN(date.getTime())) return null;
  return date.toISOString().replace(/\.\d{3}Z$/, "Z");
}

/** Data comercial (AAAA-MM-DD) exibida como DD/MM/AAAA, sem deslocamento de fuso. */
export function formatDate(value: string | null | undefined): string {
  if (!value) return "—";
  const match = /^(\d{4})-(\d{2})-(\d{2})/.exec(value);
  return match ? `${match[3]}/${match[2]}/${match[1]}` : value;
}

/** Dinheiro com sinal explícito para diferenças de caixa; null vira travessão. */
export function formatSignedCents(cents: number | null): string {
  if (cents === null) return "—";
  const text = formatCents(Math.abs(cents));
  if (cents > 0) return `+${text}`;
  if (cents < 0) return `-${text}`;
  return text;
}

const movementKinds: Record<string, string> = {
  receipt: "Entrada",
  issue: "Saída",
  loss: "Perda",
  transfer_out: "Transferência (saída)",
  transfer_in: "Transferência (entrada)",
  sale: "Venda",
  production_in: "Produção",
  production_out: "Consumo de produção",
  adjustment: "Ajuste",
  reversal: "Estorno",
};

export function movementKindLabel(kind: string): string {
  return movementKinds[kind] ?? kind;
}

export function movementTone(kind: string): "success" | "warning" | "danger" | "neutral" | "info" {
  if (kind === "receipt" || kind === "transfer_in" || kind === "production_in") return "success";
  if (kind === "issue" || kind === "loss" || kind === "sale" || kind === "production_out") return "danger";
  if (kind === "reversal" || kind === "adjustment") return "warning";
  if (kind.startsWith("transfer")) return "info";
  return "neutral";
}
