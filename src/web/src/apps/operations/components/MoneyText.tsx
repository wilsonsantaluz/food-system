import { formatCents } from "../../../shared/api/client";

/** Dinheiro vem da API em centavos inteiros; a formatação existe somente na exibição. */
export function MoneyText({ cents, fallback = "—" }: { cents: number | null; fallback?: string }) {
  if (cents === null) return <span>{fallback}</span>;
  return <span>{formatCents(cents)}</span>;
}
