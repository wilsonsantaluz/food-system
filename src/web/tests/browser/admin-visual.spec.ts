import { expect, request as apiRequest, test } from "@playwright/test";
import { mkdirSync } from "node:fs";
import { resolve } from "node:path";

// Evidência visual do console administrativo contra a API real semeada por
// scripts/test-web-e2e.py. Cobre as telas e os modais exigidos na revisão da interface,
// nos dois monitores de referência e nos dois temas.
const login = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const password = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";
const apiBase = process.env.RHEMALICE_FOOD_E2E_API ?? "";
const establishment = process.env.RHEMALICE_FOOD_E2E_ESTABLISHMENT ?? "";
const salonProduct = process.env.RHEMALICE_FOOD_E2E_SALON_PRODUCT ?? "";
const evidence = resolve("../../build/evidence/admin-visual");
test.skip(!login, "Requer API local semeada (scripts/test-web-e2e.py).");
mkdirSync(evidence, { recursive: true });

const screens = [
  { key: "dashboard", path: "/admin", heading: /Olá,/ },
  { key: "produtos", path: "/admin/catalogo/produtos", heading: "Produtos" },
  { key: "ambientes", path: "/admin/salao/ambientes", heading: "Ambientes" },
  { key: "mesas", path: "/admin/salao/mesas", heading: "Mesas" },
  { key: "terminais", path: "/admin/salao/terminais", heading: "Terminais" },
  { key: "usuarios", path: "/admin/administracao/usuarios", heading: "Usuários" },
  { key: "clientes", path: "/admin/administracao/clientes", heading: "Clientes" },
  { key: "estoque", path: "/admin/estoque/visao-geral", heading: /Visão geral do estoque/ },
  { key: "saldos", path: "/admin/estoque/saldos", heading: /Saldos de estoque/ },
];

const viewports = [{ width: 1366, height: 768 }, { width: 1920, height: 1080 }];

async function signIn(page: import("@playwright/test").Page, path = "/admin") {
  // Abrir a URL direta sempre recria a sessão (o token fica apenas em memória).
  const nav = page.getByRole("navigation", { name: "Módulos administrativos" });
  const user = page.getByLabel("Usuário");
  await page.goto(path);
  await expect(user.or(nav)).toBeVisible({ timeout: 20_000 });
  if (await user.isVisible()) {
    await user.fill(login);
    await page.getByRole("textbox", { name: "Senha" }).fill(password);
    await page.getByRole("button", { name: "Entrar no sistema" }).click();
  }
  await expect(nav).toBeVisible({ timeout: 20_000 });
}

async function setTheme(page: import("@playwright/test").Page, theme: "light" | "dark") {
  // A sessão fica só em memória: alternar o tema é feito pela interface, sem recarregar.
  const current = await page.locator("html").getAttribute("data-theme");
  if (current !== theme) {
    await page.getByRole("button", { name: "Alternar tema" }).click();
    await expect(page.locator("html")).toHaveAttribute("data-theme", theme);
  }
  await expect(page.getByRole("navigation", { name: "Módulos administrativos" }))
    .toBeVisible({ timeout: 20_000 });
}

type ApiHeaders = { Authorization: string };
type Row = { id: string; [field: string]: unknown };

async function openOrder(context: import("@playwright/test").APIRequestContext,
  headers: ApiHeaders, tableId: string) {
  const order = await context.post(establishment + "/orders",
    { headers, data: { channel: "salon", table_id: tableId } });
  expect(order.status(), await order.text()).toBe(201);
  const id = ((await order.json()) as Row).id;
  const item = await context.post(`${establishment}/orders/${id}/items`,
    { headers, data: { product_id: salonProduct, quantity: 2 } });
  expect(item.status(), await item.text()).toBe(201);
  expect((await context.post(`${establishment}/orders/${id}/send`, { headers })).status()).toBe(200);
  return id;
}

/** Leva a produção da comanda até "pronto" para o mapa exibir itens prontos. */
async function markProductionReady(context: import("@playwright/test").APIRequestContext,
  headers: ApiHeaders, orderId: string) {
  const boardOf = async () => ((await (await context.get(`${establishment}/production/board`,
    { headers })).json()) as { data: { id: string; order_id: string; version: number; status: string }[] }).data;
  for (const item of (await boardOf()).filter(row => row.order_id === orderId)) {
    for (const action of ["start", "ready"] as const) {
      const current = (await boardOf()).find(row => row.id === item.id);
      if (!current || current.status === "ready" || current.status === "delivered") continue;
      const moved = await context.post(`${establishment}/production/items/${item.id}/${action}`,
        { headers: { ...headers, "If-Match": `"${current.version}"` }, data: {} });
      expect(moved.status(), await moved.text()).toBe(200);
    }
  }
}

