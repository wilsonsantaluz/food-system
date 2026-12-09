// Cardápio digital do tablet (Fase 9.3).
//
// - Fachada /v1/tablet/menu sobre o menu-view do salão da filial do terminal: o servidor aplica
//   preço vigente, disponibilidade e cardápio/produto ativos (as mesmas regras do Desktop).
// - O tablet não envia ids de filial/mesa: tudo vem da credencial (cookie HttpOnly).
// - Fotos por /v1/tablet/product-images/{id}, só de produtos do cardápio vigente.
// - Dinheiro em centavos inteiros; item sem preço vigente aparece como indisponível e não pode
//   ir ao carrinho (canOrder).
import type { FetchLike } from "../../shared/api/client";
import { createTabletTransport } from "../terminals/api";

/** Tamanho com preço vigente (Pequena, Grande...): o servidor só lista os que podem ser pedidos. */
export type TabletSize = { id: string; name: string; code: string | null; amount_cents: number };
/**
 * composition: texto de composição do produto. Com has_sizes, amount_cents é o menor preço
 * ("a partir de") e o pedido leva o tamanho escolhido (size_id).
 */
export type TabletMenuItem = {
  product_id: string; code: string; description: string; category: string; unit: string;
  available: boolean; amount_cents: number | null; image_url: string | null;
  composition?: string | null; has_sizes?: boolean; sizes?: TabletSize[];
};
export type TabletMenu = { at: string; currency: "BRL"; categories: string[]; items: TabletMenuItem[] };

/** amount_cents: preço vigente do sabor (grupo "average", Fase 9.4); null/ausente nos demais. */
export type TabletOption = {
  id: string; description: string; additional_cents: number; included: boolean; amount_cents?: number | null;
};
export type TabletOptionGroup = {
  id: string; question: string; pricing: string;
  min_answers: number; max_answers: number; min_quantity: number; max_quantity: number;
  options: TabletOption[];
};

export const menuPath = "/v1/tablet/menu";
export const menuQueryKey = ["tablet", "menu"] as const;
export const optionsQueryKey = (productId: string) => ["tablet", "options", productId] as const;

const idPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

/** Só produto com preço vigente e disponível pode ser pedido (o servidor revalida no envio, 9.4). */
export function canOrder(item: TabletMenuItem): boolean {
  return item.available && item.amount_cents !== null;
}

/** Produto com tamanhos: o preço mostrado na lista é "a partir de" e o tamanho é escolhido no pedido. */
export function hasSizes(item: TabletMenuItem): boolean {
  return item.has_sizes === true;
}

/** "A partir de R$ 30,00" para produto com tamanhos; vazio quando o texto do preço é o comum. */
export function priceCaption(item: TabletMenuItem): string {
  return hasSizes(item) && (item.sizes?.length ?? 0) > 1 ? "A partir de" : "";
}

/** Busca sem acentos e sem diferença de maiúsculas, por descrição, código ou categoria. */
export function normalizeSearch(text: string): string {
  return text.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().trim();
}

export type MenuSection = { category: string; items: TabletMenuItem[] };

/** Seções na ordem de categorias do servidor, filtradas pela categoria escolhida e pela busca. */
export function menuSections(menu: TabletMenu, category: string | null, search: string): MenuSection[] {
  const terms = normalizeSearch(search).split(/\s+/).filter(Boolean);
  const matches = (item: TabletMenuItem) => {
    const text = normalizeSearch(`${item.description} ${item.code} ${item.category}`);
    return terms.every(term => text.includes(term));
  };
  return menu.categories
    .filter(name => category === null || name === category)
    .map(name => ({ category: name, items: menu.items.filter(item => item.category === name && matches(item)) }))
    .filter(section => section.items.length > 0);
}

/** Texto curto de uma pergunta: "Escolha 1", "Escolha até 2", "Opcional". */
export function optionRule(group: TabletOptionGroup): string {
  // Quantidade mínima também obriga a escolher (mesma regra do servidor, TOptionRules).
  if (group.min_answers === 0 && group.min_quantity > 0) return group.max_answers === 1 ? "Escolha 1" : `Escolha de 1 a ${group.max_answers}`;
  if (group.min_answers === 0) return group.max_answers === 1 ? "Opcional" : `Opcional, até ${group.max_answers}`;
  if (group.min_answers === group.max_answers) return `Escolha ${group.min_answers}`;
  return `Escolha de ${group.min_answers} a ${group.max_answers}`;
}

export function createTabletMenuApi(fetchFn: FetchLike, baseUrl = "") {
  const { getJson, url } = createTabletTransport(fetchFn, baseUrl);
  return {
    async menu(signal?: AbortSignal): Promise<TabletMenu> {
      const menu = await getJson<TabletMenu>(menuPath, signal);
      return { ...menu, items: menu.items.map(item => ({ ...item, image_url: url(item.image_url) })) };
    },
    async options(productId: string, signal?: AbortSignal): Promise<TabletOptionGroup[]> {
      if (!idPattern.test(productId)) throw new RangeError("Produto inválido.");
      return (await getJson<{ data: TabletOptionGroup[] }>(
        `/v1/tablet/products/${productId}/options`, signal)).data;
    },
  };
}

export type TabletMenuApi = ReturnType<typeof createTabletMenuApi>;
