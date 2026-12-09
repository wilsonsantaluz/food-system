import { ThemeProvider } from "@mui/material/styles";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { MenuView } from "../../apps/tablet/MenuPage";
import { optionsText } from "../../apps/tablet/CartPage";
import { createAppTheme } from "../../shared/theme/muiTheme";
import { hasSizes, priceCaption } from "../menu/api";
import type { TabletMenuItem, TabletOptionGroup, TabletSize } from "../menu/api";
import { buildLine, lineSignature, newKey, submissionItems } from "./cart";
import { buildSteps, canSkip, firstIncomplete, nextLabel, stepComplete, stepCounter } from "./steps";

const sizes: TabletSize[] = [
  { id: "s1", name: "Pequena", code: "P", amount_cents: 3000 },
  { id: "s2", name: "Grande", code: "G", amount_cents: 5000 }];
const pizza: TabletMenuItem = {
  product_id: "00000000-0000-4000-8000-000000000009", code: "PZ", description: "Pizza", category: "Pizzas", unit: "UN",
  available: true, amount_cents: 3000, image_url: null, composition: "Molho e queijo", has_sizes: true, sizes,
};
const juice: TabletMenuItem = { ...pizza, product_id: "00000000-0000-4000-8000-000000000008", description: "Suco",
  has_sizes: false, sizes: [], composition: null, amount_cents: 900 };
const group = (id: string, min: number, max: number): TabletOptionGroup => ({
  id, question: `Pergunta ${id}`, pricing: "additional", min_answers: min, max_answers: max, min_quantity: min,
  max_quantity: max, options: [{ id: `${id}-a`, description: "A", additional_cents: 0, included: true },
    { id: `${id}-b`, description: "B", additional_cents: 500, included: false }],
});

describe("montagem em etapas", () => {
  it("puts the size first, then each question, then the closing step", () => {
    const steps = buildSteps(pizza, [group("g1", 1, 1), group("g2", 0, 2)]);
    expect(steps.map(step => step.kind)).toEqual(["size", "group", "group", "finish"]);
    expect(buildSteps(juice, []).map(step => step.kind)).toEqual(["finish"]);
    expect(buildSteps(juice, [group("g1", 1, 1)]).map(step => step.kind)).toEqual(["group", "finish"]);
  });

  it("counts the steps and tells which can be skipped", () => {
    expect(stepCounter(1, 6)).toBe("2 de 6");
    const steps = buildSteps(pizza, [group("g1", 1, 1), group("g2", 0, 2)]);
    expect(steps.map(canSkip)).toEqual([false, false, true, false]);
  });

  it("only advances when the step is complete (size chosen, mandatory question answered)", () => {
    const steps = buildSteps(pizza, [group("g1", 1, 1)]);
    expect(stepComplete(steps[0], [], null)).toBe(false);
    expect(stepComplete(steps[0], [], sizes[1])).toBe(true);
    expect(stepComplete(steps[0], [], { id: "x", name: "?", code: null, amount_cents: 1 })).toBe(false);
    expect(stepComplete(steps[1], [], sizes[0])).toBe(false);
    expect(stepComplete(steps[1], [{ optionId: "g1-a", quantity: 1 }], sizes[0])).toBe(true);
    expect(stepComplete(steps[2], [], null)).toBe(true);
    expect(firstIncomplete(steps, [], null)).toBe(0);
    expect(firstIncomplete(steps, [], sizes[0])).toBe(1);
    expect(firstIncomplete(steps, [{ optionId: "g1-a", quantity: 1 }], sizes[0])).toBe(2);
  });

  it("labels the next button: advance, skip or review", () => {
    const steps = buildSteps(juice, [group("g1", 1, 1), group("g2", 0, 2)]);
    expect(nextLabel(steps, 0, [])).toBe("Avançar");
    expect(nextLabel(steps, 1, [])).toBe("Pular e revisar");
    expect(nextLabel(steps, 1, [{ optionId: "g2-b", quantity: 1 }])).toBe("Revisar pedido");
    const middle = buildSteps(juice, [group("g1", 0, 1), group("g2", 1, 1)]);
    expect(nextLabel(middle, 0, [])).toBe("Pular");
  });
});

describe("produto com tamanhos", () => {
  it("shows 'a partir de' only for a product with more than one size", () => {
    expect(hasSizes(pizza)).toBe(true);
    expect(priceCaption(pizza)).toBe("A partir de");
    expect(priceCaption({ ...pizza, sizes: [sizes[0]] })).toBe("");
    expect(priceCaption(juice)).toBe("");
  });

  it("prices the line by the chosen size and sends size_id", () => {
    const line = buildLine({ item: pizza, groups: [group("g1", 0, 2)], selections: [{ optionId: "g1-b", quantity: 1 }],
      quantity: 2, note: "", size: sizes[1] }, newKey());
    expect(line.unitCents).toBe(5000);
    expect(line.addonsCents).toBe(500);
    expect(line.totalCents).toBe(11000);
    expect(line.sizeId).toBe("s2");
    expect(optionsText(line).replace(/\s/g, " ")).toBe("Grande · B (+ R$ 5,00)");
    expect(submissionItems([line])[0]).toMatchObject({ size_id: "s2", quantity: 2, expected_total_cents: 11000 });
    const plain = buildLine({ item: juice, groups: [], selections: [], quantity: 1, note: "" }, newKey());
    expect(plain.sizeId).toBeNull();
    expect(submissionItems([plain])[0]).not.toHaveProperty("size_id");
  });

  it("treats the same product in two sizes as different lines", () => {
    expect(lineSignature(pizza.product_id, [], "", "s1")).not.toBe(lineSignature(pizza.product_id, [], "", "s2"));
    expect(lineSignature(juice.product_id, [], "")).toBe(lineSignature(juice.product_id, [], "", null));
  });
});

describe("cardápio do tablet", () => {
  it("lists a sized product with 'A partir de' and the lowest price", () => {
    const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
    const markup = renderToStaticMarkup(
      <QueryClientProvider client={client}><ThemeProvider theme={createAppTheme("light")}>
        <MenuView menu={{ at: "2026-12-09T10:00:00Z", currency: "BRL", categories: ["Pizzas"], items: [pizza] }}
          category={null} search="" onCategory={() => {}} onSearch={() => {}} onSelect={() => {}} />
      </ThemeProvider></QueryClientProvider>);
    expect(markup).toContain("A partir de");
    expect(markup).toContain("R$");
  });
});