/**
 * Fixtures isoladas do mapa: um ambiente próprio (Varanda) com capacidades 2/4/6/8, duas mesas
 * ocupadas, uma com itens prontos e outra com chamado e conta pedida pelo tablet. Não toca nas
 * mesas usadas pelos roteiros do PDV e do tablet.
 */
let mapFixtures: Promise<void> | null = null;
function ensureMapFixtures(): Promise<void> {
  return mapFixtures ??= (async () => {
    if (!apiBase || !establishment || !salonProduct) return;
    const context = await apiRequest.newContext({ baseURL: apiBase });
    // Idempotente: uma nova tentativa do teste reaproveita o que a anterior já criou.
    try {
      const session = await context.post("/v1/sessions", { data: { login, password } });
      expect(session.status()).toBe(201);
      const headers: ApiHeaders = {
        Authorization: "Bearer " + ((await session.json()) as { token: string }).token,
      };
      const rows = async (route: string): Promise<Row[]> => {
        const response = await context.get(`${establishment}/${route}?page=1&pageSize=100&active=true`, { headers });
        expect(response.status(), await response.text()).toBe(200);
        return ((await response.json()) as { data: Row[] }).data;
      };
      const existingRoom = (await rows("rooms")).find(row => row.name === "Varanda");
      const room = existingRoom ?? await (async () => {
        const created = await context.post(establishment + "/rooms",
          { headers, data: { name: "Varanda" } });
        expect(created.status(), await created.text()).toBe(201);
        return (await created.json()) as Row;
      })();
      const capacities = [["V1", 2], ["V2", 4], ["V3", 6], ["V4", 8]] as const;
      const existingTables = await rows("tables");
      const tables: Row[] = [];
      for (const [identification, capacity] of capacities) {
        const existing = existingTables.find(row => row.identification === identification);
        if (existing) { tables.push(existing); continue; }
        const created = await context.post(establishment + "/tables",
          { headers, data: { room_id: room.id, identification, capacity, position: tables.length + 1 } });
        expect(created.status(), await created.text()).toBe(201);
        tables.push((await created.json()) as Row);
      }
      const active = async (tableId: string): Promise<string | null> => {
        const response = await context.get(
          `${establishment}/orders?status=active&limit=500`, { headers });
        expect(response.status(), await response.text()).toBe(200);
        const data = ((await response.json()) as { data: { id: string; table_id: string | null }[] }).data;
        return data.find(row => row.table_id === tableId)?.id ?? null;
      };
      const orderReady = await active(tables[0].id) ?? await openOrder(context, headers, tables[0].id);
      await markProductionReady(context, headers, orderReady);
      for (const table of [tables[1], tables[3]]) {
        if (!await active(table.id)) await openOrder(context, headers, table.id);
      }
      // Chamado de garçom e conta pedida vêm do tablet da própria mesa (fluxo real).
      const existingTerminal = (await rows("table-terminals"))
        .find(row => row.name === "Tablet Varanda");
      const terminal = existingTerminal ?? await (async () => {
        const created = await context.post(establishment + "/table-terminals",
          { headers, data: { name: "Tablet Varanda", table_id: tables[3].id } });
        expect(created.status(), await created.text()).toBe(201);
        return (await created.json()) as Row;
      })();
      const terminalId = terminal.id;
      const pairing = (await (await context.post(
        `${establishment}/table-terminals/${terminalId}/pairing-code`, { headers })).json()) as { code_display: string };
      const tableCode = (await (await context.post(
        `${establishment}/tables/${tables[3].id}/access-code`, { headers })).json()) as { code_display: string };
      const tablet = await apiRequest.newContext({ baseURL: apiBase,
        extraHTTPHeaders: { "X-RhemAlice-Terminal": "1" } });
      try {
        const paired = await tablet.post("/v1/tablet/pairing", { data: { code: pairing.code_display } });
        expect(paired.status(), await paired.text()).toBe(201);
        const started = await tablet.post("/v1/tablet/session", { data: {
          pin: process.env.RHEMALICE_FOOD_E2E_SESSION_PIN ?? "246810",
          table_code: tableCode.code_display } });
        // 201 na abertura; 200 quando a sessão do garçom na mesma mesa já existe.
        expect([200, 201], await started.text()).toContain(started.status());
        // A sessão retorna o atendimento (comanda) da mesa; os chamados usam esse identificador.
        const attendanceId = ((await started.json()) as { session: { attendance_id: string } })
          .session.attendance_id;
        expect(attendanceId).toBeTruthy();
        for (const kind of ["bill", "waiter"]) {
          const request = await tablet.post("/v1/tablet/service-requests",
            { data: { kind, attendance_id: attendanceId } });
          // 201 na abertura; 200 quando o chamado pendente do mesmo tipo já existe.
          expect([200, 201], await request.text()).toContain(request.status());
        }
      } finally {
        await tablet.dispose();
      }
    } finally {
      await context.dispose();
    }
  })();
}

