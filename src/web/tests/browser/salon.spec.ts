import { expect, request as apiRequest, test } from "@playwright/test";
import { mkdirSync } from "node:fs";
import { resolve } from "node:path";

const api = process.env.RHEMALICE_FOOD_E2E_API ?? "";
const adminLogin = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const adminPassword = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";
const salonLogin = process.env.RHEMALICE_FOOD_E2E_SALON_LOGIN ?? "";
const salonPassword = process.env.RHEMALICE_FOOD_E2E_SALON_PASSWORD ?? "";
const establishment = process.env.RHEMALICE_FOOD_E2E_ESTABLISHMENT ?? "";
const productId = process.env.RHEMALICE_FOOD_E2E_SALON_PRODUCT ?? "";
const tableId = process.env.RHEMALICE_FOOD_E2E_SALON_TABLE ?? "";
const table2Id = process.env.RHEMALICE_FOOD_E2E_SALON_TABLE2 ?? "";
const evidence = resolve("../../build/evidence/operational-web/phase-e");
test.skip(!api || !salonLogin || !productId || !tableId || !table2Id,
  "Requer API local semeada (scripts/test-web-e2e.py).");
mkdirSync(evidence, { recursive: true });

async function adminContext() {
  const context = await apiRequest.newContext({ baseURL: api });
  const login = await context.post("/v1/sessions", { data: { login: adminLogin, password: adminPassword } });
  expect(login.status()).toBe(201);
  const token = ((await login.json()) as { token: string }).token;
  return { context, headers: { Authorization: "Bearer " + token } };
}

async function createSalonOrder(table: string) {
  const { context, headers } = await adminContext();
  try {
    const order = await context.post(establishment + "/orders", { headers,
      data: { channel: "salon", table_id: table } });
    expect(order.status()).toBe(201);
    const id = ((await order.json()) as { id: string }).id;
    expect((await context.post(`${establishment}/orders/${id}/items`, { headers,
      data: { product_id: productId, quantity: 1 } })).status()).toBe(201);
    expect((await context.post(`${establishment}/orders/${id}/send`, { headers })).status()).toBe(200);
    return id;
  } finally {
    await context.dispose();
  }
}

async function productionItem(orderId: string) {
  const { context, headers } = await adminContext();
  try {
    const board = await context.get(`${establishment}/production/board?status=active`, { headers });
    expect(board.status()).toBe(200);
    return ((await board.json()) as { data: { id: string; order_id: string; version: number; status: string }[] })
      .data.find(item => item.order_id === orderId);
  } finally {
    await context.dispose();
  }
}

