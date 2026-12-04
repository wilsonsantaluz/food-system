import { expect, request as apiRequest, test } from "@playwright/test";
import { mkdirSync } from "node:fs";
import { resolve } from "node:path";

// Fase G contra a API real semeada por scripts/test-web-e2e.py: navegação de quatro destinos,
// acompanhamento de produção (incluindo entrega parcial), chamados e conta no tablet.
const api = process.env.RHEMALICE_FOOD_E2E_API ?? "";
const terminalPath = process.env.RHEMALICE_FOOD_E2E_SESSION_TERMINAL ?? "";
const pin = process.env.RHEMALICE_FOOD_E2E_SESSION_PIN ?? "";
const establishment = process.env.RHEMALICE_FOOD_E2E_ESTABLISHMENT ?? "";
const login = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const password = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";
const baseURL = "http://127.0.0.1:4173";
const evidence = resolve("../../build/evidence/operational-web/phase-g");
mkdirSync(evidence, { recursive: true });

test.skip(!api || !terminalPath || !pin || !establishment, "Requer API local semeada (scripts/test-web-e2e.py).");

async function staffApi() {
  const context = await apiRequest.newContext({ baseURL: api });
  const session = await context.post("/v1/sessions", { data: { login, password } });
  expect(session.status()).toBe(201);
  const headers = { Authorization: "Bearer " + ((await session.json()) as { token: string }).token };
  return {
    async dedicatedTable(): Promise<{ pairingCode: string; tableCode: string; tableId: string }> {
      const terminal = ((await (await context.post(establishment + "/table-terminals",
        { headers, data: { name: "Tablet Fase G" } })).json()) as { id: string });
      const pairing = ((await (await context.post(establishment + `/table-terminals/${terminal.id}/pairing-code`,
        { headers })).json()) as { code_display: string });
      const room = ((await (await context.post(establishment + "/rooms",
        { headers, data: { name: "Fase G" } })).json()) as { id: string });
      const tableRow = ((await (await context.post(establishment + "/tables",
        { headers, data: { room_id: room.id, identification: "G1" } })).json()) as { id: string });
      const tableCodeRow = ((await (await context.post(establishment + `/tables/${tableRow.id}/access-code`,
        { headers })).json()) as { code_display: string });
      return { pairingCode: pairing.code_display, tableCode: tableCodeRow.code_display, tableId: tableRow.id };
    },
    async orderId(tableId: string): Promise<string> {
      const orders = ((await (await context.get(establishment + "/orders?status=active", { headers })).json()) as
        { data: { id: string; table_id: string | null }[] }).data;
      const order = orders.find(row => row.table_id === tableId);
      if (!order) throw new Error("Comanda da mesa não encontrada.");
      return order.id;
    },
    async deliverPartially(orderId: string) {
      const boardOf = async () => ((await (await context.get(establishment + "/production/board",
        { headers })).json()) as
        { data: { id: string; order_id: string; quantity: number; version: number; status: string }[] }).data;
      let item = (await boardOf()).find(row => row.order_id === orderId && row.quantity > 1);
      if (!item) throw new Error("Item de produção com quantidade para entrega parcial não encontrado.");
      for (const action of ["start", "ready"] as const) {
        if (item.status !== "waiting" && item.status !== "preparing") continue;
        const moved = await context.post(`${establishment}/production/items/${item.id}/${action}`,
          { headers: { ...headers, "If-Match": `"${item.version}"` }, data: {} });
        expect(moved.status(), await moved.text()).toBe(200);
        item = (await boardOf()).find(row => row.id === item!.id)!;
      }
      const response = await context.post(`${establishment}/production/items/${item.id}/deliver`,
        { headers: { ...headers, "If-Match": `"${item.version}"` }, data: { quantity: 1 } });
      expect(response.status(), await response.text()).toBe(200);
    },
    async cleanup(tableId: string, orderId: string) {
      const requests = ((await (await context.get(establishment + "/service-requests?status=all",
        { headers })).json()) as { data: { id: string; table_id: string; status: string }[] }).data;
      for (const request of requests)
        if (request.table_id === tableId && ["pending", "acknowledged"].includes(request.status))
          await context.post(`${establishment}/service-requests/${request.id}/resolve`, { headers });
      if (orderId) {
        const order = ((await (await context.get(`${establishment}/orders/${orderId}`,
          { headers })).json()) as { version: number });
        await context.post(`${establishment}/orders/${orderId}/cancel`,
          { headers: { ...headers, "If-Match": `"${order.version}"` }, data: { reason: "fim do teste fase G" } });
      }
    },
    dispose: () => context.dispose(),
  };
}

