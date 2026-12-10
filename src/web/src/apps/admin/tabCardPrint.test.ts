import { describe, expect, it } from "vitest";
import { tabCardCodes, tabCardRangeError } from "./tabCardPrint";

describe("faixa de cartões-comanda", () => {
  it("gera prefixo em maiúsculas com zeros à esquerda", () => {
    expect(tabCardCodes({ prefix: "rest-", from: 1, to: 3, width: 3 })).toEqual(["REST-001", "REST-002", "REST-003"]);
  });
  it("recusa faixa invertida, grande demais ou com código longo", () => {
    expect(tabCardRangeError({ prefix: "R", from: 5, to: 1, width: 3 })).not.toBe("");
    expect(tabCardRangeError({ prefix: "R", from: 1, to: 501, width: 3 })).not.toBe("");
    expect(tabCardRangeError({ prefix: "ABCDEFGHIJKLMNOPQRS", from: 1, to: 10, width: 3 })).not.toBe("");
    expect(tabCardRangeError({ prefix: "REST-", from: 1, to: 50, width: 3 })).toBe("");
  });
});
