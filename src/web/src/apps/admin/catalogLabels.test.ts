import { describe, expect, it } from "vitest";
import { labelFor, lookupLabel, matchesLabel, UNAVAILABLE_LABEL, uniqueLabels } from "./catalogLabels";

const id = "5dcc18a3-c723-51b6-9488-aaaaaaaaaaaa";

describe("catalogLabels", () => {
  it("usa a pergunta como rótulo do grupo de opções", () => {
    expect(lookupLabel({ id, question: "Ponto da carne" })).toBe("Ponto da carne");
  });
  it("junta código e descrição", () => {
    expect(lookupLabel({ id, code: "UN", description: "Unidade" })).toBe("UN · Unidade");
  });
  it("nunca devolve o UUID quando falta descrição", () => {
    expect(lookupLabel({ id })).toBe(UNAVAILABLE_LABEL);
  });
  it("marca como indisponível o id fora do mapa", () => {
    expect(labelFor(new Map([[id, "Ponto da carne"]]), "outro")).toBe(UNAVAILABLE_LABEL);
    expect(labelFor(new Map([[id, "Ponto da carne"]]), id)).toBe("Ponto da carne");
    expect(labelFor(undefined, null)).toBe("—");
  });
  it("pesquisa por descrição sem acento e não pelo id", () => {
    expect(matchesLabel("Ponto da carne", "CARNE pon")).toBe(true);
    expect(matchesLabel("Ponto da carne", "5dcc")).toBe(false);
  });
  it("diferencia nomes repetidos sem alterar os demais", () => {
    const labels = uniqueLabels([{ id: "a", name: "Lanches", position: 3 }, { id: "b", name: "Lanches", position: 7 },
      { id: "c", name: "Bebidas", position: 1 }]);
    expect(labels.get("a")).toBe("Lanches (ordem 3)");
    expect(labels.get("b")).toBe("Lanches (ordem 7)");
    expect(labels.get("c")).toBe("Bebidas");
  });
});
