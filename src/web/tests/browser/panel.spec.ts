import { expect, request as apiRequest, test } from "@playwright/test";
import { mkdirSync } from "node:fs";
import { resolve } from "node:path";

const api = process.env.RHEMALICE_FOOD_E2E_API ?? "";
const adminLogin = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const adminPassword = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";
const establishment = process.env.RHEMALICE_FOOD_E2E_ESTABLISHMENT ?? "";
const productId = process.env.RHEMALICE_FOOD_E2E_KDS_DRINK ?? "";
const evidence = resolve("../../build/evidence/operational-web/phase-f");
test.skip(!api || !establishment || !productId, "Requer API local semeada (scripts/test-web-e2e.py).");
mkdirSync(evidence, { recursive: true });

async function adminContext() {
  const context = await apiRequest.newContext({ baseURL: api });
  const login = await context.post("/v1/sessions", { data: { login: adminLogin, password: adminPassword } });
  expect(login.status()).toBe(201);
  const token = ((await login.json()) as { token: string }).token;
  return { context, headers: { Authorization: "Bearer " + token } };
}

async function newOrder(headers: Record<string, string>, channel: "pickup" | "counter" | "delivery") {
  const { context } = await adminContext();
  try {
    const order = await context.post(establishment + "/orders", { headers, data: { channel } });
    expect(order.status()).toBe(201);
    const row = (await order.json()) as { id: string; call_number: string | null; number: number };
    expect((await context.post(`${establishment}/orders/${row.id}/items`, { headers,
      data: { product_id: productId, quantity: 1 } })).status()).toBe(201);
    expect((await context.post(`${establishment}/orders/${row.id}/send`, { headers })).status()).toBe(200);
    const board = await context.get(`${establishment}/production/board?status=active`, { headers });
    const item = ((await board.json()) as { data: { id: string; order_id: string; version: number }[] })
      .data.find(entry => entry.order_id === row.id)!;
    return { ...row, item };
  } finally {
    await context.dispose();
  }
}

async function setState(item: { id: string; version: number }, action: "start" | "ready" | "deliver") {
  const { context, headers } = await adminContext();
  try {
    const response = await context.post(`${establishment}/production/items/${item.id}/${action}`, {
      headers: { ...headers, "If-Match": `"${item.version}"` },
      data: action === "deliver" ? { quantity: 1 } : undefined,
    });
    expect(response.status()).toBe(200);
    return (await response.json()) as { version: number; status: string };
  } finally {
    await context.dispose();
  }
}

