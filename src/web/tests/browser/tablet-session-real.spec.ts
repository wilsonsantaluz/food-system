import { expect, request as apiRequest, test } from "@playwright/test";
import { resolve } from "node:path";

// Fase 9.7 contra a API real: o garçom inicia o atendimento no tablet da filial com o PIN
// individual e o código curto impresso da mesa; o consumidor só vê o cardápio depois disso.
const api = process.env.RHEMALICE_FOOD_E2E_API ?? "";
const terminalPath = process.env.RHEMALICE_FOOD_E2E_SESSION_TERMINAL ?? "";
const pin = process.env.RHEMALICE_FOOD_E2E_SESSION_PIN ?? "";
const tableCode = process.env.RHEMALICE_FOOD_E2E_SESSION_CODE ?? "";
const table = process.env.RHEMALICE_FOOD_E2E_SESSION_TABLE ?? "";
const login = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const password = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";
const baseURL = "http://127.0.0.1:4173";
const evidence = resolve("../../build/evidence");

test.skip(!api || !terminalPath || !pin || !tableCode, "Requer API local semeada (scripts/test-web-e2e.py).");

test("waiter starts the table attendance with the individual PIN and the printed table code", async ({ browser }) => {
  test.setTimeout(60_000);
  const staff = await apiRequest.newContext({ baseURL: api });
  const session = await staff.post("/v1/sessions", { data: { login, password } });
  expect(session.status()).toBe(201);
  const headers = { Authorization: "Bearer " + ((await session.json()) as { token: string }).token };
  const pairing = await staff.post(terminalPath + "/pairing-code", { headers });
  expect(pairing.status()).toBe(201);
  const pairingCode = ((await pairing.json()) as { code_display: string }).code_display;

  const context = await browser.newContext({ baseURL, serviceWorkers: "block", viewport: { width: 1280, height: 800 } });
  try {
    const page = await context.newPage();
    await page.goto("/tablet");
    await page.getByLabel("Código de pareamento").fill(pairingCode);
    await page.getByRole("button", { name: "Vincular tablet" }).click();
    // Terminal da filial: antes do garçom, o consumidor não entra no cardápio.
    await expect(page.getByRole("heading", { name: "Iniciar atendimento" })).toBeVisible();
    await expect(page).not.toHaveURL(/\/tablet\/menu$/);

    // PIN errado: a mesma mensagem para PIN ou mesa, sem revelar qual falhou.
    await page.getByLabel("Seu PIN").fill("111111");
    await page.getByLabel("Código da mesa").fill(tableCode);
    await page.getByRole("button", { name: "Iniciar atendimento" }).click();
    await expect(page.getByText("PIN ou código da mesa incorreto")).toBeVisible();

    await page.getByLabel("Seu PIN").fill(pin);
    await page.getByRole("button", { name: "Iniciar atendimento" }).click();
    // Fase 9.9: uma etapa opcional de CPF antes do cardápio.
    await expect(page.getByRole("heading", { name: "Identificação opcional" })).toBeVisible({ timeout: 20_000 });
    await page.getByRole("button", { name: "Continuar sem CPF" }).click();
    await expect(page).toHaveURL(/\/tablet\/menu$/, { timeout: 15_000 });
    await expect(page.getByText(`Mesa ${table}`, { exact: true })).toBeVisible();
    await expect(page.getByRole("heading", { name: "Pratos" })).toBeVisible();
    await page.screenshot({ path: resolve(evidence, "tablet-session-started-light.png"), animations: "disabled" });
    await page.getByRole("button", { name: "Usar tema escuro" }).click();
    await page.screenshot({ path: resolve(evidence, "tablet-session-started-dark.png"), animations: "disabled" });
    await page.getByRole("button", { name: "Usar tema claro" }).click();
    // O consumidor não tem ação para trocar de mesa nem para liberar o atendimento.
    await expect(page.getByRole("button", { name: /Trocar mesa|Encerrar atendimento|Liberar mesa/ })).toHaveCount(0);
  } finally {
    await context.close();
    await staff.dispose();
  }
});
