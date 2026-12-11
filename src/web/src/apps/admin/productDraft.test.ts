import { describe, expect, it } from "vitest";
import { draftFromServer, emptyDraft, hasPrice, previewPrice, stepProblem, stepState } from "./productDraft";

const now = "2026-12-11T12:00:00Z";

describe("productDraft", () => {
  it("exige os dados de identificação para avançar", () => {
    const draft = emptyDraft();
    expect(stepProblem(0, draft)).toMatch(/código/i);
    draft.code = "X1"; draft.description = "Hambúrguer"; draft.categoryId = "c"; 
    expect(stepProblem(0, draft)).toMatch(/unidade/i);
    draft.unitId = "u";
    expect(stepProblem(0, draft)).toBe("");
  });
  it("valida tamanhos repetidos ou sem nome", () => {
    const draft = emptyDraft();
    draft.mode = "sizes";
    expect(stepProblem(1, draft)).toMatch(/ao menos um tamanho/);
    draft.sizes = [{ key: "a", name: "Grande", salon: 1, delivery: 1 }, { key: "b", name: "grande", salon: 1, delivery: 1 }];
    expect(stepProblem(1, draft)).toMatch(/mesmo nome/);
  });
  it("só considera publicável com preço no canal", () => {
    const draft = emptyDraft();
    expect(hasPrice(draft, "salon")).toBe(false);
    draft.single.salon = 2890;
    expect(hasPrice(draft, "salon")).toBe(true);
    expect(hasPrice(draft, "delivery")).toBe(false);
  });
  it("lê tamanhos, preços, perguntas e cardápios do servidor", () => {
    const draft = draftFromServer({ id: "p", code: "H", description: "Hambúrguer", category_id: "c", unit_id: "u" }, {
      sizes: [{ id: "s1", product_id: "p", name: "Grande", position: 1 }],
      prices: [{ id: "x", product_id: "p", size_id: "s1", channel: "salon", amount_cents: 3200, valid_from: "2026-01-01T00:00:00Z" }],
      links: [{ id: "l", product_id: "p", option_group_id: "g", position: 1 }],
      menus: [{ id: "m" }], menuItems: [{ id: "i", menu_id: "m", product_id: "p" }], now,
    });
    expect(draft.mode).toBe("sizes");
    expect(draft.sizes[0]).toMatchObject({ id: "s1", name: "Grande", salon: 3200, delivery: null });
    expect(draft.groupIds).toEqual(["g"]);
    expect(draft.menuIds).toEqual(["m"]);
  });
  it("classifica a etapa como ativa, válida, com erro ou pendente", () => {
    const draft = emptyDraft();
    expect(stepState(0, 0, 0, draft, false)).toBe("active");
    expect(stepState(2, 0, 0, draft, false)).toBe("pending");
    expect(stepState(0, 1, 1, draft, false)).toBe("error");
    draft.code = "X"; draft.description = "Y"; draft.categoryId = "c"; draft.unitId = "u";
    expect(stepState(0, 1, 1, draft, false)).toBe("valid");
    expect(stepState(3, 0, 0, draft, true)).toBe("valid");
  });
  it("mostra o menor preço dos tamanhos como 'a partir de'", () => {
    const draft = emptyDraft();
    draft.mode = "sizes";
    draft.sizes = [{ key: "a", name: "P", salon: 3000, delivery: null }, { key: "b", name: "G", salon: 5000, delivery: null }];
    expect(previewPrice(draft, "salon")).toEqual({ cents: 3000, from: true });
    expect(previewPrice(draft, "delivery")).toEqual({ cents: null, from: true });
  });
  it("não publica em cardápio cujo canal está sem preço", () => {
    const draft = emptyDraft();
    draft.menuIds = ["m1"];
    const menus = [{ id: "m1", name: "Delivery", channel: "delivery" as const }];
    expect(stepProblem(3, draft, menus)).toMatch(/preço de delivery/);
    draft.single.delivery = 1000;
    expect(stepProblem(3, draft, menus)).toBe("");
  });
});
