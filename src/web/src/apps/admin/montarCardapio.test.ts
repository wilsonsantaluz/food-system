import { describe, expect, it } from "vitest";
import type { ResourceRow } from "../../shared/api/admin";
import {
  currentPrice, groupByCategory, menuEntry, menusOfProduct, pendencies, priceSummary, productQuestions, sizeLines,
} from "./montarCardapio";

const NOW = "2026-12-09T12:00:00Z";
const category = (id: string, name: string): ResourceRow => ({ id, name });
const product = (id: string, categoryId: string, description: string, extra: Partial<ResourceRow> = {}): ResourceRow =>
  ({ id, category_id: categoryId, description, code: description.slice(0, 3).toUpperCase(), ...extra });
const size = (id: string, productId: string, name: string, position = 0, extra: Partial<ResourceRow> = {}): ResourceRow =>
  ({ id, product_id: productId, name, position, ...extra });
const price = (id: string, productId: string, sizeId: string | null, cents: number, extra: Partial<ResourceRow> = {}): ResourceRow =>
  ({ id, product_id: productId, size_id: sizeId, channel: "salon", amount_cents: cents, valid_from: "2026-01-01T00:00:00Z",
    valid_until: null, ...extra });

describe("montar cardápio: agrupamento", () => {
  const categories = [category("c1", "Pizzas"), category("c2", "Bebidas"), category("c3", "Vazia")];
  const products = [product("p1", "c1", "Pizza Calabresa", { composition: "Calabresa e cebola" }),
    product("p2", "c2", "Suco de laranja"), product("p3", "c1", "Pizza Portuguesa")];

  it("groups by category in registration order", () => {
    const groups = groupByCategory(categories, products, "");
    expect(groups.map(group => [group.name, group.products.length])).toEqual([["Pizzas", 2], ["Bebidas", 1], ["Vazia", 0]]);
  });

  it("filters by description, code or composition ignoring accents and case, hiding empty categories", () => {
    expect(groupByCategory(categories, products, "CALABRESA").map(group => group.name)).toEqual(["Pizzas"]);
    expect(groupByCategory(categories, products, "cebola").flatMap(group => group.products.map(p => p.id))).toEqual(["p1"]);
    expect(groupByCategory(categories, products, "laranjá").map(group => group.name)).toEqual(["Bebidas"]);
    expect(groupByCategory(categories, products, "xyz")).toEqual([]);
  });
});

describe("montar cardápio: preços e tamanhos", () => {
  const sizes = [size("s2", "p1", "Grande", 2), size("s1", "p1", "Pequena", 1), size("s3", "p1", "Antiga", 3, { active: false }),
    size("sx", "p9", "Outra", 1)];
  const prices = [price("a", "p1", "s1", 3000), price("b", "p1", "s2", 5000), price("c", "p1", "s2", 5500, { channel: "delivery" }),
    price("d", "p1", "s2", 4000, { valid_until: "2026-06-01T00:00:00Z" }), price("e", "p2", null, 900),
    price("f", "p3", null, 100, { valid_from: "2027-01-01T00:00:00Z" })];

  it("resolves the current price by product, size, channel and validity", () => {
    expect(currentPrice(prices, "p1", "s2", "salon", NOW)?.id).toBe("b");
    expect(currentPrice(prices, "p1", "s2", "delivery", NOW)?.id).toBe("c");
    expect(currentPrice(prices, "p3", null, "salon", NOW)).toBeNull(); // ainda não vale
    expect(currentPrice(prices, "p2", "s1", "salon", NOW)).toBeNull(); // preço único não é de tamanho
    expect(currentPrice(prices.map(p => p.id === "b" ? { ...p, active: false } : p), "p1", "s2", "salon", NOW)).toBeNull();
  });

  it("lists active sizes in order with their price", () => {
    const lines = sizeLines(sizes, prices, "p1", "salon", NOW);
    expect(lines.map(line => [line.size.name, line.price?.amount_cents])).toEqual([["Pequena", 3000], ["Grande", 5000]]);
    expect(sizeLines(sizes, prices, "p2", "salon", NOW)).toEqual([]);
  });

  it("summarizes 'a partir de' for sized products and the single price otherwise", () => {
    expect(priceSummary(sizes, prices, "p1", "salon", NOW)).toEqual({ cents: 3000, fromPrice: true, sizeCount: 2 });
    expect(priceSummary(sizes, prices, "p2", "salon", NOW)).toEqual({ cents: 900, fromPrice: false, sizeCount: 0 });
    expect(priceSummary(sizes, prices, "p3", "salon", NOW)).toEqual({ cents: null, fromPrice: false, sizeCount: 0 });
    expect(priceSummary([size("s9", "p4", "Única")], [], "p4", "salon", NOW)).toEqual({ cents: null, fromPrice: false, sizeCount: 1 });
  });

  it("reports what is missing for a product to go live", () => {
    expect(pendencies({ cents: null, fromPrice: false, sizeCount: 0 }, 0)).toEqual(["Sem preço vigente", "Fora dos cardápios"]);
    expect(pendencies({ cents: 100, fromPrice: false, sizeCount: 0 }, 1)).toEqual([]);
  });
});

describe("montar cardápio: cardápios e perguntas", () => {
  const menus = [{ id: "m1", name: "Salão", channel: "salon" }, { id: "m2", name: "Delivery", channel: "delivery" }];
  const items = [{ id: "i1", menu_id: "m1", product_id: "p1" }, { id: "i2", menu_id: "m2", product_id: "p1", active: false },
    { id: "i3", menu_id: "m2", product_id: "p2" }];

  it("finds the entry of a product in a menu, ignoring inactive ones", () => {
    expect(menuEntry(items, "m1", "p1")?.id).toBe("i1");
    expect(menuEntry(items, "m2", "p1")).toBeNull();
    expect(menusOfProduct(menus, items, "p1").map(menu => menu.id)).toEqual(["m1"]);
    expect(menusOfProduct(menus, items, "p2").map(menu => menu.id)).toEqual(["m2"]);
  });

  it("orders the questions of a product by link position", () => {
    const links = [{ id: "l2", product_id: "p1", option_group_id: "g2", position: 2 }, { id: "l1", product_id: "p1", option_group_id: "g1", position: 1 },
      { id: "l3", product_id: "p1", option_group_id: "g3", position: 3, active: false }, { id: "l4", product_id: "p2", option_group_id: "g1", position: 1 }];
    const groups = [{ id: "g1", description: "Ponto" }, { id: "g2", description: "Adicionais" }];
    expect(productQuestions(links, groups, "p1").map(entry => entry.group?.description)).toEqual(["Ponto", "Adicionais"]);
    expect(productQuestions(links, [], "p1").map(entry => entry.group)).toEqual([null, null]);
  });
});