test("salon dashboard, order composer, delivery, timeline and commercial regularization", async ({ page }) => {
  test.setTimeout(180_000);
  const orderId = await createSalonOrder(tableId);
  await page.setViewportSize({ width: 1440, height: 900 });
  await page.goto("/pedidos");
  await page.getByLabel("Usuário").fill(salonLogin);
  await page.getByRole("textbox", { name: "Senha" }).fill(salonPassword);
  await page.getByRole("button", { name: "Entrar" }).click();
  await expect(page.getByRole("heading", { name: "Pedidos e salão" })).toBeVisible({ timeout: 15_000 });
  const tableCard = page.getByRole("button", { name: /M04/ }).first();
  await expect(tableCard).toBeVisible({ timeout: 15_000 });
  await expect(page.getByText("Com itens prontos")).toBeVisible();
  await page.screenshot({ path: resolve(evidence, "salon-dashboard-1440-light.png"), fullPage: true });
  await page.screenshot({ path: resolve(evidence, "salon-empty-1440-light.png"), fullPage: true });
  for (const width of [390, 768, 1024]) {
    await page.setViewportSize({ width, height: width === 390 ? 844 : 900 });
    await page.screenshot({ path: resolve(evidence, `salon-dashboard-${width}-light.png`), fullPage: true });
  }
  await page.setViewportSize({ width: 1440, height: 900 });

  // Queda de conexão: o shell mantém a última leitura e avisa.
  await page.context().setOffline(true);
  await page.getByRole("button", { name: "Atualizar salão" }).click();
  await expect(page.getByText(/Sem conexão/).first()).toBeVisible({ timeout: 15_000 });
  await page.screenshot({ path: resolve(evidence, "salon-disconnected-1440-light.png"), fullPage: true });
  await page.context().setOffline(false);
  await page.getByRole("button", { name: "Atualizar salão" }).click();
  await expect(page.getByText(/Sem conexão/)).toHaveCount(0, { timeout: 15_000 });

  await tableCard.click();
  await expect(page.getByText("Comanda", { exact: false }).first()).toBeVisible();
  await expect(page.getByText("Prato KDS").first()).toBeVisible();

  // Registro de pedido reutilizando catálogo e complementos do PDV.
  await page.getByRole("button", { name: "Adicionar pedido" }).click();
  await page.screenshot({ path: resolve(evidence, "salon-composer-1440-light.png"), fullPage: true });
  await page.getByRole("button", { name: /Adicionar Prato KDS/ }).click();
  await page.getByRole("button", { name: "Adicionar à comanda" }).click();
  await expect(page.getByText("1 × Prato KDS")).toHaveCount(2, { timeout: 15_000 });
  await page.getByRole("button", { name: "Enviar produção" }).click();
  await expect(page.getByText("Pendente")).toHaveCount(0, { timeout: 15_000 });
  await page.evaluate(() => { window.scrollTo(0, 0); (document.activeElement as HTMLElement | null)?.blur(); });
  await page.screenshot({ path: resolve(evidence, "salon-order-detail-1440-light.png"), fullPage: true });

  // A cozinha progride o item; o salão vê o estado e confirma a entrega.
  const item = await productionItem(orderId);
  expect(item).toBeTruthy();
  const { context, headers } = await adminContext();
  try {
    const started = await context.post(`${establishment}/production/items/${item!.id}/start`, {
      headers: { ...headers, "If-Match": `"${item!.version}"` },
    });
    expect(started.status()).toBe(200);
    const version = ((await started.json()) as { version: number }).version;
    const ready = await context.post(`${establishment}/production/items/${item!.id}/ready`, {
      headers: { ...headers, "If-Match": `"${version}"` },
    });
    expect(ready.status()).toBe(200);
  } finally {
    await context.dispose();
  }
  await page.getByRole("button", { name: "Atualizar salão" }).click();
  await page.getByRole("button", { name: /Entregas/ }).click();
  await expect(page.getByRole("button", { name: "Entregar" }).first()).toBeVisible({ timeout: 15_000 });
  await page.screenshot({ path: resolve(evidence, "salon-deliveries-1440-light.png"), fullPage: true });
  await page.getByRole("button", { name: "Mesas" }).click();
  await page.getByRole("button", { name: "Entregar" }).first().click();
  await page.getByRole("button", { name: "Confirmar entrega" }).click();
  await expect(page.getByText("entregue").first()).toBeVisible({ timeout: 15_000 });

  await page.getByRole("tab", { name: "Histórico" }).click();
  await expect(page.getByText("Preparo iniciado")).toBeVisible();
  await expect(page.getByText("Entrega registrada")).toBeVisible();
  await page.evaluate(() => { window.scrollTo(0, 0); (document.activeElement as HTMLElement | null)?.blur(); });
  await page.screenshot({ path: resolve(evidence, "salon-timeline-1440-light.png"), fullPage: true });

  for (const viewport of [{ width: 390, height: 844 }, { width: 768, height: 1024 }, { width: 1024, height: 768 }]) {
    await page.setViewportSize(viewport);
    const overflow = await page.evaluate(() => ({
      document: document.documentElement.scrollWidth, viewport: window.innerWidth,
    }));
    expect(overflow.document, `overflow em ${viewport.width}px`).toBeLessThanOrEqual(overflow.viewport);
    await page.screenshot({ path: resolve(evidence, `salon-timeline-${viewport.width}-light.png`), fullPage: true });
  }
  await page.setViewportSize({ width: 1440, height: 900 });
  await page.getByRole("button", { name: "Tema claro" }).click();
  await page.screenshot({ path: resolve(evidence, "salon-timeline-1440-dark.png"), fullPage: true });
  await page.getByRole("button", { name: "Tema escuro" }).click();

  // Pendência comercial em outra mesa: produção cancelada não pode ser fechada sem decisão.
  const pendingOrder = await createSalonOrder(table2Id);
  const pendingItem = await productionItem(pendingOrder);
  expect(pendingItem).toBeTruthy();
  const { context: admin, headers: adminHeaders } = await adminContext();
  try {
    const request = await admin.post(`${establishment}/production/items/${pendingItem!.id}/cancel-request`, {
      headers: { ...adminHeaders, "If-Match": `"${pendingItem!.version}"` }, data: { reason: "teste de pendência" },
    });
    expect(request.status()).toBe(200);
    const requested = (await request.json()) as { version: number };
    expect((await admin.post(`${establishment}/production/items/${pendingItem!.id}/cancel-authorize`, {
      headers: { ...adminHeaders, "If-Match": `"${requested.version}"` } })).status()).toBe(200);
  } finally {
    await admin.dispose();
  }
  await page.getByRole("button", { name: "Atualizar salão" }).click();
  const pendingTable = page.getByRole("button", { name: /M05/ }).first();
  await expect(pendingTable).toContainText("Ocupada", { timeout: 15_000 });
  await pendingTable.click();
  await page.getByRole("tab", { name: "Itens" }).click();
  await expect(page.getByText("Regularização pendente").first()).toBeVisible({ timeout: 15_000 });
  await page.getByRole("button", { name: "Resolver" }).first().click();
  await page.getByRole("button", { name: "Manter a cobrança com autorização" }).click();
  await page.getByLabel("Justificativa obrigatória").fill("cortesia autorizada pela gerência");
  await page.getByRole("button", { name: "Confirmar regularização" }).click();
  await expect(page.getByText("Regularização pendente")).toHaveCount(0, { timeout: 15_000 });
  await page.screenshot({ path: resolve(evidence, "salon-commercial-resolved-1440-light.png"), fullPage: true });
  await page.getByRole("button", { name: /Chamados/ }).click();
  await page.screenshot({ path: resolve(evidence, "salon-requests-1440-light.png"), fullPage: true });
});
