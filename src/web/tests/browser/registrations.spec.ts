// Cadastros pela tela, em banco limpo, na ordem de quem está implantando o restaurante.
// Roda só pelo scripts/test-web-registrations.py (banco descartável).
import { expect, test, type Page } from "@playwright/test";

const login = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const password = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";

type Step = {
  path: string;
  text?: Record<string, string>;
  pick?: Record<string, string>;
  on?: string[];
};

const steps: Step[] = [
  { path: "gestao/formas-pagamento", text: { "Código": "VALE", "Descrição": "Vale da casa", "Ordem": "9" },
    pick: { "Meio de pagamento (NFC-e)": "99 - Outros" } },
  { path: "gestao/taxas", text: { "De parcelas": "1", "Até parcelas": "1", "Taxa (%)": "1,5", "Dias para receber": "30" },
    pick: { "Forma de pagamento": "Vale da casa" } },
  { path: "gestao/categorias-contas", text: { "Nome": "Fornecedores diversos" },
    pick: { "Tipo": "Despesa", "Grupo do DRE": "Operacional" } },
  { path: "gestao/categorias-contas", text: { "Nome": "Bebidas" },
    pick: { "Tipo": "Despesa", "Subcategoria de": "Fornecedores diversos" } },
  { path: "catalogo/categorias", text: { "Nome": "Pratos" } },
  { path: "catalogo/unidades", text: { "Código": "UN", "Descrição": "Unidade" } },
  { path: "catalogo/produtos", text: { "Código": "PRD-1", "Descrição": "Frango grelhado" },
    pick: { "Categoria": "Pratos", "Unidade": "Unidade" } },
  { path: "catalogo/produtos", text: { "Código": "INS-1", "Descrição": "Filé de frango" },
    pick: { "Categoria": "Pratos", "Unidade": "Unidade" } },
  { path: "catalogo/complementos", text: { "Pergunta": "Acompanhamento?", "Máximo de respostas": "1",
    "Quantidade máxima": "1" }, pick: { "Cálculo do preço": "Soma os adicionais" } },
  { path: "catalogo/opcoes", text: { "Descrição": "Arroz" }, pick: { "Pergunta": "Acompanhamento?" } },
  { path: "catalogo/perguntas", pick: { "Produto": "Frango grelhado", "Pergunta": "Acompanhamento?" } },
  { path: "catalogo/cardapios", text: { "Nome": "Cardápio principal" }, pick: { "Canal": "Salão" } },
  { path: "catalogo/itens-cardapio", pick: { "Cardápio": "Cardápio principal", "Produto": "Frango grelhado" },
    on: ["Disponível no cardápio"] },
  { path: "catalogo/precos", text: { "Vigente desde": "2026-01-01", "Valor": "32,90" },
    pick: { "Produto": "Frango grelhado", "Canal": "Salão" } },
  { path: "catalogo/regioes-entrega", text: { "Nome da região": "Centro", "Taxa de entrega": "8,00" } },
  // Desligar um produto na filial é o uso principal desta tela: "Disponível" fica desmarcado.
  { path: "catalogo/disponibilidade", pick: { "Produto": "Filé de frango" } },
  { path: "salao/ambientes", text: { "Nome": "Salão" } },
  { path: "salao/mesas", text: { "Identificação": "M01" }, pick: { "Ambiente": "Salão" } },
  { path: "salao/setores", text: { "Nome": "Cozinha" } },
  { path: "administracao/clientes", text: { "Nome": "Maria Souza", "Telefone": "71999990000" } },
  { path: "administracao/enderecos", text: { "Rua": "Rua A", "Cidade": "Salvador", "UF": "BA" },
    pick: { "Cliente": "Maria Souza" } },
  { path: "administracao/fornecedores", text: { "Nome": "Distribuidora Sol", "CEP": "40000000",
    "Rua": "Rua B", "Número": "10", "Cidade": "Salvador", "UF": "BA" } },
  { path: "estoque/depositos", text: { "Código": "DEP", "Nome": "Principal" }, on: ["Depósito padrão"] },
  { path: "estoque/politicas", pick: { "Produto": "Filé de frango", "Comportamento": "Baixa direta",
    "Unidade base": "Unidade" } },
  { path: "estoque/conversoes", text: { "Fator": "1" },
    pick: { "Produto": "Filé de frango", "Unidade": "Unidade" } },
  { path: "estoque/fichas", text: { "Nome": "Ficha do frango" }, pick: { "Produto": "Frango grelhado" } },
  { path: "estoque/insumos", text: { "Quantidade": "1" },
    pick: { "Ficha": "Ficha do frango", "Produto componente": "Filé de frango" } },
];

const exact = (label: string) => new RegExp(`^${label.replace(/[?()]/g, "\\$&")}(\\s*\\(.*\\))?\\s*\\*?$`);

// Navega sem recarregar, como pelo menu: a sessão e o cache continuam os mesmos.
async function go(page: Page, path: string) {
  await page.evaluate(target => {
    window.history.pushState({}, "", target);
    window.dispatchEvent(new PopStateEvent("popstate"));
  }, `/admin/${path}`);
}

test("todos os cadastros gravam pela tela em banco limpo", async ({ page }) => {
  test.skip(!process.env.RHEMALICE_FOOD_E2E_REGISTRY, "exige banco limpo");
  test.setTimeout(240_000);
  await page.setViewportSize({ width: 1440, height: 900 });
  await page.goto("/admin/catalogo/produtos");
  await page.getByLabel("Usuário").fill(login);
  await page.getByRole("textbox", { name: "Senha" }).fill(password);
  await page.getByRole("button", { name: "Entrar no sistema" }).click();
  // Abrir Produtos antes de existir categoria é o que um usuário novo faz.
  await expect(page.getByRole("button", { name: "Novo produto" })).toBeVisible({ timeout: 20_000 });

  const dialog = page.getByRole("dialog");
  const failures: string[] = [];
  for (const step of steps) {
    await go(page, step.path);
    try {
      await page.getByRole("button", { name: /^Nov[oa] / }).click();
      for (const [label, wanted] of Object.entries(step.pick ?? {})) {
        const select = dialog.getByLabel(exact(label));
        const option = select.locator("option", { hasText: wanted });
        await option.first().waitFor({ state: "attached", timeout: 5_000 })
          .catch(() => { throw new Error(`"${wanted}" não aparece em ${label}`); });
        await select.selectOption(await option.first().getAttribute("value") ?? "");
      }
      for (const [label, value] of Object.entries(step.text ?? {})) {
        const name = label === "Fator" ? /^Fator/ : exact(label);
        await dialog.getByLabel(name).fill(value, { timeout: 5_000 });
      }
      for (const label of step.on ?? []) await dialog.getByLabel(label).check();
      await dialog.getByRole("button", { name: "Salvar" }).click();
      const alert = dialog.getByRole("alert");
      await expect.poll(async () => (await alert.count()) > 0 || (await dialog.count()) === 0,
        { timeout: 10_000 }).toBe(true);
      if (await dialog.count()) throw new Error(await alert.first().innerText());
    } catch (error) {
      failures.push(`${step.path}: ${String(error instanceof Error ? error.message : error).split("\n")[0]}`);
      if (await dialog.count()) await dialog.getByRole("button", { name: "Cancelar" }).click();
    }
  }
  expect(failures, failures.join("\n")).toEqual([]);
});
