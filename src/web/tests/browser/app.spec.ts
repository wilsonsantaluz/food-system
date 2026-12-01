import { expect, test } from "@playwright/test";
import { mkdir } from "node:fs/promises";
import { resolve } from "node:path";

const evidence = resolve("../../build/evidence");
test.beforeAll(async () => { await mkdir(evidence, { recursive: true }); });

test("desktop themes, persistence, filter and preview", async ({ page }) => {
  const errors: string[] = [];
  page.on("pageerror", error => errors.push(error.message));
  await page.setViewportSize({ width: 1440, height: 1080 });
  await page.goto("/#laboratorio");
  await expect(page.locator("html")).toHaveAttribute("data-theme", "light");
  await expect(page.getByText("Protótipo com dados fictícios.", { exact: false })).toBeVisible();
  await page.screenshot({ path: resolve(evidence, "react-desktop-light.png"), fullPage: true });
  await page.getByRole("button", { name: /Tema claro/ }).click();
  await expect(page.locator("html")).toHaveAttribute("data-theme", "dark");
  expect(await page.evaluate(() => localStorage.getItem("rhemalice-food.theme"))).toBe("dark");
  await page.reload();
  await expect(page.locator("html")).toHaveAttribute("data-theme", "dark");
  await page.screenshot({ path: resolve(evidence, "react-desktop-dark.png"), fullPage: true });
  await page.getByLabel("Filtrar mesas fictícias").fill("inexistente");
  await expect(page.getByText("Nenhum exemplo encontrado")).toBeVisible();
  await page.getByLabel("Filtrar mesas fictícias").fill("02");
  await expect(page.locator("tbody tr")).toHaveCount(1);
  await expect(page.locator("tbody")).toContainText("Mesa exemplo 02");
  await page.getByRole("button", { name: "Ver prévia de confirmação" }).click();
  await expect(page.getByRole("dialog")).toBeVisible();
  await page.getByRole("button", { name: "Fechar prévia" }).click();
  await expect(page.getByRole("dialog")).toHaveCount(0);
  await page.getByRole("button", { name: /Tema escuro/ }).click();
  await expect(page.locator("html")).toHaveAttribute("data-theme", "light");
  expect(errors).toEqual([]);
});

for (const viewport of [{ width: 768, height: 1024 }, { width: 390, height: 844 }]) {
  test(`responsive layout ${viewport.width}px and keyboard navigation`, async ({ page }) => {
    await page.setViewportSize(viewport);
    await page.goto("/#laboratorio");
    // O administrativo é carregado sob demanda: espera a tela montar antes do Tab.
    await expect(page.getByRole("link", { name: "Ir ao conteúdo" })).toBeAttached();
    await page.keyboard.press("Tab");
    await expect(page.getByRole("link", { name: "Ir ao conteúdo" })).toBeFocused();
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(true);
    const toggle = page.getByRole("button", { name: /Tema claro/ });
    expect((await toggle.boundingBox())?.height).toBeGreaterThanOrEqual(44);
    await toggle.click();
    await expect(page.locator("html")).toHaveAttribute("data-theme", "dark");
    await page.screenshot({ path: resolve(evidence, `react-${viewport.width}-dark.png`), fullPage: true });
    await page.getByRole("button", { name: /Tema escuro/ }).click();
    await expect(page.locator("html")).toHaveAttribute("data-theme", "light");
    await page.screenshot({ path: resolve(evidence, `react-${viewport.width}-light.png`), fullPage: true });
  });
}

test("storage failures are visible and theme still changes", async ({ page }) => {
  await page.addInitScript(() => {
    Storage.prototype.getItem = () => { throw new Error("blocked for test"); };
    Storage.prototype.setItem = () => { throw new Error("blocked for test"); };
  });
  await page.goto("/#laboratorio");
  await expect(page.getByRole("alert")).toBeVisible();
  await page.getByRole("button", { name: /Tema claro/ }).click();
  await expect(page.locator("html")).toHaveAttribute("data-theme", "dark");
  await expect(page.getByRole("alert")).toContainText("não pôde ser salva");
});
