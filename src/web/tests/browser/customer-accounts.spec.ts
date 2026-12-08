import { expect, test } from "@playwright/test";

const login = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const password = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";

// Semeado por scripts/test-web-registrations.py: Maria deve R$ 45,90 e o caixa está aberto.
test("fiado: recebe parcial e quita pela tela", async ({ page }) => {
  test.skip(!process.env.RHEMALICE_FOOD_E2E_FIADO, "exige o fiado semeado");
  await page.setViewportSize({ width: 1440, height: 900 });
  await page.goto("/admin/gestao/fiado");
  await page.getByLabel("Usuário").fill(login);
  await page.getByRole("textbox", { name: "Senha" }).fill(password);
  await page.getByRole("button", { name: "Entrar no sistema" }).click();

  await page.getByRole("gridcell", { name: "Maria" }).click({ timeout: 20_000 });
  const dialog = page.getByRole("dialog");
  const amount = dialog.getByLabel("Valor recebido");
  const method = dialog.getByLabel("Forma de pagamento");
  await expect(amount).toHaveValue("45,9");
  await amount.fill("20,00");
  await method.selectOption({ label: "Dinheiro" });
  await dialog.getByRole("button", { name: "Receber" }).click();
  // Saldo restante vira a sugestão do próximo recebimento.
  await expect(amount).toHaveValue("25,9");
  await method.selectOption({ label: "Dinheiro" });
  await dialog.getByRole("button", { name: "Receber" }).click();
  await expect(amount).toHaveCount(0);
  await expect(dialog.getByRole("gridcell", { name: "Pagamento" })).toHaveCount(2);
});
