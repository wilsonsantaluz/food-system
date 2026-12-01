import { ThemeProvider } from "@mui/material/styles";
import type { ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it, vi } from "vitest";
import { MenuView, OptionGroups } from "../../apps/tablet/MenuPage";
import { createAppTheme } from "../../shared/theme/muiTheme";
import { canOrder, createTabletMenuApi, menuPath, menuSections, normalizeSearch, optionRule } from "./api";
import type { TabletMenu, TabletMenuItem, TabletOptionGroup } from "./api";

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

const item = (code: string, category: string, extra: Partial<TabletMenuItem> = {}): TabletMenuItem => ({
  product_id: `00000000-0000-4000-8000-0000000000${code.length}${code.charCodeAt(0) % 10}`, code,
  description: code, category, unit: "UN", available: true, amount_cents: 1000, image_url: null, ...extra,
});

const menu: TabletMenu = {
  at: "2026-12-01T12:00:00Z", currency: "BRL", categories: ["Pratos", "Bebidas"],
  items: [
    item("PF", "Pratos", { description: "Prato feito", amount_cents: 3290, image_url: "/v1/tablet/product-images/x" }),
    item("SUCO", "Bebidas", { description: "Suco de maçã", amount_cents: 900 }),
    item("AGUA", "Bebidas", { description: "Água mineral", available: false, amount_cents: null }),
  ],
};

describe("tablet menu client", () => {
  it("reads the menu with the terminal cookie and prefixes photos for an API on another origin", async () => {
    const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) => json(200, menu));
    const result = await createTabletMenuApi(fetchFn, "https://api.local").menu();
    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe("https://api.local" + menuPath);
    expect(init?.credentials).toBe("same-origin");
    expect(JSON.stringify(init?.headers)).not.toMatch(/authorization/i);
    expect(result.items[0].image_url).toBe("https://api.local/v1/tablet/product-images/x");
    expect(result.items[1].image_url).toBeNull();
  });
  it("surfaces API errors and refuses malformed product ids before calling the server", async () => {
    await expect(createTabletMenuApi(async () => json(401, { error: "invalid_terminal" })).menu())
      .rejects.toMatchObject({ status: 401, code: "invalid_terminal" });
    const fetchFn = vi.fn(async () => json(200, { data: [] }));
    await expect(createTabletMenuApi(fetchFn).options("../menu")).rejects.toThrow(RangeError);
    expect(fetchFn).not.toHaveBeenCalled();
    await expect(createTabletMenuApi(fetchFn).options(menu.items[0].product_id)).resolves.toEqual([]);
  });
});

describe("tablet menu rules", () => {
  it("only priced, available items can be ordered", () => {
    expect(menu.items.map(canOrder)).toEqual([true, true, false]);
    expect(canOrder({ ...menu.items[0], amount_cents: null })).toBe(false);
  });
  it("keeps server category order and filters by category and accent-insensitive search", () => {
    expect(menuSections(menu, null, "").map(s => s.category)).toEqual(["Pratos", "Bebidas"]);
    expect(menuSections(menu, "Bebidas", "").map(s => s.items.length)).toEqual([2]);
    expect(menuSections(menu, null, "MACA").flatMap(s => s.items.map(i => i.code))).toEqual(["SUCO"]);
    expect(menuSections(menu, null, "agua mineral").flatMap(s => s.items.map(i => i.code))).toEqual(["AGUA"]);
    expect(menuSections(menu, "Pratos", "suco")).toEqual([]);
    expect(normalizeSearch("  Água ")).toBe("agua");
  });
  it("describes option rules", () => {
    const group = (min: number, max: number) => ({ min_answers: min, max_answers: max }) as TabletOptionGroup;
    expect(optionRule(group(0, 1))).toBe("Opcional");
    expect(optionRule(group(0, 3))).toBe("Opcional, até 3");
    expect(optionRule(group(1, 1))).toBe("Escolha 1");
    expect(optionRule(group(1, 2))).toBe("Escolha de 1 a 2");
  });
});

describe("tablet menu screen", () => {
  const render = (node: ReactNode, mode: "light" | "dark" = "light") =>
    renderToStaticMarkup(<ThemeProvider theme={createAppTheme(mode)}>{node}</ThemeProvider>);
  const view = (overrides: Partial<Parameters<typeof MenuView>[0]> = {}) => <MenuView menu={menu} category={null}
    search="" onCategory={() => {}} onSearch={() => {}} onSelect={() => {}} {...overrides} />;

  it("shows categories, photos, prices and unavailable products in both themes", () => {
    for (const mode of ["light", "dark"] as const) {
      const markup = render(view(), mode);
      expect(markup).toContain("Todos");
      expect(markup.indexOf("Pratos")).toBeLessThan(markup.indexOf("Bebidas"));
      expect(markup).toContain('src="/v1/tablet/product-images/x"');
      expect(markup).toMatch(/R\$\s32,90/);
      expect(markup).toContain("Indisponível");
      expect(markup).not.toContain("Sem preço vigente");
    }
  });
  it("shows empty and no-result states", () => {
    expect(render(view({ menu: { ...menu, categories: [], items: [] } }))).toContain("Cardápio indisponível no momento");
    expect(render(view({ search: "pizza" }))).toContain("Nada encontrado");
  });
  it("lists option questions with extra prices", () => {
    const markup = render(<OptionGroups groups={[{
      id: "g", question: "Ponto da carne", pricing: "additional", min_answers: 1, max_answers: 1,
      min_quantity: 1, max_quantity: 1,
      options: [{ id: "o1", description: "Mal passado", additional_cents: 0, included: true },
        { id: "o2", description: "Com bacon", additional_cents: 450, included: false }],
    }]} />);
    expect(markup).toContain("Ponto da carne");
    expect(markup).toContain("Escolha 1");
    expect(markup).toMatch(/Com bacon.*R\$\s4,50/);
  });
});
