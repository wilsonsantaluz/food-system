import { expect, request as apiRequest, test } from "@playwright/test";
import { resolve } from "node:path";

// Pareamento real (Fase 9.2) e cardápio digital (9.3): API Horse com banco descartável (scripts/test-web-e2e.py), React de
// produção no vite preview e o proxy do Vite repassando /v1/tablet/ com o cookie HttpOnly.
const api = process.env.RHEMALICE_FOOD_E2E_API ?? "";
const terminalPath = process.env.RHEMALICE_FOOD_E2E_TERMINAL ?? "";
const terminalTable = process.env.RHEMALICE_FOOD_E2E_TERMINAL_TABLE ?? "";
const pin = process.env.RHEMALICE_FOOD_E2E_SESSION_PIN ?? "";
const login = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const password = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";
const baseURL = "http://127.0.0.1:4173";
const evidence = resolve("../../build/evidence");

test.skip(!api || !terminalPath || !pin || !terminalTable, "Requer API local semeada (scripts/test-web-e2e.py).");

async function admin() {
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
    async revoke() {
      expect((await context.post(terminalPath + "/revoke", { headers })).status()).toBe(200);
    },
    async status(): Promise<string> {
      return ((await (await context.get(terminalPath, { headers })).json()) as { status: string }).status;
    },
    dispose: () => context.dispose(),
  };
}

test("real pairing through the Vite proxy persists across browser restarts and ends on revocation", async ({ browser }) => {
  // Dois contextos, capturas e polling do atendimento (Fase 9.7) numa API real: o limite padrão de
  // 30 s não cobre a sequência inteira nesta máquina.
  test.setTimeout(60_000);
  const staff = await admin();
  try {
    const first = await browser.newContext({ baseURL, serviceWorkers: "block", viewport: { width: 1280, height: 800 } });
    let page = await first.newPage();
    await page.goto("/tablet");
    await expect(page).toHaveURL(/\/tablet\/pair$/);
    await page.getByLabel("Código de pareamento").fill(await staff.code());
    await page.getByRole("button", { name: "Vincular tablet" }).click();
    // Fase 9.7: o garçom inicia o atendimento; Fase 9.9: CPF é opcional.
    await expect(page.getByRole("heading", { name: "Iniciar atendimento" })).toBeVisible();
    await page.getByLabel("Seu PIN").fill(pin);
    await page.getByLabel("Código da mesa").fill(terminalTable);
    await page.getByRole("button", { name: "Iniciar atendimento" }).click();
    await page.getByRole("button", { name: "Continuar sem CPF" }).click();
    await expect(page).toHaveURL(/\/tablet\/menu$/);
    await expect(page.getByText("Mesa M01", { exact: true })).toBeVisible();
    await expect(page.getByText("Unidade Centro")).toBeVisible();
    expect(await staff.status()).toBe("paired");

    // Fase 9.3: cardápio real do salão da filial, pela credencial do terminal.
    await expect(page.getByRole("heading", { name: "Pratos" })).toBeVisible();
    await expect(page.getByText("Prato feito")).toBeVisible();
    await expect(page.getByText("R$ 32,90")).toBeVisible();
    await expect(page.getByRole("button", { name: /Água mineral, indisponível/ })).toBeVisible();
    const photo = page.locator('img[src^="/v1/tablet/product-images/"]');
    await expect(photo).toHaveCount(1);
    await expect.poll(() => photo.evaluate(img => (img as HTMLImageElement).naturalWidth)).toBe(40);
    await page.screenshot({ path: resolve(evidence, "tablet-menu-light.png"), animations: "disabled" });
    await page.getByLabel("Buscar no cardápio").fill("agua");
    await expect(page.getByText("Prato feito")).toBeHidden();
    await expect(page.getByText("Água mineral")).toBeVisible();
    await page.getByLabel("Buscar no cardápio").fill("");
    await page.getByRole("tab", { name: "Bebidas" }).click();
    await expect(page.getByText("Prato feito")).toBeHidden();
    await page.getByRole("button", { name: "Usar tema escuro" }).click();
    await page.getByRole("button", { name: /Suco de laranja/ }).click();
    const dialog = page.getByRole("dialog");
    await expect(dialog.getByText("Gelo?")).toBeVisible();
    await expect(dialog.getByText("Com gelo")).toBeVisible();
    await page.screenshot({ path: resolve(evidence, "tablet-menu-dark-detail.png"), animations: "disabled" });
    await dialog.getByRole("button", { name: "Fechar" }).click();
    await page.getByRole("button", { name: "Usar tema claro" }).click();

    // Credencial só no cookie HttpOnly, restrito às rotas do tablet e persistente.
    const cookie = (await first.cookies()).find(c => c.name === "rf_terminal");
    expect(cookie).toMatchObject({ httpOnly: true, sameSite: "Strict", path: "/v1/tablet" });
    expect(cookie!.expires * 1000).toBeGreaterThan(Date.now() + 300 * 24 * 3600 * 1000);
    expect(await page.evaluate(() => document.cookie)).not.toContain("rf_terminal");
    expect(await page.evaluate(() => JSON.stringify({ ...localStorage }) + JSON.stringify({ ...sessionStorage })))
      .not.toMatch(/[0-9a-f]{64}/);
    const saved = await first.storageState();
    await first.close();

    // "Fechar e reabrir o navegador": novo contexto só com os cookies persistentes.
    const reopened = await browser.newContext({ baseURL, serviceWorkers: "block", storageState: saved,
      viewport: { width: 1280, height: 800 } });
    page = await reopened.newPage();
    await page.clock.install();
    await page.goto("/tablet");
    await expect(page).toHaveURL(/\/tablet\/menu$/);
    await expect(page.getByText("Mesa M01", { exact: true })).toBeVisible();
    await page.screenshot({ path: resolve(evidence, "tablet-real-paired.png"), animations: "disabled" });

    // O proxy repassa a escrita do tablet, mas a API recusa sem o cabeçalho anti-CSRF.
    const forged = await reopened.request.post("/v1/tablet/pairing", { data: { code: "ABCDEFGH" } });
    expect(forged.status()).toBe(403);
    expect(((await forged.json()) as { error: string }).error).toBe("csrf_check_failed");
    // O administrativo continua só leitura no proxy.
    expect((await reopened.request.post(terminalPath + "/revoke")).status()).toBe(405);

    // Revogação no administrativo: o tablet volta ao pareamento na próxima verificação.
    await staff.revoke();
    await page.clock.fastForward(61_000);
    await expect(page).toHaveURL(/\/tablet\/pair$/, { timeout: 15_000 });
    expect((await reopened.cookies()).find(c => c.name === "rf_terminal")).toBeUndefined();
    await reopened.close();
  } finally {
    await staff.dispose();
  }
});
