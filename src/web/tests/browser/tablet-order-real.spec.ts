import { expect, request as apiRequest, test } from "@playwright/test";
import type { Page } from "@playwright/test";
import { resolve } from "node:path";

// Fase 9.4 contra a API real (scripts/test-web-e2e.py): personalização, carrinho que sobrevive à
// navegação, revisão e envio; o pedido aparece na comanda do Desktop (mesma API) e na produção.
// Capturas do cardápio, detalhe, carrinho e confirmação nos temas claro e escuro.
// Fase 9.5: consumo, conta oficial, chamados (vistos pelo funcionário) e volta às boas-vindas quando a
// comanda é paga.
const api = process.env.RHEMALICE_FOOD_E2E_API ?? "";
const terminalPath = process.env.RHEMALICE_FOOD_E2E_ORDER_TERMINAL ?? "";
const tableId = process.env.RHEMALICE_FOOD_E2E_ORDER_TABLE ?? "";
const tableCode = process.env.RHEMALICE_FOOD_E2E_ORDER_TABLE_CODE ?? "";
const pin = process.env.RHEMALICE_FOOD_E2E_SESSION_PIN ?? "";
const establishment = process.env.RHEMALICE_FOOD_E2E_ESTABLISHMENT ?? "";
const login = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const password = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";
const baseURL = "http://127.0.0.1:4173";
const evidence = resolve("../../build/evidence");

test.skip(!api || !terminalPath || !tableId || !pin || !tableCode, "Requer API local semeada (scripts/test-web-e2e.py).");

type OrderItem = { kind: string; description: string; quantity: number; total_cents: number; status: string;
  origin: string; note: string | null };

async function staffApi() {
  const context = await apiRequest.newContext({ baseURL: api });
  const session = await context.post("/v1/sessions", { data: { login, password } });
  expect(session.status()).toBe(201);
  const headers = { Authorization: "Bearer " + ((await session.json()) as { token: string }).token };
  return {
    async code(): Promise<string> {
      const response = await context.post(terminalPath + "/pairing-code", { headers });
      expect(response.status()).toBe(201);
      return ((await response.json()) as { code_display: string }).code_display;
    },
    async orderForTable(): Promise<string> {
      const response = await context.get(establishment + "/orders", { headers });
      expect(response.status()).toBe(200);
      const body = (await response.json()) as { data: { id: string; table_id: string | null; status: string }[] };
      const order = body.data.find(row => row.table_id === tableId && row.status !== "paid" && row.status !== "cancelled");
      if (!order) throw new Error("Atendimento da mesa não encontrado após iniciar.");
      return order.id;
    },
    async order(id: string): Promise<{ number: number; subtotal_cents: number; items: OrderItem[] }> {
      return (await (await context.get(`${establishment}/orders/${id}`, { headers })).json()) as
        { number: number; subtotal_cents: number; items: OrderItem[] };
    },
    async jobs(id: string): Promise<{ sector_name: string; content: string }[]> {
      const body = (await (await context.get(`${establishment}/print-jobs?order_id=${id}`, { headers })).json()) as
        { data: { sector_name: string; content: string }[] };
      return body.data;
    },
    async requests(): Promise<{ id: string; kind: string; status: string }[]> {
      const body = (await (await context.get(`${establishment}/service-requests`, { headers })).json()) as
        { data: { id: string; kind: string; status: string }[] };
      return body.data;
    },
    async acknowledge(id: string) {
      expect((await context.post(`${establishment}/service-requests/${id}/acknowledge`, { headers })).status()).toBe(200);
    },
    /** Funcionário fecha a comanda e recebe o saldo em dinheiro (caixa aberto na hora). */
    async closeAndPay(id: string) {
      const order = (await (await context.get(`${establishment}/orders/${id}`, { headers })).json()) as { version: number };
      const closed = await context.post(`${establishment}/orders/${id}/close`,
        { headers: { ...headers, "If-Match": `"${order.version}"` }, data: {} });
      expect(closed.status()).toBe(200);
      const balance = ((await closed.json()) as { balance_cents: number }).balance_cents;
      expect((await context.post(`${establishment}/cash-sessions`, { headers, data: { opening_cents: 0 } })).status()).toBe(201);
      const company = ((await (await context.get(establishment, { headers })).json()) as { company_id: string }).company_id;
      const methods = ((await (await context.get(`/v1/companies/${company}/payment-methods?page_size=100`, { headers }))
        .json()) as { data: { id: string; code: string }[] }).data;
      const cash = methods.find(method => method.code === "DIN")!;
      const paid = await context.post(`${establishment}/orders/${id}/payments`, { headers,
        data: { payment_method_id: cash.id, amount_cents: balance, idempotency_key: "e2e-pay-" + id } });
      expect(paid.status()).toBe(200);
      return balance;
    },
    dispose: () => context.dispose(),
  };
}

async function shot(page: Page, name: string) {
  await page.screenshot({ path: resolve(evidence, name), animations: "disabled" });
}

