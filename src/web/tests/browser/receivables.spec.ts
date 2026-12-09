import { expect, test } from "@playwright/test";

const login = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const password = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";

// Semeado por scripts/test-web-registrations.py: venda de R$ 45,90 no Pix com taxa de 1%.
test("contas a receber: recebe, desfaz e recebe de novo pela tela", async ({ page }) => {
  test.skip(!process.env.RHEMALICE_FOOD_E2E_RECEIVABLES, "exige a venda semeada");
  await page.setViewportSize({ width: 1440, height: 900 });
  await page.goto("/admin/gestao/contas-receber");
  await page.getByLabel("Usuário").fill(login);
  await page.getByRole("textbox", { name: "Senha" }).fill(password);
  await page.getByRole("button", { name: "Entrar no sistema" }).click();

  const dialog = page.getByRole("dialog");
  const sale = page.getByRole("gridcell", { name: /^Venda / });
  await sale.click({ timeout: 20_000 });
  await expect(dialog.getByLabel("Valor depositado")).toHaveValue("45,44");
  await dialog.getByRole("button", { name: "Receber" }).click();
  await expect(dialog).toHaveCount(0);

  await page.getByLabel("Situação", { exact: true }).selectOption("received");
  await sale.click();
  await dialog.getByLabel("Motivo").fill("conferência errada");
  await dialog.getByRole("button", { name: "Desfazer recebimento" }).click();
  await expect(dialog).toHaveCount(0);

  await page.getByLabel("Situação", { exact: true }).selectOption("pending");
  await sale.click();
  await dialog.getByRole("button", { name: "Receber" }).click();
  await expect(dialog).toHaveCount(0);
});
