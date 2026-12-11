// Rótulo humano dos registros usados em seletores e grades do catálogo. O ID continua sendo o valor
// interno (igualdade, envio à API); ele nunca é exibido como descrição.
import type { ResourceRow } from "../../shared/api/admin";

export const UNAVAILABLE_LABEL = "Registro indisponível";

const str = (row: ResourceRow, field: string): string => {
  const value = row[field];
  return typeof value === "string" ? value.trim() : "";
};

/** "código · descrição" quando houver os dois; pergunta, nome ou identificação nos demais cadastros. */
export function lookupLabel(row: ResourceRow): string {
  const code = str(row, "code");
  const text = str(row, "description") || str(row, "name") || str(row, "question")
    || str(row, "identification");
  if (code && text) return `${code} · ${text}`;
  return code || text || UNAVAILABLE_LABEL;
}

/** Rótulo de um ID dentro de um mapa id→rótulo; ausente (inativo/removido) vira "indisponível". */
export function labelFor(labels: ReadonlyMap<string, string> | undefined, id: unknown): string {
  if (typeof id !== "string" || id === "") return "—";
  return labels?.get(id) ?? UNAVAILABLE_LABEL;
}

const fold = (value: string) => value.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();

/** Pesquisa por descrição (sem acento/caixa); nunca casa com o ID. */
export function matchesLabel(label: string, query: string): boolean {
  const terms = fold(query).split(/\s+/).filter(Boolean);
  const haystack = fold(label);
  return terms.every(term => haystack.includes(term));
}

/**
 * Rótulos únicos para uma lista: nomes repetidos (ex.: duas categorias "Lanches" vindas de cargas
 * iniciais diferentes) ganham a ordem como diferencial. Não altera nem exclui nenhum registro.
 */
export function uniqueLabels(rows: ResourceRow[]): Map<string, string> {
  const base = rows.map(row => [row.id, lookupLabel(row)] as const);
  const count = new Map<string, number>();
  for (const [, label] of base) count.set(label, (count.get(label) ?? 0) + 1);
  const seen = new Map<string, number>();
  return new Map(base.map(([id, label]) => {
    if ((count.get(label) ?? 0) < 2) return [id, label];
    const row = rows.find(item => item.id === id) as ResourceRow;
    const order = typeof row.position === "number" ? `ordem ${row.position}` : "";
    const index = (seen.get(label) ?? 0) + 1;
    seen.set(label, index);
    return [id, `${label} (${order || `#${index}`})`];
  }));
}
