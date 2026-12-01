import { expect, request as apiRequest, test } from "@playwright/test";
import { resolve } from "node:path";

// Pareamento real (Fase 9.2): API Horse com banco descartável (scripts/test-web-e2e.py), React de
// produção no vite preview e o proxy do Vite repassando /v1/tablet/ com o cookie HttpOnly.
const api = process.env.RHEMALICE_FOOD_E2E_API ?? "";
const terminalPath = process.env.RHEMALICE_FOOD_E2E_TERMINAL ?? "";
const login = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const password = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";
const baseURL = "http://127.0.0.1:4173";
const evidence = resolve("../../build/evidence");

test.skip(!api || !terminalPath, "Requer API local semeada (scripts/test-web-e2e.py).");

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
  const staff = await admin();
  try {
    const first = await browser.newContext({ baseURL, serviceWorkers: "block", viewport: { width: 1280, height: 800 } });
    let page = await first.newPage();
    await page.goto("/tablet");
    await expect(page).toHaveURL(/\/tablet\/pair$/);
    await page.getByLabel("Código de pareamento").fill(await staff.code());
    await page.getByRole("button", { name: "Vincular tablet" }).click();
    await expect(page).toHaveURL(/\/tablet\/menu$/);
    await expect(page.getByText("Mesa M01")).toBeVisible();
    await expect(page.getByText("Unidade Centro")).toBeVisible();
    expect(await staff.status()).toBe("paired");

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
    await expect(page.getByText("Mesa M01")).toBeVisible();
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
