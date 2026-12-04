/** Converte um valor digitado em reais para centavos inteiros; inválido vira null. */
export function inputCents(text: string): number | null {
  let clean = text.trim().replace(/[^\d.,]/g, "");
  if (clean.includes(",")) {
    // Formato brasileiro: ponto de milhar, vírgula decimal.
    clean = clean.replace(/\./g, "").replace(",", ".");
  } else {
    // Sem vírgula, um único ponto é tratado como decimal; vários pontos são milhares.
    const dots = clean.split(".").length - 1;
    if (dots > 1) clean = clean.replace(/\./g, "");
  }
  if (clean === "" || !/^\d+(\.\d{0,2})?$/.test(clean)) return null;
  const value = Number(clean);
  if (!Number.isFinite(value) || value < 0) return null;
  return Math.round(value * 100);
}

/** Texto editável a partir de centavos: 1234 -> "12,34". */
export function centsInput(cents: number): string {
  return (cents / 100).toFixed(2).replace(".", ",");
}
