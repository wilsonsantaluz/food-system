// Montagem do pedido em etapas (tablet): tamanho, uma pergunta por tela e, por fim, quantidade e
// observação. Só lógica pura; a tela fica em apps/tablet/ProductDialog.tsx.
import type { TabletMenuItem, TabletOptionGroup, TabletSize } from "../menu/api";
import { hasSizes } from "../menu/api";
import { checkGroup } from "./cart";
import type { Selection } from "./cart";

export type Step =
  | { kind: "size"; sizes: TabletSize[] }
  | { kind: "group"; group: TabletOptionGroup }
  | { kind: "finish" };

/** Tamanho primeiro (se o produto tem), depois cada pergunta na ordem do produto e o fechamento. */
export function buildSteps(item: TabletMenuItem, groups: TabletOptionGroup[]): Step[] {
  const steps: Step[] = [];
  if (hasSizes(item)) steps.push({ kind: "size", sizes: item.sizes ?? [] });
  for (const group of groups) steps.push({ kind: "group", group });
  steps.push({ kind: "finish" });
  return steps;
}

/** "2 de 6": posição da etapa atual entre todas (a última é o fechamento). */
export function stepCounter(index: number, total: number): string {
  return `${index + 1} de ${total}`;
}

/** Pergunta opcional: pode ser pulada sem escolher nada. */
export function canSkip(step: Step): boolean {
  return step.kind === "group" && step.group.min_answers === 0 && step.group.min_quantity === 0;
}

/** A etapa está completa e o cliente pode avançar? */
export function stepComplete(step: Step, selections: Selection[], size: TabletSize | null): boolean {
  if (step.kind === "size") return size !== null && step.sizes.some(s => s.id === size.id);
  if (step.kind === "group") return checkGroup(step.group, selections).ok;
  return true;
}

/** Primeira etapa ainda incompleta (para abrir a edição de um item já montado no ponto certo). */
export function firstIncomplete(steps: Step[], selections: Selection[], size: TabletSize | null): number {
  const index = steps.findIndex(step => !stepComplete(step, selections, size));
  return index === -1 ? steps.length - 1 : index;
}

/** Texto do botão de avançar: "Avançar", "Pular" (opcional sem escolha) ou "Revisar". */
export function nextLabel(steps: Step[], index: number, selections: Selection[]): string {
  const step = steps[index];
  if (index === steps.length - 2) return step.kind === "group" && canSkip(step) && checkGroup(step.group, selections).answers === 0
    ? "Pular e revisar" : "Revisar pedido";
  if (canSkip(step) && step.kind === "group" && checkGroup(step.group, selections).answers === 0) return "Pular";
  return "Avançar";
}