test("tablet phase G navigation, production tracking, calls and account", async ({ browser }) => {
  test.setTimeout(120_000);
  const staff = await staffApi();
  let orderId = "";
  let tableId = "";
  try {
    const dedicated = await staff.dedicatedTable();
    tableId = dedicated.tableId;
    const context = await browser.newContext({ baseURL, serviceWorkers: "block", viewport: { width: 390, height: 844 } });
    const page = await context.newPage();
    await page.clock.install();
    await page.goto("/tablet");
    await page.getByLabel("Código de pareamento").fill(dedicated.pairingCode);
    await page.getByRole("button", { name: "Vincular tablet" }).click();
    await page.getByLabel("Seu PIN").fill(pin);
    await page.getByLabel("Código da mesa").fill(dedicated.tableCode);
    await page.getByRole("button", { name: "Iniciar atendimento" }).click();
    await page.getByRole("button", { name: "Continuar sem CPF" }).click();
    await expect(page.getByText("Mesa G1", { exact: true })).toBeVisible();

    // Quatro destinos fixos, sem funções administrativas.
    for (const label of ["Cardápio", "Meus pedidos", "Chamar garçom", "Minha conta"])
      await expect(page.getByRole("button", { name: label, exact: true })).toBeVisible();
    await expect(page.getByRole("button", { name: /Trocar mesa|Encerrar atendimento|Liberar mesa/ })).toHaveCount(0);

    // Cardápio em retrato/paisagem e temas.
    for (const [width, height] of [[390, 844], [768, 1024], [1024, 768], [1440, 900]] as const) {
      await page.setViewportSize({ width, height });
      await page.screenshot({ path: resolve(evidence, `tablet-menu-${width}-light.png`), fullPage: true });
    }
    await page.setViewportSize({ width: 390, height: 844 });
    await page.getByRole("button", { name: "Usar tema escuro" }).click();
    await page.screenshot({ path: resolve(evidence, "tablet-menu-390-dark.png"), fullPage: true });
    await page.getByRole("button", { name: "Usar tema claro" }).click();

    // Pedido com 2 unidades para permitir entrega parcial pelo funcionário.
    await page.getByRole("button", { name: /Prato feito/ }).click();
    let dialog = page.getByRole("dialog");
    await dialog.getByRole("radio", { name: /Salada/ }).click();
    await dialog.getByRole("button", { name: "Aumentar quantidade" }).click();
    await page.screenshot({ path: resolve(evidence, "tablet-product-options-390.png"), fullPage: true });
    await dialog.getByRole("button", { name: "Adicionar ao pedido" }).click();
    await page.getByRole("button", { name: /Ver pedido · 2 itens/ }).click();
    await page.screenshot({ path: resolve(evidence, "tablet-cart-390.png"), fullPage: true });
    await page.getByRole("button", { name: "Revisar e enviar" }).click();
    await page.getByRole("dialog").getByRole("button", { name: "Confirmar envio" }).click();
    await expect(page.getByRole("heading", { name: "Pedido enviado!" })).toBeVisible({ timeout: 20_000 });
    await page.screenshot({ path: resolve(evidence, "tablet-confirmation-390.png"), fullPage: true });
    await expect(page.getByRole("button", { name: "Acompanhar meu pedido" })).toBeVisible();

    // Entrega parcial feita pelo funcionário; o tablet apenas reflete o servidor.
    orderId = await staff.orderId(dedicated.tableId);
    await staff.deliverPartially(orderId);
    await page.getByRole("button", { name: "Acompanhar meu pedido" }).click();
    await page.clock.fastForward(16_000);
    await expect(page.getByText(/Parcialmente entregue|Parte do pedido/).first()).toBeVisible({ timeout: 20_000 });
    await expect(page.getByRole("button", { name: /Entregar|Confirmar entrega/ })).toHaveCount(0);
    await page.screenshot({ path: resolve(evidence, "tablet-orders-partial-390.png"), fullPage: true });
    await page.setViewportSize({ width: 1024, height: 768 });
    await page.screenshot({ path: resolve(evidence, "tablet-orders-partial-1024.png"), fullPage: true });
    await page.setViewportSize({ width: 390, height: 844 });

    // Chamar garçom pela navegação fixa; estado real do chamado.
    await page.getByRole("navigation").getByRole("button", { name: "Chamar garçom", exact: true }).click();
    await page.locator("#tablet-content").getByRole("button", { name: "Chamar garçom", exact: true }).click();
    await expect(page.getByText("Chamado enviado")).toBeVisible();
    await page.screenshot({ path: resolve(evidence, "tablet-service-call-390.png"), fullPage: true });

    // Conta com totais oficiais do servidor e pedido de conta.
    await page.getByRole("button", { name: "Minha conta", exact: true }).click();
    await expect(page.getByText("Preparo")).toBeVisible();
    await page.getByRole("button", { name: "Pedir a conta" }).click();
    await expect(page.getByRole("button", { name: "Conta pedida" })).toBeDisabled();
    await page.screenshot({ path: resolve(evidence, "tablet-bill-390.png"), fullPage: true });
    await page.setViewportSize({ width: 1440, height: 900 });
    await page.screenshot({ path: resolve(evidence, "tablet-bill-1440.png"), fullPage: true });
    await page.setViewportSize({ width: 390, height: 844 });

    // Queda de conexão: aviso e recuperação sem perder o carrinho/conta visível.
    await context.setOffline(true);
    await page.getByRole("button", { name: "Cardápio", exact: true }).click();
    await expect(page.getByText("Sem conexão com o servidor")).toBeVisible({ timeout: 15_000 });
    await page.screenshot({ path: resolve(evidence, "tablet-disconnected-390.png"), fullPage: true });
    await context.setOffline(false);
    await page.getByRole("button", { name: "Meus pedidos", exact: true }).click();
    await expect(page.getByRole("heading", { name: "Meus pedidos" })).toBeVisible();
    await page.screenshot({ path: resolve(evidence, "tablet-orders-390-light.png"), fullPage: true });
    await page.getByRole("button", { name: "Usar tema escuro" }).click();
    await page.screenshot({ path: resolve(evidence, "tablet-orders-390-dark.png"), fullPage: true });
    await context.close();
  } finally {
    await staff.cleanup(tableId, orderId);
    await staff.dispose();
  }
});
