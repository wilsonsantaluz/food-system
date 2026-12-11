import { describe, expect, it } from "vitest";

import {
  formatCentsInput, formatDateTime, formatMilli, formatSignedMilli, movementKindLabel,
  movementTone, parseCents, parseMilli, summarizeCountDifferences,
} from "../../shared/components/admin/format";

describe("parseMilli", () => {
  it("accepts pt-BR decimal and thousand separators", () => {
    expect(parseMilli("1,5")).toBe(1500);
    expect(parseMilli("0,001")).toBe(1);
    expect(parseMilli("1.234,567")).toBe(1234567);
    expect(parseMilli("1.234.567")).toBe(1234567000);
  });

  it("interprets a lone dot as a decimal point unless it looks like grouping", () => {
    expect(parseMilli("1.5")).toBe(1500);
    expect(parseMilli("1.234")).toBe(1234000);
  });

  it("rounds at the fourth decimal digit", () => {
    expect(parseMilli("1,2345")).toBe(1235);
    expect(parseMilli("1,2344")).toBe(1234);
  });

  it("preserves the sign and tolerates surrounding junk", () => {
    expect(parseMilli("-1,5")).toBe(-1500);
    expect(parseMilli(" 1,5 kg ")).toBe(1500);
  });

  it("returns null for empty, non-numeric and oversized input", () => {
    expect(parseMilli("")).toBeNull();
    expect(parseMilli("abc")).toBeNull();
    expect(parseMilli(",")).toBeNull();
    expect(parseMilli("1234567890123456")).toBeNull();
  });
});

describe("formatMilli", () => {
  it("formats scaled milli with pt-BR grouping and trims trailing zeros", () => {
    expect(formatMilli(0)).toBe("0");
    expect(formatMilli(1)).toBe("0,001");
    expect(formatMilli(10)).toBe("0,01");
    expect(formatMilli(100)).toBe("0,1");
    expect(formatMilli(500)).toBe("0,5");
    expect(formatMilli(1000)).toBe("1");
    expect(formatMilli(1500)).toBe("1,5");
    expect(formatMilli(1230)).toBe("1,23");
    expect(formatMilli(1234)).toBe("1,234");
    expect(formatMilli(1234567)).toBe("1.234,567");
  });

  it("formats negatives and rejects non-integers", () => {
    expect(formatMilli(-1500)).toBe("-1,5");
    expect(() => formatMilli(1500.5)).toThrow(RangeError);
  });
});

describe("formatSignedMilli", () => {
  it("adds an explicit plus sign only for positive differences", () => {
    expect(formatSignedMilli(1500)).toBe("+1,5");
    expect(formatSignedMilli(0)).toBe("0");
    expect(formatSignedMilli(-500)).toBe("-0,5");
  });
});

describe("summarizeCountDifferences", () => {
  it("counts lines, divergent lines and sums the differences", () => {
    expect(summarizeCountDifferences([
      { difference_milli: 0 },
      { difference_milli: 1500 },
      { difference_milli: -500 },
    ])).toEqual({ lineCount: 3, divergenceCount: 2, totalDifferenceMilli: 1000 });
  });

  it("returns an empty summary when there are no lines", () => {
    expect(summarizeCountDifferences([])).toEqual(
      { lineCount: 0, divergenceCount: 0, totalDifferenceMilli: 0 });
  });
});

describe("parseCents", () => {
  it("parses money in pt-BR", () => {
    expect(parseCents("12,50")).toBe(1250);
    expect(parseCents("12.50")).toBe(1250);
    expect(parseCents("1.234,56")).toBe(123456);
    expect(parseCents("1.234")).toBe(123400);
    expect(parseCents("0,05")).toBe(5);
    expect(parseCents("12.5")).toBe(1250);
  });

  it("rounds at the third decimal digit", () => {
    expect(parseCents("12,505")).toBe(1251);
    expect(parseCents("12,504")).toBe(1250);
  });

  it("preserves the sign and rejects empty input", () => {
    expect(parseCents("-12,50")).toBe(-1250);
    expect(parseCents("")).toBeNull();
    expect(parseCents("R$ abc")).toBeNull();
  });
});

describe("formatCentsInput", () => {
  it("formats cents for editable inputs with grouping and always two decimals", () => {
    expect(formatCentsInput(0)).toBe("0,00");
    expect(formatCentsInput(1)).toBe("0,01");
    expect(formatCentsInput(10)).toBe("0,10");
    expect(formatCentsInput(1200)).toBe("12,00");
    expect(formatCentsInput(1205)).toBe("12,05");
    expect(formatCentsInput(1250)).toBe("12,50");
    expect(formatCentsInput(123456)).toBe("1.234,56");
    expect(formatCentsInput(-1250)).toBe("-12,50");
  });
});

describe("movementKindLabel", () => {
  it("maps every known movement kind", () => {
    expect(movementKindLabel("receipt")).toBe("Entrada");
    expect(movementKindLabel("issue")).toBe("Saída");
    expect(movementKindLabel("loss")).toBe("Perda");
    expect(movementKindLabel("transfer_out")).toBe("Transferência (saída)");
    expect(movementKindLabel("transfer_in")).toBe("Transferência (entrada)");
    expect(movementKindLabel("sale")).toBe("Venda");
    expect(movementKindLabel("production_in")).toBe("Produção");
    expect(movementKindLabel("production_out")).toBe("Consumo de produção");
    expect(movementKindLabel("adjustment")).toBe("Ajuste");
    expect(movementKindLabel("reversal")).toBe("Estorno");
  });

  it("falls back to the raw kind", () => {
    expect(movementKindLabel("other")).toBe("other");
    expect(movementKindLabel("")).toBe("");
  });
});

describe("movementTone", () => {
  it("maps kinds to badge tones", () => {
    for (const kind of ["receipt", "transfer_in", "production_in"]) {
      expect(movementTone(kind)).toBe("success");
    }
    for (const kind of ["issue", "loss", "sale", "production_out"]) {
      expect(movementTone(kind)).toBe("danger");
    }
    for (const kind of ["reversal", "adjustment"]) {
      expect(movementTone(kind)).toBe("warning");
    }
    expect(movementTone("transfer_out")).toBe("info");
    expect(movementTone("transfer_custom")).toBe("info");
    expect(movementTone("other")).toBe("neutral");
    expect(movementTone("")).toBe("neutral");
  });
});

describe("formatDateTime", () => {  it("returns an em dash for missing values", () => {
    expect(formatDateTime(null)).toBe("—");
    expect(formatDateTime(undefined)).toBe("—");
    expect(formatDateTime("")).toBe("—");
  });

  it("returns the raw text when the value is not a date", () => {
    expect(formatDateTime("not-a-date")).toBe("not-a-date");
  });

  it("formats an ISO local timestamp as pt-BR date and time", () => {
    const text = formatDateTime("2026-12-04T12:30:00");
    expect(text).toContain("04/12/2026");
    expect(text).toContain("12:30");
  });
});
