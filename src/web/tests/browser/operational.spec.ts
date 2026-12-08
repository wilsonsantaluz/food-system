import { expect, test } from "@playwright/test";
import { resolve } from "node:path";

// Executado por scripts/test-web-e2e.py, que inicia a API Indy real com dados sintéticos.
const login = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const password = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";
const evidence = resolve("../../build/evidence");

test.skip(!login, "Requer API local semeada (scripts/test-web-e2e.py).");

for (const viewport of [{ width: 1440, height: 900 }, { width: 768, height: 1024 }, { width: 390, height: 844 }]) {
  test(`operational menu and tables ${viewport.width}px`, async ({ page }) => {
    const errors: string[] = [];
    page.on("pageerror", error => errors.push(error.message));
    await page.setViewportSize(viewport);
    await page.goto("/admin");
    await page.getByLabel("Usuário").fill(login);
    await page.getByRole("textbox", { name: "Senha" }).fill(password);
    await page.getByRole("button", { name: "Entrar" }).click();
    await expect(page.getByRole("heading", { name: "Cardápio" })).toBeVisible();
    await expect(page.getByText("Suco de laranja")).toBeVisible();
    await expect(page.getByText(/R\$\s?9,00/)).toBeVisible();
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(true);
    expect((await page.getByRole("button", { name: "Delivery" }).boundingBox())?.height).toBeGreaterThanOrEqual(44);
    await page.screenshot({ path: resolve(evidence, `react-ops-menu-${viewport.width}.png`), fullPage: true });
    await page.getByRole("button", { name: "Delivery" }).click();
    await expect(page.getByText("Cardápio vazio")).toBeVisible();
    await page.getByRole("button", { name: "Mesas" }).click();
    await expect(page.getByRole("heading", { name: "Salão principal" })).toBeVisible();
    await expect(page.getByText("M06")).toBeVisible();
    await page.getByRole("button", { name: /Tema claro/ }).click();
    await page.screenshot({ path: resolve(evidence, `react-ops-tables-${viewport.width}-dark.png`), fullPage: true });
    await page.getByRole("button", { name: /Tema escuro/ }).click();
    // Token somente em memória: nada de credencial no armazenamento do navegador.
    const stored = await page.evaluate(() => JSON.stringify({ ...localStorage }) + JSON.stringify({ ...sessionStorage }));
    expect(stored).not.toMatch(/[0-9a-f]{64}/);
    await page.getByRole("button", { name: "Sair" }).click();
    await expect(page.getByLabel("Senha")).toBeVisible();
    expect(errors).toEqual([]);
  });
}

test("API writes are blocked at the web proxy", async ({ request }) => {
  const response = await request.post("/v1/economic-groups", { data: { name: "Não permitido" } });
  expect(response.status()).toBe(405);
});
