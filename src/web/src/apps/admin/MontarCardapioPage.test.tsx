import { ThemeProvider } from "@mui/material/styles";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import type { ResourceRow } from "../../shared/api/admin";
import { createAppTheme } from "../../shared/theme/muiTheme";
import { ProductCard } from "./ProductCard";

const NOW = "2026-12-09T12:00:00Z";
const pizza: ResourceRow = { id: "p1", description: "Pizza Calabresa", composition: "Calabresa e cebola", category_id: "c1" };
const sizes: ResourceRow[] = [{ id: "s1", product_id: "p1", name: "Pequena", position: 1 },
  { id: "s2", product_id: "p1", name: "Grande", position: 2 }];
const prices: ResourceRow[] = [
  { id: "a", product_id: "p1", size_id: "s1", channel: "salon", amount_cents: 3000, valid_from: "2026-01-01T00:00:00Z" },
  { id: "b", product_id: "p1", size_id: "s2", channel: "salon", amount_cents: 5000, valid_from: "2026-01-01T00:00:00Z" }];
const menus: ResourceRow[] = [{ id: "m1", name: "Salão", channel: "salon" }];
const render = (product: ResourceRow, extra: Partial<Parameters<typeof ProductCard>[0]> = {}) => renderToStaticMarkup(
  <ThemeProvider theme={createAppTheme("light")}>
    <ProductCard product={product} channel="salon" now={NOW} sizes={sizes} prices={prices} menus={menus}
      menuItems={[{ id: "i1", menu_id: "m1", product_id: "p1" }]} onOpen={() => {}} {...extra} />
  </ThemeProvider>);

describe("Montar cardápio: cartão do produto", () => {
  it("shows composition, 'a partir de' price and the number of sizes", () => {
    const markup = render(pizza).replace(/\s/g, " ");
    expect(markup).toContain("Pizza Calabresa");
    expect(markup).toContain("Calabresa e cebola");
    expect(markup).toContain("A partir de R$ 30,00");
    expect(markup).toContain("2 tamanhos");
    expect(markup).not.toContain("Fora dos cardápios");
  });

  it("warns when the product has no current price or is in no menu", () => {
    const markup = render({ id: "p9", description: "Suco", category_id: "c2" });
    expect(markup).toContain("Sem preço");
    expect(markup).toContain("Sem preço vigente");
    expect(markup).toContain("Fora dos cardápios");
  });

  it("shows the single price without 'a partir de'", () => {
    const markup = render({ id: "p2", description: "Água" }, {
      sizes: [], prices: [{ id: "z", product_id: "p2", size_id: null, channel: "salon", amount_cents: 500, valid_from: "2026-01-01T00:00:00Z" }] })
      .replace(/\s/g, " ");
    expect(markup).toContain("R$ 5,00");
    expect(markup).not.toContain("A partir de");
  });
});
