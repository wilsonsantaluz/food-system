import { expect, test } from "@playwright/test";
import { mkdirSync } from "node:fs";
import { resolve } from "node:path";

// Executado por scripts/test-web-e2e.py, que inicia a API Horse real com dados sintéticos.
const login = process.env.RHEMALICE_FOOD_E2E_LOGIN ?? "";
const password = process.env.RHEMALICE_FOOD_E2E_PASSWORD ?? "";
const evidence = resolve("../../build/evidence/operational-web/phase-b");

test.skip(!login, "Requer API local semeada (scripts/test-web-e2e.py).");
mkdirSync(evidence, { recursive: true });

for (const viewport of [{ width: 1440, height: 900 }, { width: 768, height: 1024 }, { width: 390, height: 844 }]) {
  test(`operational foundation ${viewport.width}px, light and dark`, async ({ page }) => {
    const errors: string[] = [];
    page.on("pageerror", error => errors.push(error.message));
    await page.setViewportSize(viewport);
    await page.goto("/pdv");
    await expect(page.getByRole("heading", { name: /Entrar no PDV/ })).toBeVisible();
    await page.screenshot({ path: resolve(evidence, `login-${viewport.width}-light.png`), fullPage: true });

    if (viewport.width === 1440) {
      await page.getByLabel("Usuário").focus();
      await page.keyboard.press("Tab");
      await expect(page.getByLabel("Senha")).toBeFocused();
    }

    await page.getByLabel("Usuário").fill(login);
    await page.getByLabel("Senha").fill(password);
    await page.getByRole("button", { name: "Entrar" }).click();
    await expect(page.getByRole("heading", { name: "Ponto de venda", exact: true })).toBeVisible();
    await expect(page.getByRole("button", { name: "Nova venda" }).first()).toBeVisible();
    await expect(page.getByRole("button", { name: /Prato feito/ }).first()).toBeVisible({ timeout: 15_000 });
    await expect(page.locator('img[src^="blob:"]').first()).toBeVisible({ timeout: 15_000 });
    await expect(page.getByRole("link", { name: "PDV" })).toHaveAttribute("aria-current", "page");
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(true);
    await page.screenshot({ path: resolve(evidence, `pdv-${viewport.width}-light.png`), fullPage: true });

    await page.getByRole("button", { name: "Tema claro" }).click();
    await expect(page.getByRole("button", { name: "Tema escuro" })).toBeVisible();
    await page.screenshot({ path: resolve(evidence, `pdv-${viewport.width}-dark.png`), fullPage: true });

    await page.getByRole("button", { name: "Tema escuro" }).click();
    await expect(page.getByRole("button", { name: "Tema claro" })).toBeVisible();
    await page.getByRole("link", { name: "Pedidos" }).click();
    await expect(page.getByRole("heading", { name: "Pedidos e salão", exact: true })).toBeVisible();
    await expect(page.getByRole("link", { name: "Pedidos" })).toHaveAttribute("aria-current", "page");
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(true);
    await page.screenshot({ path: resolve(evidence, `pedidos-${viewport.width}-light.png`), fullPage: true });

    await page.getByRole("button", { name: "Tema claro" }).click();
    await page.screenshot({ path: resolve(evidence, `pedidos-${viewport.width}-dark.png`), fullPage: true });
    await page.getByRole("link", { name: "Cozinha" }).click();
    await expect(page.getByRole("heading", { name: "Produção", exact: true })).toBeVisible();
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(true);
    await page.screenshot({ path: resolve(evidence, `cozinha-${viewport.width}-dark.png`), fullPage: true });

    await page.getByRole("button", { name: "Sair" }).click();
    await expect(page.getByLabel("Senha")).toBeVisible();
    const stored = await page.evaluate(() => JSON.stringify({ ...localStorage }) + JSON.stringify({ ...sessionStorage }));
    expect(stored).not.toMatch(/[0-9a-f]{64}/);
    expect(errors).toEqual([]);
  });
}

test("public panel has no login and no operational data", async ({ page }) => {
  const errors: string[] = [];
  page.on("pageerror", error => errors.push(error.message));
  for (const viewport of [{ width: 1440, height: 900 }, { width: 390, height: 844 }]) {
    await page.setViewportSize(viewport);
    await page.goto("/painel");
    await page.evaluate(() => localStorage.setItem("rhemalice-food.theme", "light"));
    await page.reload();
    await expect(page.getByRole("heading", { name: "Painel em preparação" })).toBeVisible();
    await expect(page.getByLabel("Usuário")).toHaveCount(0);
    await page.screenshot({ path: resolve(evidence, `painel-${viewport.width}-light.png`), fullPage: true });
    await page.getByRole("button", { name: "Tema claro" }).click();
    await page.screenshot({ path: resolve(evidence, `painel-${viewport.width}-dark.png`), fullPage: true });
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(true);
  }
  expect(errors).toEqual([]);
});
