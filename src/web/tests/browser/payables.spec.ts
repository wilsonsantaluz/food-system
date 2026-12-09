import { expect, test } from "@playwright/test";

const login = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const password = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";

// Semeado por scripts/test-web-registrations.py: categoria "Despesas fixas" e caixa aberto.
test("contas a pagar: lança parcelada, paga, estorna e cancela pela tela", async ({ page }) => {
  test.skip(!process.env.RHEMALICE_FOOD_E2E_PAYABLES, "exige a categoria e o caixa semeados");
  await page.setViewportSize({ width: 1440, height: 900 });
  await page.goto("/admin/gestao/contas-pagar");
  await page.getByLabel("Usuário").fill(login);
  await page.getByRole("textbox", { name: "Senha" }).fill(password);
  await page.getByRole("button", { name: "Entrar no sistema" }).click();

  await page.getByRole("button", { name: "Nova conta" }).click({ timeout: 20_000 });
  const dialog = page.getByRole("dialog");
  await dialog.getByLabel("Descrição").fill("Internet");
  await dialog.getByLabel("Categoria da conta").selectOption({ label: "Despesas fixas" });
  await dialog.getByLabel("Valor").fill("100,00");
  await dialog.getByLabel("Lançamento").selectOption("installments");
  await dialog.getByLabel("Quantidade").fill("2");
  await dialog.getByRole("button", { name: "Salvar" }).click();
  await expect(dialog).toHaveCount(0);

  // Só a primeira parcela vence até o fim deste mês.
  await page.getByRole("gridcell", { name: "Internet (1/2)" }).click();
  await expect(dialog.getByLabel("Valor pago")).toHaveValue("50");
  await dialog.getByLabel("Valor pago").fill("20,00");
  await dialog.getByLabel("Forma de pagamento").selectOption({ label: "Dinheiro" });
  await dialog.getByRole("button", { name: "Pagar" }).click();
  await expect(dialog.getByLabel("Valor pago")).toHaveValue("30");

  await dialog.getByLabel("Motivo do estorno").fill("lançado errado");
  await dialog.getByRole("button", { name: "Estornar" }).click();
  await expect(dialog.getByLabel("Valor pago")).toHaveValue("50");

  await dialog.getByLabel("Motivo do cancelamento").fill("contrato encerrado");
  await dialog.getByRole("button", { name: "Cancelar conta" }).click();
  await expect(dialog.getByText("cancelada: contrato encerrado")).toBeVisible();
});
