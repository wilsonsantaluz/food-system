import { expect, request as apiRequest, test } from "@playwright/test";
import { mkdirSync } from "node:fs";
import { resolve } from "node:path";

const api = process.env.RHEMALICE_FOOD_E2E_API ?? "";
const adminLogin = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const adminPassword = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";
const kdsLogin = process.env.RHEMALICE_FOOD_E2E_KDS_LOGIN ?? "";
const kdsPassword = process.env.RHEMALICE_FOOD_E2E_KDS_PASSWORD ?? "";
const establishment = process.env.RHEMALICE_FOOD_E2E_ESTABLISHMENT ?? "";
const productId = process.env.RHEMALICE_FOOD_E2E_KDS_PRODUCT ?? "";
const drinkId = process.env.RHEMALICE_FOOD_E2E_KDS_DRINK ?? "";
const evidence = resolve("../../build/evidence/operational-web/phase-d");
test.skip(!api || !kdsLogin || !productId || !drinkId, "Requer API local semeada (scripts/test-web-e2e.py).");
mkdirSync(evidence, { recursive: true });

async function createProductionOrder(): Promise<string> {
  const context = await apiRequest.newContext({ baseURL: api });
  try {
    const login = await context.post("/v1/sessions", { data: { login: adminLogin, password: adminPassword } });
    expect(login.status()).toBe(201);
    const token = ((await login.json()) as { token: string }).token;
    const headers = { Authorization: "Bearer " + token };
    const order = await context.post(establishment + "/orders", { headers, data: { channel: "counter" } });
    expect(order.status()).toBe(201);
    const id = ((await order.json()) as { id: string }).id;
    for (const product of [productId, drinkId]) {
      expect((await context.post(`${establishment}/orders/${id}/items`, {
        headers, data: { product_id: product, quantity: 2 },
      })).status()).toBe(201);
    }
    expect((await context.post(`${establishment}/orders/${id}/send`, { headers })).status()).toBe(200);
    return id;
  } finally {
    await context.dispose();
  }
}

test("KDS shows production, changes state, displays history and hides actions in view mode", async ({ page }) => {
  test.setTimeout(120_000);
  await createProductionOrder();
  await page.clock.install({ time: new Date() });
  await page.setViewportSize({ width: 1440, height: 900 });
  await page.goto("/cozinha");
  await page.getByLabel("Usuário").fill(kdsLogin);
  await page.getByRole("textbox", { name: "Senha" }).fill(kdsPassword);
  await page.getByRole("button", { name: "Entrar" }).click();
  await expect(page.getByRole("heading", { name: "Produção", exact: true })).toBeVisible();
  const card = page.locator("[data-kds-item]").filter({ hasText: "Prato KDS" });
  await expect(card).toBeVisible({ timeout: 15_000 });
  await expect(card.getByRole("button", { name: "Iniciar preparo" })).toBeVisible();
  const drinkCard = page.locator("[data-kds-item]").filter({ hasText: "Bebida KDS" });
  await expect(drinkCard).toBeVisible();
  await expect(drinkCard.getByText("Bar", { exact: false }).first()).toBeVisible();
  await expect(page.getByText("Sobremesas", { exact: true })).toBeVisible();
  await page.screenshot({ path: resolve(evidence, "kds-multisector-light.png"), fullPage: true });
  await page.screenshot({ path: resolve(evidence, "kds-1440-light.png"), fullPage: true });

  // Fila vazia: setor configurado sem itens ativos.
  await page.getByText("Sobremesas", { exact: true }).click();
  await expect(page.getByText("Novos pedidos aparecerão aqui.").first()).toBeVisible();
  await page.screenshot({ path: resolve(evidence, "kds-empty-light.png"), fullPage: true });
  await page.getByText("Todos os setores", { exact: true }).click();
  await expect(card).toBeVisible();

  // Queda de conexão: a última leitura permanece visível e o aviso aparece.
  await page.context().setOffline(true);
  await page.getByRole("button", { name: "Atualizar produção" }).click();
  await expect(page.getByText(/Sem conexão/).first()).toBeVisible({ timeout: 15_000 });
  await page.screenshot({ path: resolve(evidence, "kds-disconnected-light.png"), fullPage: true });
  await page.context().setOffline(false);
  await page.getByRole("button", { name: "Atualizar produção" }).click();
  await expect(page.getByText(/Sem conexão/)).toHaveCount(0, { timeout: 15_000 });

  // Tempo do servidor + relógio controlado: demonstra o estado de atraso sem esperar 25 minutos.
  await page.clock.setSystemTime(new Date(Date.now() + 26 * 60_000));
  await page.clock.fastForward(11_000);
  await page.getByRole("button", { name: "Atualizar produção" }).click();
  await expect(card.getByText("Atrasado — prioridade")).toBeVisible();
  await page.screenshot({ path: resolve(evidence, "kds-overdue-light.png"), fullPage: true });

  await page.getByRole("button", { name: "Tema claro" }).click();
  await page.screenshot({ path: resolve(evidence, "kds-1440-dark.png"), fullPage: true });
  await page.getByRole("button", { name: "Tema escuro" }).click();

  for (const viewport of [{ width: 390, height: 844 }, { width: 768, height: 1024 }, { width: 1024, height: 768 },
    { width: 1920, height: 1080 }]) {
    await page.setViewportSize(viewport);
    await expect(card).toBeVisible();
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(true);
    await page.screenshot({ path: resolve(evidence, `kds-${viewport.width}-light.png`), fullPage: true });
  }
  await page.setViewportSize({ width: 1440, height: 900 });

  await page.getByRole("button", { name: "Visualização" }).click();
  await expect(card.getByRole("button", { name: "Iniciar preparo" })).toHaveCount(0);
  await page.screenshot({ path: resolve(evidence, "kds-display-light.png"), fullPage: true });
  await page.getByRole("button", { name: "Interativo" }).click();

  await card.getByRole("button", { name: "Iniciar preparo" }).click();
  await expect(card.getByRole("button", { name: "Marcar pronto" })).toBeVisible({ timeout: 15_000 });
  await card.getByRole("button", { name: "Marcar pronto" }).click();
  await expect(card.getByRole("button", { name: "Entregar" })).toBeVisible({ timeout: 15_000 });
  await card.getByRole("button", { name: "Histórico" }).click();
  const history = page.getByRole("dialog");
  await expect(history.getByText("Preparo iniciado")).toBeVisible();
  await expect(history.getByText("Pronto", { exact: true })).toBeVisible();
  await history.getByRole("button", { name: "Fechar" }).click();
  await card.getByRole("button", { name: "Entregar" }).click();
  await expect(card).toHaveCount(0, { timeout: 15_000 });
  await page.screenshot({ path: resolve(evidence, "kds-delivered-light.png"), fullPage: true });
});
