import { readFileSync } from "node:fs";
import { expect, test } from "@playwright/test";

const login = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const password = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";

// Semeado por scripts/test-web-registrations.py: venda de R$ 45,90 no Pix com taxa de 1%.
test("resultado: mostra o DRE do ano e exporta a planilha", async ({ page }) => {
  test.skip(!process.env.RHEMALICE_FOOD_E2E_REPORT, "exige a venda semeada");
  await page.setViewportSize({ width: 1440, height: 900 });
  await page.goto("/admin/gestao/resultado");
  await page.getByLabel("Usuário").fill(login);
  await page.getByRole("textbox", { name: "Senha" }).fill(password);
  await page.getByRole("button", { name: "Entrar no sistema" }).click();

  const dre = page.getByRole("table", { name: "DRE simplificado" });
  await expect(dre.getByRole("row", { name: /^Resultado líquido/ })).toContainText("45,44",
    { timeout: 20_000 });
  const waiting = page.waitForEvent("download");
  await page.getByRole("button", { name: "Exportar planilha" }).click();
  const file = await (await waiting).path();
  expect(readFileSync(file, "utf-8")).toContain('"Receita de vendas";');
});