for (const viewport of viewports) {
  test(`console administrativo ${viewport.width}x${viewport.height}`, async ({ page }) => {
    test.setTimeout(240_000);
    const errors: string[] = [];
    page.on("pageerror", error => errors.push(error.message));
    await page.setViewportSize(viewport);
    await ensureMapFixtures();
    await signIn(page);

    for (const theme of ["light", "dark"] as const) {
      await setTheme(page, theme);
      for (const screen of screens) {
        await signIn(page, screen.path);
        await expect(page.getByRole("heading", { name: screen.heading }).first())
          .toBeVisible({ timeout: 20_000 });
        // Espera o carregamento terminar: sem esqueletos e sem UUID cru em coluna de referência.
        await expect(page.locator(".MuiSkeleton-root")).toHaveCount(0, { timeout: 20_000 });
        if (screen.key === "dashboard") {
          // Entrada dos cartões e dos gráficos termina em menos de 1,4 s: a captura registra o
          // estado final, não um quadro intermediário da animação.
          await page.waitForTimeout(1400);
        }
        if (screen.key !== "dashboard") {
          await expect(page.locator(".MuiDataGrid-root").first()).not.toContainText(
            /[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}/i, { timeout: 20_000 });
        }
        if (screen.key !== "dashboard") {
          await expect(page.locator(".MuiDataGrid-root").first()).toBeVisible({ timeout: 20_000 });
        }
        // A tela usa a área útil: sem rolagem horizontal e consulta ocupando o conteúdo.
        expect(await page.evaluate(() =>
          document.documentElement.scrollWidth <= window.innerWidth + 1)).toBe(true);
        const grid = page.locator(".MuiDataGrid-root").first();
        if (await grid.count()) {
          const box = await grid.boundingBox();
          expect(box?.width ?? 0).toBeGreaterThan(viewport.width * (viewport.width > 1500 ? 0.72 : 0.6));
        }
        await page.screenshot({ path: resolve(evidence,
          `${screen.key}-${viewport.width}-${theme}.png`) });
      }

      // Mapa de mesas: indicadores compactos, ambientes em abas, mesa vetorial e detalhamento.
      await signIn(page, "/admin/salao/mapa");
      await expect(page.getByRole("heading", { name: "Mapa de mesas" })).toBeVisible();
      await expect(page.getByRole("button", { name: /^Mesa M0/ }).first()).toBeVisible({ timeout: 20_000 });
      await expect(page.getByRole("tab", { name: /^Varanda/ })).toBeVisible();
      await page.getByRole("tab", { name: /^Varanda/ }).click();
      // Espera a animação do indicador das abas antes de capturar.
      await page.waitForTimeout(300);
      // Cadeiras desenhadas acompanham a capacidade cadastrada (V2 = 4, V4 = 8 lugares).
      await expect(page.getByRole("button", { name: /^Mesa V2:/ })).toBeVisible();
      await expect(page.locator('[aria-label^="Mesa V2"] .salon-chair')).toHaveCount(4);
      await expect(page.locator('[aria-label^="Mesa V4"] .salon-chair')).toHaveCount(8);
      expect(await page.evaluate(() =>
        document.documentElement.scrollWidth <= window.innerWidth + 1)).toBe(true);
      await page.screenshot({ path: resolve(evidence,
        `mapa-mesas-ambiente-${viewport.width}-${theme}.png`) });
      await page.getByRole("tab", { name: /^Todos/ }).click();
      await expect(page.getByRole("tab", { name: /^Salão principal/ })).toBeVisible();
      await page.waitForTimeout(300);
      await page.screenshot({ path: resolve(evidence,
        `mapa-mesas-${viewport.width}-${theme}.png`) });

      // Indicador filtra o mapa; o evento não substitui a ocupação da mesa.
      await page.getByRole("button", { name: /^Chamados de garçom:/ }).click();
      await expect(page.getByRole("button", { name: /^Mesa V4:/ })).toBeVisible();
      await expect(page.getByRole("button", { name: /^Mesa V2:/ })).toHaveCount(0);
      await page.getByRole("button", { name: /^Chamados de garçom:/ }).click();

      await page.getByRole("button", { name: /^Mesa V4:/ }).click();
      await expect(page.getByRole("heading", { name: "Mesa V4" })).toBeVisible();
      await expect(page.getByText("Consumo da mesa")).toBeVisible();
      // O consumo vem da comanda detalhada, não da listagem resumida do quadro.
      await expect(page.getByText(/^\d+×$/).first()).toBeVisible({ timeout: 10_000 });
      // Espera o painel lateral terminar de deslizar antes da captura.
      await page.waitForTimeout(350);
      await page.screenshot({ path: resolve(evidence,
        `mapa-mesas-detalhe-${viewport.width}-${theme}.png`) });
      await page.getByRole("button", { name: "Fechar detalhes" }).click();

      // Modo monitoramento: sem o menu administrativo, com indicadores e controle de densidade.
      await page.getByRole("button", { name: /Modo monitoramento/ }).click();
      await expect(page.getByRole("button", { name: "Sair" })).toBeVisible();
      // O modo monitoramento cobre todo o viewport, inclusive o menu administrativo.
      const monitorPane = page.getByRole("dialog", { name: "Modo monitoramento do salão" });
      await expect(monitorPane).toBeVisible();
      const monitorBox = await monitorPane.boundingBox();
      expect(monitorBox).toMatchObject({ x: 0, y: 0, width: viewport.width, height: viewport.height });
      await page.screenshot({ path: resolve(evidence,
        `mapa-mesas-monitor-${viewport.width}-${theme}.png`) });
      await page.getByRole("button", { name: "Sair" }).click();

      // Modal simples: novo terminal (440–520 px), sem campo de mesa.
      await signIn(page, "/admin/salao/terminais");
      await page.getByRole("button", { name: /Novo terminal/ }).click();
      const terminalDialog = page.getByRole("dialog");
      await expect(terminalDialog.getByRole("heading", { name: "Novo terminal" })).toBeVisible();
      const terminalBox = await terminalDialog.boundingBox();
      expect(terminalBox?.width ?? 0).toBeLessThanOrEqual(560);
      expect(await terminalDialog.getByLabel(/^Mesa/).count()).toBe(0);
      await page.screenshot({ path: resolve(evidence,
        `modal-simples-${viewport.width}-${theme}.png`) });
      await terminalDialog.getByRole("button", { name: "Cancelar" }).click();

      // Modal complexo: cliente com sete campos (700 px).
      await signIn(page, "/admin/administracao/clientes");
      await page.getByRole("button", { name: /Novo cliente/ }).click();
      const customerDialog = page.getByRole("dialog");
      await expect(customerDialog.getByRole("heading", { name: "Novo cliente" })).toBeVisible();
      const customerBox = await customerDialog.boundingBox();
      expect(customerBox?.width ?? 0).toBeGreaterThanOrEqual(680);
      expect(customerBox?.width ?? 0).toBeLessThanOrEqual(720);
      await page.screenshot({ path: resolve(evidence,
        `modal-complexo-${viewport.width}-${theme}.png`) });
      await customerDialog.getByRole("button", { name: "Cancelar" }).click();

      // Menu lateral recolhido mantém os destinos de negócio acessíveis.
      await signIn(page, "/admin");
      await page.getByRole("button", { name: "Alternar largura do menu" }).click();
      await page.waitForTimeout(250);
      await page.screenshot({ path: resolve(evidence,
        `dashboard-recolhido-${viewport.width}-${theme}.png`) });
      await page.getByRole("button", { name: "Alternar largura do menu" }).click();
    }

    expect(errors).toEqual([]);
  });
}
