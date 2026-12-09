import { expect, test } from "@playwright/test";

const login = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const password = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";

const pages = ["gestao/categorias-contas", "gestao/taxas", "gestao/contas-pagar", "gestao/contas-receber",
  "gestao/resultado", "administracao/fornecedores"];

// Semeado por scripts/test-web-registrations.py: duas vendas no Pix ainda sem recebimento.
test("financeiro: recebe em lote e fotografa as telas", async ({ page }) => {
  test.skip(!process.env.RHEMALICE_FOOD_E2E_SCREENS, "exige as vendas semeadas");
  test.setTimeout(180_000);
  await page.setViewportSize({ width: 1440, height: 900 });
  await page.goto("/admin/gestao/contas-receber");
  await page.getByLabel("Usuário").fill(login);
  await page.getByRole("textbox", { name: "Senha" }).fill(password);
  await page.getByRole("button", { name: "Entrar no sistema" }).click();

  page.on("dialog", prompt => void prompt.accept());
  const bulk = page.getByRole("button", { name: /^Receber \d+ vencidos$/ });
  await bulk.click({ timeout: 20_000 });
  await expect(bulk).toHaveCount(0, { timeout: 20_000 });
  await expect(page.getByRole("gridcell", { name: /^Venda / })).toHaveCount(0);

  const shoot = async (suffix: string) => {
    for (const path of pages) {
      await page.evaluate(target => {
        window.history.pushState({}, "", target);
        window.dispatchEvent(new PopStateEvent("popstate"));
      }, `/admin/${path}`);
      await page.waitForLoadState("networkidle");
      await expect(page.locator(".MuiSkeleton-root")).toHaveCount(0, { timeout: 20_000 });
      // Nada pode empurrar a página para os lados.
      expect.soft(await page.evaluate(() => document.documentElement.scrollWidth), `${path} ${suffix}`)
        .toBeLessThanOrEqual(page.viewportSize()!.width);
      await page.screenshot({ path: `../../build/evidence/financeiro/${path.split("/")[1]}-${suffix}.png`,
        fullPage: true });
    }
  };
  await shoot("claro");
  await page.getByRole("button", { name: "Alternar tema" }).click();
  await shoot("escuro");
  await page.setViewportSize({ width: 390, height: 844 });
  await shoot("estreito");
});
