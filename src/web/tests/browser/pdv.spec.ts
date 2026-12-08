import { expect, test } from "@playwright/test";
import { mkdirSync } from "node:fs";
import { resolve } from "node:path";

// PDV contra a API real. O operador é exclusivo do teste (caixa próprio), semeado por
// scripts/test-web-e2e.py; assim o teste não disputa a sessão de caixa dos testes do tablet.
const login = process.env.RHEMALICE_FOOD_E2E_PDV_LOGIN ?? "";
const password = process.env.RHEMALICE_FOOD_E2E_PDV_PASSWORD ?? "";
const evidence = resolve("../../build/evidence/operational-web/phase-c");
test.skip(!login, "Requer API local semeada (scripts/test-web-e2e.py).");
mkdirSync(evidence, { recursive: true });

test("PDV opens cash, sells, sends to production and receives", async ({ page }) => {
  test.setTimeout(120_000);
  await page.setViewportSize({ width: 1440, height: 900 });
  await page.goto("/pdv");
  await page.getByLabel("Usuário").fill(login);
  await page.getByRole("textbox", { name: "Senha" }).fill(password);
  await page.getByRole("button", { name: "Entrar" }).click();
  await expect(page.getByRole("heading", { name: "Ponto de venda", exact: true })).toBeVisible();
  await expect(page.getByRole("button", { name: "Caixa fechado" })).toBeVisible({ timeout: 15_000 });

  await page.getByText("Caixa fechado").click();
  const cash = page.getByRole("dialog");
  await cash.getByLabel("Saldo inicial (R$)").fill("0");
  await cash.getByRole("button", { name: "Abrir caixa" }).click();
  await expect(page.getByRole("button", { name: /Caixa aberto/ })).toBeVisible({ timeout: 15_000 });

  await page.getByRole("button", { name: "Nova venda" }).first().click();
  await expect(page.getByText(/Comanda \d+/)).toBeVisible();
  await page.getByRole("button", { name: /Prato feito/ }).first().click();
  const product = page.getByRole("dialog");
  await product.getByRole("radio", { name: /Salada/ }).click();
  await product.getByRole("button", { name: "Adicionar à comanda" }).click();
  await expect(page.getByRole("heading", { name: "Ponto de venda", exact: true })).toBeVisible();
  await expect(page.getByText("Prato feito").last()).toBeVisible();
  await page.screenshot({ path: resolve(evidence, "pdv-order-light.png"), fullPage: true });
  await page.getByRole("button", { name: "Tema claro" }).click();
  await page.screenshot({ path: resolve(evidence, "pdv-order-dark.png"), fullPage: true });
  await page.getByRole("button", { name: "Tema escuro" }).click();

  await page.getByRole("button", { name: "Enviar produção" }).click();
  await expect(page.getByText(/Enviado/)).toBeVisible({ timeout: 15_000 });

  await page.getByRole("button", { name: "Link de rastreio" }).click();
  const tracking = page.getByRole("dialog");
  await expect(tracking.getByRole("heading", { name: /Rastreio do pedido/ })).toBeVisible();
  await expect(tracking.getByRole("img", { name: /QR Code do rastreio/ })).toBeVisible({ timeout: 15_000 });
  await expect(tracking.getByText(/\/rastreio#t=/)).toBeVisible();
  const publicEvidence = resolve("../../build/evidence/operational-web/phase-f");
  mkdirSync(publicEvidence, { recursive: true });
  await page.screenshot({ path: resolve(publicEvidence, "tracking-qr-pdv-1440.png"), fullPage: true });
  await tracking.getByRole("button", { name: "Fechar" }).click();

  await page.getByRole("button", { name: "Receber" }).click();
  const payment = page.getByRole("dialog");
  await expect(payment.getByText("Fechar comanda").first()).toBeVisible();
  await payment.getByRole("button", { name: "Fechar comanda" }).click();
  await expect(payment.getByText("Forma de pagamento")).toBeVisible({ timeout: 15_000 });
  await payment.getByRole("button", { name: "Dinheiro" }).click();
  await payment.getByRole("button", { name: "Confirmar recebimento" }).click();
  await expect(payment.getByText(/Comanda paga|Recebimento concluído/).first()).toBeVisible({ timeout: 20_000 });
  await page.screenshot({ path: resolve(evidence, "pdv-paid-light.png"), fullPage: true });
  await payment.getByRole("button", { name: "Fechar" }).last().click();

  await page.getByRole("button", { name: "Fechar caixa" }).click();
  const closeCash = page.getByRole("dialog");
  for (const input of await closeCash.getByLabel("Contado (R$)").all()) await input.fill("0");
  await closeCash.getByRole("button", { name: "Fechar caixa" }).click();
  await closeCash.getByRole("button", { name: "Confirmar fechamento" }).click();
  await expect(page.getByRole("button", { name: "Caixa fechado" })).toBeVisible({ timeout: 15_000 });
});

test("PDV mobile keeps an order summary while the catalog is visible", async ({ page }) => {
  test.setTimeout(90_000);
  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto("/pdv");
  await page.getByLabel("Usuário").fill(login);
  await page.getByRole("textbox", { name: "Senha" }).fill(password);
  await page.getByRole("button", { name: "Entrar" }).click();
  await expect(page.getByRole("heading", { name: "Ponto de venda", exact: true })).toBeVisible();
  await page.getByRole("button", { name: "Nova venda" }).first().click();
  await expect(page.getByText(/Comanda \d+/)).toBeVisible();
  await page.getByRole("button", { name: "Catálogo" }).click();
  await page.getByRole("button", { name: /Suco de laranja/ }).first().click();
  const product = page.getByRole("dialog");
  await product.getByRole("button", { name: "Adicionar à comanda" }).click();
  await expect(page.getByRole("button", { name: /Comanda · 1/ })).toBeVisible();
  expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(true);
  await page.screenshot({ path: resolve(evidence, "pdv-mobile-catalog-light.png"), fullPage: true });
  await page.getByRole("button", { name: /Comanda · 1/ }).click();
  await expect(page.getByText(/Comanda \d+/)).toBeVisible();
  await page.screenshot({ path: resolve(evidence, "pdv-mobile-order-light.png"), fullPage: true });
});
