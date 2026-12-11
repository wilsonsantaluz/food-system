// Rascunho do editor de produto: estado local entre as etapas e regras de validação (funções puras).
import type { ResourceRow } from "../../shared/api/admin";
import { currentPrice } from "./montarCardapio";
import type { Channel } from "./montarCardapio";

export type SizeDraft = { key: string; id?: string; name: string; salon: number | null; delivery: number | null };

export type ProductDraft = {
  code: string; description: string; categoryId: string; unitId: string;
  requiresPreparation: boolean; active: boolean; composition: string;
  mode: "single" | "sizes";
  single: { salon: number | null; delivery: number | null };
  sizes: SizeDraft[];
  groupIds: string[];
  menuIds: string[];
};

export const stepLabels = ["Dados do produto", "Preços e tamanhos", "Personalização", "Publicação"] as const;

const str = (row: ResourceRow | null | undefined, field: string): string => {
  const value = row?.[field];
  return typeof value === "string" ? value : "";
};

export const emptyDraft = (): ProductDraft => ({
  code: "", description: "", categoryId: "", unitId: "", requiresPreparation: false, active: true,
  composition: "", mode: "single", single: { salon: null, delivery: null }, sizes: [], groupIds: [], menuIds: [],
});

const cents = (price: ResourceRow | null) => (price ? Number(price.amount_cents) : null);

/** Monta o rascunho a partir do que o servidor tem hoje para o produto. */
export function draftFromServer(product: ResourceRow, data: {
  sizes: ResourceRow[]; prices: ResourceRow[]; links: ResourceRow[]; menus: ResourceRow[]; menuItems: ResourceRow[]; now: string;
}): ProductDraft {
  const mine = data.sizes.filter(size => size.product_id === product.id && size.active !== false)
    .sort((a, b) => Number(a.position ?? 0) - Number(b.position ?? 0));
  const price = (sizeId: string | null, channel: Channel) =>
    cents(currentPrice(data.prices, product.id, sizeId, channel, data.now));
  return {
    code: str(product, "code"), description: str(product, "description"),
    categoryId: str(product, "category_id"), unitId: str(product, "unit_id"),
    requiresPreparation: product.requires_preparation === true, active: product.active !== false,
    composition: str(product, "composition"),
    mode: mine.length > 0 ? "sizes" : "single",
    single: { salon: price(null, "salon"), delivery: price(null, "delivery") },
    sizes: mine.map(size => ({ key: size.id, id: size.id, name: str(size, "name"),
      salon: price(size.id, "salon"), delivery: price(size.id, "delivery") })),
    groupIds: data.links.filter(link => link.product_id === product.id && link.active !== false)
      .sort((a, b) => Number(a.position ?? 0) - Number(b.position ?? 0)).map(link => str(link, "option_group_id")),
    menuIds: data.menuItems.filter(entry => entry.product_id === product.id && entry.active !== false)
      .map(entry => str(entry, "menu_id")),
  };
}

/** Mensagem do primeiro problema da etapa (índice 0..3) ou "" quando pode avançar. */
export type MenuInfo = { id: string; name: string; channel: Channel };

export function stepProblem(step: number, draft: ProductDraft, menus: readonly MenuInfo[] = []): string {
  if (step === 0) {
    if (!draft.code.trim()) return "Informe o código.";
    if (!draft.description.trim()) return "Informe o nome do produto.";
    if (!draft.categoryId) return "Escolha a categoria.";
    if (!draft.unitId) return "Escolha a unidade.";
  }
  if (step === 1 && draft.mode === "sizes") {
    if (draft.sizes.length === 0) return "Cadastre ao menos um tamanho ou volte para preço único.";
    const names = draft.sizes.map(size => size.name.trim().toLowerCase());
    if (names.some(name => !name)) return "Todo tamanho precisa de nome.";
    if (new Set(names).size !== names.length) return "Há tamanhos com o mesmo nome.";
  }
  if (step === 3) {
    // Não publica incompleto: todo cardápio marcado precisa de preço no canal dele.
    for (const menu of menus) {
      if (draft.menuIds.includes(menu.id) && !hasPrice(draft, menu.channel)) {
        return `Informe o preço de ${menu.channel === "delivery" ? "delivery" : "salão"} em Preços e tamanhos para publicar em “${menu.name}”.`;
      }
    }
  }
  return "";
}

/** O produto tem preço no canal (preço único ou todos os tamanhos)? Sem isso não vai ao cardápio. */
export function hasPrice(draft: ProductDraft, channel: Channel): boolean {
  if (draft.mode === "single") return draft.single[channel] !== null;
  return draft.sizes.length > 0 && draft.sizes.every(size => size[channel] !== null);
}

export type StepState = "active" | "valid" | "error" | "pending";

/** Situação visual da etapa: ativa, válida (já visitada e sem problema), com erro ou pendente. */
export function stepState(index: number, active: number, visited: number, draft: ProductDraft, editing: boolean,
  menus: readonly MenuInfo[] = []): StepState {
  if (index === active) return "active";
  const seen = editing || index <= visited;
  if (!seen) return "pending";
  return stepProblem(index, draft, menus) ? "error" : "valid";
}

/** Preço de vitrine do rascunho: o único ou o menor entre os tamanhos (null se nenhum preço). */
export function previewPrice(draft: ProductDraft, channel: Channel): { cents: number | null; from: boolean } {
  if (draft.mode === "single") return { cents: draft.single[channel], from: false };
  const values = draft.sizes.flatMap(size => size[channel] === null ? [] : [size[channel] as number]);
  return { cents: values.length > 0 ? Math.min(...values) : null, from: draft.sizes.length > 1 };
}
