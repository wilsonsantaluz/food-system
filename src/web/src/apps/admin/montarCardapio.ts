// Lógica da tela "Montar cardápio": agrupa produtos por categoria, resolve o preço vigente de cada
// tamanho/canal e diz em quais cardápios o produto está. Só funções puras sobre as linhas da API.
import type { ResourceRow } from "../../shared/api/admin";

export type Channel = "salon" | "delivery";

export type CategoryGroup = { id: string; name: string; products: ResourceRow[] };

const text = (row: ResourceRow, field: string): string => {
  const value = row[field];
  return typeof value === "string" ? value : "";
};

const normalize = (value: string): string =>
  value.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().trim();

/** Categorias na ordem do cadastro, só com os produtos que casam com a busca (sem acento/caixa). */
export function groupByCategory(categories: ResourceRow[], products: ResourceRow[], search: string): CategoryGroup[] {
  const terms = normalize(search).split(/\s+/).filter(Boolean);
  const matches = (product: ResourceRow) => {
    const haystack = normalize(`${text(product, "description")} ${text(product, "code")} ${text(product, "composition")}`);
    return terms.every(term => haystack.includes(term));
  };
  return categories
    .map(category => ({
      id: category.id, name: text(category, "name"),
      products: products.filter(product => product.category_id === category.id && matches(product)),
    }))
    .filter(group => group.products.length > 0 || terms.length === 0);
}

/** Preço vigente em `now` (instante ISO) para o produto/tamanho/canal; null se não houver. */
export function currentPrice(prices: ResourceRow[], productId: string, sizeId: string | null, channel: Channel,
  now: string): ResourceRow | null {
  const found = prices.filter(price =>
    price.product_id === productId && (price.size_id ?? null) === sizeId && price.channel === channel &&
    price.active !== false && text(price, "valid_from") <= now &&
    (!text(price, "valid_until") || now < text(price, "valid_until")));
  return found.length > 0 ? found[0] : null;
}

export type SizeLine = { size: ResourceRow; price: ResourceRow | null };

/** Tamanhos ativos do produto, na ordem, com o preço vigente de cada um no canal. */
export function sizeLines(sizes: ResourceRow[], prices: ResourceRow[], productId: string, channel: Channel,
  now: string): SizeLine[] {
  return sizes
    .filter(size => size.product_id === productId && size.active !== false)
    .sort((a, b) => Number(a.position ?? 0) - Number(b.position ?? 0) || text(a, "name").localeCompare(text(b, "name")))
    .map(size => ({ size, price: currentPrice(prices, productId, size.id, channel, now) }));
}

export type PriceSummary = { cents: number | null; fromPrice: boolean; sizeCount: number };

/** Preço da lista: o único do produto ou o menor entre os tamanhos ("a partir de"). */
export function priceSummary(sizes: ResourceRow[], prices: ResourceRow[], productId: string, channel: Channel,
  now: string): PriceSummary {
  const lines = sizeLines(sizes, prices, productId, channel, now);
  if (lines.length > 0) {
    const priced = lines.flatMap(line => line.price ? [Number(line.price.amount_cents)] : []);
    return { cents: priced.length > 0 ? Math.min(...priced) : null, fromPrice: lines.length > 1, sizeCount: lines.length };
  }
  const single = currentPrice(prices, productId, null, channel, now);
  return { cents: single ? Number(single.amount_cents) : null, fromPrice: false, sizeCount: 0 };
}

/** Item do cardápio que liga o produto ao cardápio escolhido (ou null). */
export function menuEntry(menuItems: ResourceRow[], menuId: string, productId: string): ResourceRow | null {
  return menuItems.find(entry => entry.menu_id === menuId && entry.product_id === productId && entry.active !== false) ?? null;
}

/** Cardápios (e canais) em que o produto aparece. */
export function menusOfProduct(menus: ResourceRow[], menuItems: ResourceRow[], productId: string): ResourceRow[] {
  return menus.filter(menu => menuEntry(menuItems, menu.id, productId) !== null);
}

/** Perguntas (grupos de opções) vinculadas ao produto, na ordem do vínculo. */
export function productQuestions(links: ResourceRow[], groups: ResourceRow[], productId: string):
  { link: ResourceRow; group: ResourceRow | null }[] {
  return links
    .filter(link => link.product_id === productId && link.active !== false)
    .sort((a, b) => Number(a.position ?? 0) - Number(b.position ?? 0))
    .map(link => ({ link, group: groups.find(group => group.id === link.option_group_id) ?? null }));
}

/** Resumo para o cartão do produto: o que falta para o produto ir ao ar. */
export function pendencies(summary: PriceSummary, menusCount: number): string[] {
  const list: string[] = [];
  if (summary.cents === null) list.push("Sem preço vigente");
  if (menusCount === 0) list.push("Fora dos cardápios");
  return list;
}