test("public panel pairs, displays orders, honors theme and revokes", async ({ page }) => {
  test.setTimeout(180_000);
  const { context, headers } = await adminContext();
  let code = "";
  let terminalId = "";
  let firstOrderId = "";
  let readyOrderId = "";
  let readyItem: { id: string; version: number } | null = null;
  try {
    const terminal = await context.post(establishment + "/table-terminals", { headers,
      data: { name: "Painel E2E", kind: "display" } });
    expect(terminal.status()).toBe(201);
    terminalId = ((await terminal.json()) as { id: string }).id;
    const pairing = await context.post(`${establishment}/table-terminals/${terminalId}/pairing-code`, { headers });
    expect(pairing.status()).toBe(201);
    code = ((await pairing.json()) as { code: string }).code;

    await page.setViewportSize({ width: 1280, height: 720 });
    await page.goto("/painel");
    await page.getByLabel("Código de pareamento").fill(code);
    await page.getByRole("button", { name: "Parear painel" }).click();
    await expect(page.getByText("Em preparação").first()).toBeVisible({ timeout: 15_000 });
    await page.reload();
    await expect(page.getByText("Em preparação").first()).toBeVisible({ timeout: 15_000 });
    await page.screenshot({ path: resolve(evidence, "panel-empty-1280-dark.png"), fullPage: true });

    const readyOrder = await newOrder(headers, "counter");
    readyOrderId = readyOrder.id;
    readyItem = readyOrder.item;
    for (let index = 0; index < 4; index += 1) {
      const order = await newOrder(headers, "counter");
      if (index === 1) firstOrderId = order.id;
    }
    const started = await setState(readyItem, "start");
    readyItem.version = started.version;
    const readyState = await setState(readyItem, "ready");
    readyItem.version = readyState.version;
    void firstOrderId;
    await expect(page.getByText("Prontos para retirada")).toBeVisible();
    await page.getByRole("button", { name: "Atualizar painel" }).click();
    await expect(page.getByText("Pronto", { exact: true }).first()).toBeVisible({ timeout: 15_000 });
    const publicCode = readyOrder.call_number ?? String(readyOrder.number);
    await expect(page.getByText(publicCode, { exact: true }).first()).toBeVisible({ timeout: 15_000 });
    await page.screenshot({ path: resolve(evidence, "panel-orders-1280-dark.png"), fullPage: true });

    for (const viewport of [{ width: 1920, height: 1080 }, { width: 3840, height: 2160 }]) {
      await page.setViewportSize(viewport);
      expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(true);
      await page.screenshot({ path: resolve(evidence, `panel-${viewport.width}-dark.png`), fullPage: false });
    }
    await page.setViewportSize({ width: 1280, height: 720 });

    // Tema e áudio continuam configuração administrativa (API); o painel só consome.
    const settingsResponse = await context.get(`${establishment}/public-panel/settings`, { headers });
    expect(settingsResponse.status()).toBe(200);
    const settings = (await settingsResponse.json()) as Record<string, unknown>;
    const settingsBody = { ...settings };
    delete settingsBody.version;
    const updated = await context.put(`${establishment}/public-panel/settings`, { headers: {
      ...headers, "If-Match": `"${settings.version}"` }, data: { ...settingsBody, theme: "light",
      display_name: "Painel E2E", institutional_message: "Bem-vindo ao salão" } });
    expect(updated.status(), await updated.text()).toBe(200);
    await page.getByRole("button", { name: "Atualizar painel" }).click();
    await expect(page.getByText("Bem-vindo ao salão")).toBeVisible({ timeout: 15_000 });
    await page.screenshot({ path: resolve(evidence, "panel-orders-1280-light.png"), fullPage: true });

    await page.context().setOffline(true);
    await page.getByRole("button", { name: "Atualizar painel" }).click();
    await expect(page.getByText(/Sem conexão/).first()).toBeVisible({ timeout: 15_000 });
    await page.screenshot({ path: resolve(evidence, "panel-disconnected-1280-light.png"), fullPage: true });
    await page.context().setOffline(false);

    // Rastreamento: estados recebido, preparando, pronto e entregue em outro pedido.
    const trackOrder = await newOrder(headers, "counter");
    const trackIssued = await context.post(`${establishment}/orders/${trackOrder.id}/tracking-token`, { headers });
    expect(trackIssued.status()).toBe(201);
    const trackToken = ((await trackIssued.json()) as { token: string }).token;
    await page.setViewportSize({ width: 390, height: 844 });
    await page.goto(`/rastreio#t=${trackToken}`);
    await page.reload();
    await expect(page.getByText("Pedido recebido", { exact: true }).first()).toBeVisible({ timeout: 15_000 });
    await page.screenshot({ path: resolve(evidence, "tracking-received-390.png"), fullPage: true });
    let trackState = { ...trackOrder.item, ...(await setState(trackOrder.item, "start")) };
    await page.getByRole("button", { name: "Atualizar" }).click();
    await expect(page.getByText("Em preparação", { exact: true }).first()).toBeVisible({ timeout: 15_000 });
    await page.screenshot({ path: resolve(evidence, "tracking-preparing-390.png"), fullPage: true });
    trackState = { ...trackOrder.item, ...(await setState(trackState, "ready")) };
    await page.getByRole("button", { name: "Atualizar" }).click();
    await expect(page.getByText("Pronto", { exact: true }).first()).toBeVisible({ timeout: 15_000 });
    await page.screenshot({ path: resolve(evidence, "tracking-ready-state-390.png"), fullPage: true });
    trackState = { ...trackOrder.item, ...(await setState(trackState, "deliver")) };
    await page.getByRole("button", { name: "Atualizar" }).click();
    await expect(page.getByText("Entregue", { exact: true }).first()).toBeVisible({ timeout: 15_000 });
    await page.screenshot({ path: resolve(evidence, "tracking-delivered-state-390.png"), fullPage: true });

    // Rastreamento individual pelo token do pedido já pronto.
    const issued = await context.post(`${establishment}/orders/${readyOrderId}/tracking-token`, { headers });
    expect(issued.status()).toBe(201);
    const token = ((await issued.json()) as { token: string }).token;
    await page.setViewportSize({ width: 390, height: 844 });
    await page.goto(`/rastreio#t=${token}`);
    await page.reload();
    await expect(page.getByText("Pronto", { exact: true }).first()).toBeVisible({ timeout: 15_000 });
    await page.screenshot({ path: resolve(evidence, "tracking-ready-390.png"), fullPage: true });
    if (readyItem) {
      const delivered = await setState(readyItem, "deliver");
      readyItem.version = delivered.version;
      await page.getByRole("button", { name: "Atualizar" }).click();
      await expect(page.getByText("Entregue", { exact: true }).first()).toBeVisible({ timeout: 15_000 });
      await page.screenshot({ path: resolve(evidence, "tracking-delivered-390.png"), fullPage: true });
    }
    for (const viewport of [{ width: 768, height: 1024 }, { width: 1440, height: 900 }]) {
      await page.setViewportSize(viewport);
      await page.screenshot({ path: resolve(evidence, `tracking-delivered-${viewport.width}.png`), fullPage: true });
    }
    await page.setViewportSize({ width: 390, height: 844 });
    await page.goto("/rastreio#t=" + "0".repeat(64));
    await page.reload();
    await expect(page.getByText("Acompanhamento indisponível")).toBeVisible({ timeout: 15_000 });
    await page.screenshot({ path: resolve(evidence, "tracking-invalid-390.png"), fullPage: true });

    // Revogação do painel: a próxima leitura volta ao pareamento.
    await context.post(`${establishment}/table-terminals/${terminalId}/revoke`, { headers });
    await page.goto("/painel");
    await expect(page.getByLabel("Código de pareamento")).toBeVisible({ timeout: 15_000 });
    await page.screenshot({ path: resolve(evidence, "panel-revoked-1280.png"), fullPage: true });
  } finally {
    await context.dispose();
  }
});
