import { expect, request as apiRequest, test, type Page } from "@playwright/test";
import { mkdirSync } from "node:fs";
import { resolve } from "node:path";

// Alerta sonoro da cozinha, região de entrega e preço com término, contra a API semeada.
const api = process.env.RHEMALICE_FOOD_E2E_API ?? "";
const login = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const password = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";
const kdsLogin = process.env.RHEMALICE_FOOD_E2E_KDS_LOGIN ?? "";
const kdsPassword = process.env.RHEMALICE_FOOD_E2E_KDS_PASSWORD ?? "";
const establishment = process.env.RHEMALICE_FOOD_E2E_ESTABLISHMENT ?? "";
const productId = process.env.RHEMALICE_FOOD_E2E_KDS_PRODUCT ?? "";
const evidence = resolve("../../build/evidence/alerts-and-registry");
test.skip(!api || !login || !kdsLogin, "Requer API local semeada (scripts/test-web-e2e.py).");
mkdirSync(evidence, { recursive: true });

async function sendOrder() {
  const context = await apiRequest.newContext({ baseURL: api });
  try {
    const session = await context.post("/v1/sessions", { data: { login, password } });
    const headers = { Authorization: "Bearer " + ((await session.json()) as { token: string }).token };
    const order = await context.post(establishment + "/orders", { headers, data: { channel: "counter" } });
    const id = ((await order.json()) as { id: string }).id;
    expect((await context.post(`${establishment}/orders/${id}/items`,
      { headers, data: { product_id: productId, quantity: 1 } })).status()).toBe(201);
    expect((await context.post(`${establishment}/orders/${id}/send`, { headers })).status()).toBe(200);
  } finally {
    await context.dispose();
  }
}

const tones = (page: Page) => page.evaluate(() => (window as unknown as { tones: number }).tones);

test("cozinha toca ao ativar o som e no primeiro pedido que chega à fila vazia", async ({ page }) => {
  await page.addInitScript(() => {
    const counter = window as unknown as { tones: number };
    counter.tones = 0;
    const start = OscillatorNode.prototype.start;
    OscillatorNode.prototype.start = function (when?: number) { counter.tones += 1; start.call(this, when); };
  });
  let empty = true;
  await page.route("**/production/board**", async route => {
    const response = await route.fetch();
    const body = await response.json();
    await route.fulfill({ response, json: empty ? (Array.isArray(body) ? [] : { ...body, data: [] }) : body });
  });
  await page.goto("/cozinha");
  await page.getByLabel("Usuário").fill(kdsLogin);
  await page.getByRole("textbox", { name: "Senha" }).fill(kdsPassword);
  await page.getByRole("button", { name: "Entrar" }).click();
  await expect(page.getByText("Novos pedidos aparecerão aqui.").first()).toBeVisible({ timeout: 20_000 });
  await page.getByRole("button", { name: "Ativar som" }).click();
  expect(await tones(page)).toBe(2);
  await sendOrder();
  empty = false;
  await expect.poll(() => tones(page), { timeout: 20_000 }).toBe(4);
  await page.screenshot({ path: resolve(evidence, "cozinha-som.png") });
});

test("região de entrega e preço com término são gravados e reexibidos", async ({ page }) => {
  await page.setViewportSize({ width: 1440, height: 900 });
  const nav = page.getByRole("navigation", { name: "Módulos administrativos" });
  await page.goto("/admin/catalogo/regioes-entrega");
  await page.getByLabel("Usuário").fill(login);
  await page.getByRole("textbox", { name: "Senha" }).fill(password);
  await page.getByRole("button", { name: "Entrar no sistema" }).click();
  await expect(nav).toBeVisible({ timeout: 20_000 });
  await expect(page.getByRole("heading", { name: "Regiões de entrega" })).toBeVisible();

  await page.getByRole("button", { name: /Nov[oa] região/ }).click();
  const dialog = page.getByRole("dialog");
  await dialog.getByLabel("Nome da região").fill("Centro Histórico");
  await dialog.getByLabel("Taxa de entrega").fill("8,50");
  await dialog.getByLabel("Prazo estimado (min)").fill("40");
  await page.screenshot({ path: resolve(evidence, "regiao-editor.png") });
  await dialog.getByRole("button", { name: "Salvar" }).click();
  await expect(page.getByText("Centro Histórico")).toBeVisible();
  await page.screenshot({ path: resolve(evidence, "regiao-lista.png") });

  // A sessão fica só em memória: abrir outra URL pede o login de novo.
  await page.goto("/admin/catalogo/precos");
  await page.getByLabel("Usuário").fill(login);
  await page.getByRole("textbox", { name: "Senha" }).fill(password);
  await page.getByRole("button", { name: "Entrar no sistema" }).click();
  await expect(page.getByRole("heading", { name: "Preços" })).toBeVisible();
  await page.getByRole("button", { name: "Editar" }).first().click();
  await dialog.getByLabel("Vigente até", { exact: true }).fill("2027-12-31");
  await page.screenshot({ path: resolve(evidence, "preco-editor.png") });
  await dialog.getByRole("button", { name: "Salvar" }).click();
  await expect(dialog).toHaveCount(0);
  await expect(page.getByText("31/12/2027, 23:59")).toBeVisible();
  await page.screenshot({ path: resolve(evidence, "preco-lista.png") });
});