async function toggleTheme(page: Page, to: "dark" | "light") {
  await page.getByRole("button", { name: to === "dark" ? "Usar tema escuro" : "Usar tema claro" }).click();
}

test("consumer customizes, reviews and sends the cart to the same order used by the Desktop", async ({ browser }) => {
  test.setTimeout(120_000);
  const staff = await staffApi();
  try {
    const context = await browser.newContext({ baseURL, serviceWorkers: "block", viewport: { width: 1280, height: 800 } });
    const page = await context.newPage();
    // Relógio controlado: as consultas periódicas (15 s) são adiantadas no teste.
    await page.clock.install();
    await page.goto("/tablet");
    await page.getByLabel("Código de pareamento").fill(await staff.code());
    await page.getByRole("button", { name: "Vincular tablet" }).click();
    // Fase 9.7: o garçom inicia a mesa; a comanda é aberta nesse momento.
    await expect(page.getByRole("heading", { name: "Iniciar atendimento" })).toBeVisible();
    await page.getByLabel("Seu PIN").fill(pin);
    await page.getByLabel("Código da mesa").fill(tableCode);
    await page.getByRole("button", { name: "Iniciar atendimento" }).click();
    await expect(page.getByRole("heading", { name: "Identificação opcional" })).toBeVisible();
    await page.getByRole("button", { name: "Continuar sem CPF" }).click();
    await expect(page.getByText("Mesa M02", { exact: true })).toBeVisible();

    const orderId = await staff.orderForTable();
    await expect(page.getByRole("heading", { name: "Pratos" })).toBeVisible();
    let dialog = page.getByRole("dialog");
    await shot(page, "tablet-order-menu-light.png");

    // Pergunta obrigatória, adicional pago, quantidade e observação; total calculado na tela.
    await page.getByRole("button", { name: /Prato feito/ }).click();
    dialog = page.getByRole("dialog");
    const add = dialog.getByRole("button", { name: "Adicionar ao pedido" });
    await expect(dialog.getByText("Escolha uma opção")).toBeVisible();
    await expect(add).toBeDisabled();
    await dialog.getByRole("radio", { name: /Salada/ }).click();
    await dialog.getByRole("checkbox", { name: /Bacon/ }).click();
    await dialog.getByRole("button", { name: "Aumentar quantidade" }).click();
    await dialog.getByLabel("Observação (opcional)").fill("sem cebola");
    await expect(dialog.getByText(/Total R\$\s75,80/)).toBeVisible();   // (32,90 + 5,00) × 2
    await expect(add).toBeEnabled();
    await shot(page, "tablet-order-detail-light.png");
    await add.click();
    await expect(page.getByRole("button", { name: /Ver pedido · 2 itens/ })).toBeVisible();

    // Mesmo produto com outra personalização: outra linha (escolhida no tema escuro).
    await toggleTheme(page, "dark");
    await shot(page, "tablet-order-menu-dark.png");
    await page.getByRole("button", { name: /Prato feito/ }).click();
    dialog = page.getByRole("dialog");
    await dialog.getByRole("radio", { name: /Arroz e feijão/ }).click();
    await dialog.getByRole("checkbox", { name: /Ovo frito/ }).click();
    await expect(dialog.getByText(/Total R\$\s35,90/)).toBeVisible();
    await shot(page, "tablet-order-detail-dark.png");
    await dialog.getByRole("button", { name: "Adicionar ao pedido" }).click();
    await page.getByRole("button", { name: /Suco de laranja/ }).click();
    await page.getByRole("dialog").getByRole("button", { name: "Adicionar ao pedido" }).click();
    await expect(page.getByRole("button", { name: /Ver pedido · 4 itens/ })).toBeVisible();

    // O carrinho continua disponível ao navegar entre as telas do atendimento.
    await page.getByRole("button", { name: "Minha conta" }).click();
    await page.getByRole("button", { name: "Seu pedido, 4 itens" }).click();
    await expect(page).toHaveURL(/\/tablet\/cart$/);
    await expect(page.getByText("Salada · Bacon (+ R$ 5,00)")).toBeVisible();
    await expect(page.getByText("Obs.: sem cebola")).toBeVisible();
    await expect(page.getByText(/R\$\s120,70/).first()).toBeVisible();   // 75,80 + 35,90 + 9,00
    await shot(page, "tablet-order-cart-dark.png");
    await page.getByRole("button", { name: "Revisar e enviar" }).click();
    await expect(page.getByRole("dialog").getByText("Confirme o seu pedido")).toBeVisible();
    await shot(page, "tablet-order-review-dark.png");
    await page.getByRole("dialog").getByRole("button", { name: "Voltar" }).click();

    await toggleTheme(page, "light");
    // Edição de item ainda não enviado: suco passa a 2 unidades pelo controle da linha.
    await page.getByRole("button", { name: "Aumentar quantidade de suco de laranja" }).click();
    await expect(page.getByText(/R\$\s129,70/).first()).toBeVisible();
    await shot(page, "tablet-order-cart-light.png");
    await page.setViewportSize({ width: 800, height: 1280 });
    await shot(page, "tablet-order-cart-portrait.png");
    await page.setViewportSize({ width: 1280, height: 800 });
    await page.getByRole("button", { name: "Revisar e enviar" }).click();
    dialog = page.getByRole("dialog");
    await shot(page, "tablet-order-review-light.png");
    // Duplo toque: o botão trava durante o envio e a chave é a mesma.
    const confirm = dialog.getByRole("button", { name: "Confirmar envio" });
    await confirm.dblclick();
    await expect(page.getByRole("heading", { name: "Pedido enviado!" })).toBeVisible({ timeout: 20_000 });
    await shot(page, "tablet-order-sent-light.png");
    await toggleTheme(page, "dark");
    await shot(page, "tablet-order-sent-dark.png");
    // Carrinho esvaziado só depois da confirmação do servidor.
    await expect(page.getByRole("button", { name: "Seu pedido", exact: true })).toBeVisible();

    // A mesma comanda do Desktop: itens do tablet enviados à produção, sem duplicar.
    const order = await staff.order(orderId);
    const main = order.items.filter(item => item.kind === "product");
    expect(main.map(item => [item.description, item.quantity, item.origin, item.status])).toEqual([
      ["Prato feito", 2, "tablet", "sent"], ["Prato feito", 1, "tablet", "sent"], ["Suco de laranja", 2, "tablet", "sent"]]);
    expect(main[0].note).toBe("sem cebola");
    expect(order.subtotal_cents).toBe(12970);
    const jobs = await staff.jobs(orderId);
    expect(jobs.map(job => job.sector_name).sort()).toEqual(["Cozinha", "Produção"]);
    expect(jobs[0].content).toContain("(tablet)");

    // Fase 9.5: consumo da mesa (do tablet e do atendente) com a situação na cozinha.
    await page.getByRole("button", { name: "Meus pedidos" }).click();
    await expect(page.getByRole("heading", { name: "Meus pedidos" })).toBeVisible();
    await expect(page.getByText(/Pronto|Em preparo|Aguardando preparo/).first()).toBeVisible();
    await expect(page.getByText("Salada · Bacon")).toBeVisible();
    await shot(page, "tablet-attendance-orders-dark.png");
    await toggleTheme(page, "light");
    await shot(page, "tablet-attendance-orders-light.png");

    // Conta com os totais oficiais e pedido da conta.
    const official = await staff.order(orderId) as unknown as { total_cents: number };
    const money = (cents: number) => new RegExp("R\\$\\s" + (cents / 100).toFixed(2).replace(".", ","));
    await page.getByRole("button", { name: "Minha conta" }).click();
    await expect(page.getByText(money(official.total_cents)).first()).toBeVisible();
    await page.getByRole("button", { name: "Pedir a conta" }).click();
    await page.clock.fastForward(16_000);
    await expect(page.getByRole("button", { name: "Conta pedida" })).toBeDisabled();
    await expect(page.getByText("Aguardando o garçom...")).toBeVisible();
    await shot(page, "tablet-attendance-bill-light.png");

    // Chamar o atendente pelo cabeçalho; o funcionário vê os dois chamados e confirma o do garçom.
    await page.getByRole("button", { name: "Atendimento, chamado em andamento" }).click();
    let panel = page.getByRole("dialog");
    await panel.getByRole("button", { name: "Chamar garçom", exact: true }).click();
    await expect(panel.getByText("Chamado enviado")).toBeVisible();
    await shot(page, "tablet-attendance-service-light.png");
    await panel.getByRole("button", { name: "Fechar" }).click();
    const calls = await staff.requests();
    expect(calls.map(call => call.kind)).toEqual(["bill", "waiter"]);
    await staff.acknowledge(calls.find(call => call.kind === "waiter")!.id);
    await page.clock.fastForward(16_000);
    await page.getByRole("button", { name: "Atendimento, chamado em andamento" }).click();
    panel = page.getByRole("dialog");
    await expect(panel.getByText("O garçom já viu e está a caminho.")).toBeVisible();
    await panel.getByRole("button", { name: "Fechar" }).click();
    await toggleTheme(page, "dark");
    await shot(page, "tablet-attendance-bill-dark.png");

    // Comanda paga no caixa: a sessão termina e o tablet volta a exigir o início do garçom.
    // O consumidor não mantém acesso ao cardápio nem à conta encerrada.
    await staff.closeAndPay(orderId);
    await page.clock.fastForward(16_000);
    await expect(page).toHaveURL(/\/tablet\/start$/, { timeout: 15_000 });
    await expect(page.getByRole("heading", { name: "Iniciar atendimento" })).toBeVisible();
    await expect(page.getByLabel("Seu PIN")).toBeVisible();
    await expect(page.getByRole("button", { name: "Minha conta" })).toHaveCount(0);
    await shot(page, "tablet-attendance-ended-start-dark.png");
    await context.close();
  } finally {
    await staff.dispose();
  }
});
