import { expect, test } from "@playwright/test";
import type { Page } from "@playwright/test";
import { mkdir } from "node:fs/promises";
import { resolve } from "node:path";

// Shell e pareamento do autoatendimento sobre o build de produção (vite preview), com a API do
// terminal simulada no navegador. O fluxo com a API real está em tablet-real.spec.ts.
const evidence = resolve("../../build/evidence");
test.beforeAll(async () => { await mkdir(evidence, { recursive: true }); });

const identity = {
  terminal_id: "00000000-0000-4000-8000-000000000001", name: "Tablet mesa 07",
  company: { id: "00000000-0000-4000-8000-000000000002", name: "Sabor da Casa", logo_url: null },
  establishment: { id: "00000000-0000-4000-8000-000000000003", name: "Unidade Centro" },
  table: { id: "00000000-0000-4000-8000-000000000004", identification: "07", room_name: "Salão principal" },
};

async function terminal(page: Page, status: number | "offline") {
  await page.unroute("**/v1/tablet/terminal");
  await page.route("**/v1/tablet/terminal", route => status === "offline" ? route.abort("internetdisconnected")
    : route.fulfill({ status, contentType: "application/json",
      body: JSON.stringify(status === 200 ? identity : { error: "invalid_terminal" }) }));
}

test.describe("tablet shell", () => {
  test.use({ serviceWorkers: "block" });

  test("unpaired tablet goes to the pairing screen without asking the consumer for credentials", async ({ page }) => {
    await terminal(page, 401);
    await page.goto("/tablet");
    await expect(page).toHaveURL(/\/tablet\/pair$/);
    await expect(page.getByRole("heading", { name: "Tablet não vinculado" })).toBeVisible();
    await expect(page.locator("input[type=password]")).toHaveCount(0);
    // Rotas internas também exigem terminal pareado (nada de table_id na URL).
    await page.goto("/tablet/menu?table_id=" + identity.table.id);
    await expect(page).toHaveURL(/\/tablet\/pair$/);
  });

  test("staff pairs the tablet with the one-time code and the table identity appears", async ({ page }) => {
    await terminal(page, 401);
    let body = "";
    let csrf = "";
    await page.route("**/v1/tablet/pairing", async route => {
      body = route.request().postData() ?? "";
      csrf = (await route.request().allHeaders())["x-rhemalice-terminal"] ?? "";
      await terminal(page, 200);
      await route.fulfill({ status: 201, contentType: "application/json", body: JSON.stringify(identity) });
    });
    await page.goto("/tablet");
    const field = page.getByLabel("Código de pareamento");
    await expect(page.getByRole("button", { name: "Vincular tablet" })).toBeDisabled();
    await field.fill("abcd efgh");
    await expect(field).toHaveValue("ABCD-EFGH");
    await page.screenshot({ path: resolve(evidence, "tablet-pair-light.png"), animations: "disabled" });
    await page.getByRole("button", { name: "Vincular tablet" }).click();
    await expect(page).toHaveURL(/\/tablet\/menu$/);
    await expect(page.getByText("Mesa 07")).toBeVisible();
    const pairing = JSON.parse(body) as { code: string; platform: string; model: string };
    expect(pairing.code).toBe("ABCD-EFGH");
    expect(typeof pairing.platform).toBe("string");
    expect(typeof pairing.model).toBe("string");
    expect(csrf).toBe("1");
    // Nada da credencial no armazenamento do navegador (o cookie HttpOnly fica fora do JS).
    expect(await page.evaluate(() => JSON.stringify({ ...localStorage }) + JSON.stringify({ ...sessionStorage })))
      .not.toMatch(/terminal|token|ABCD/i);
  });

  test("rejected codes are explained and the tablet stays unpaired", async ({ page }) => {
    await terminal(page, 401);
    await page.route("**/v1/tablet/pairing", route => route.fulfill({ status: 422, contentType: "application/json",
      body: JSON.stringify({ error: "pairing_code_expired" }) }));
    await page.goto("/tablet/pair");
    await page.getByLabel("Código de pareamento").fill("ABCDEFGH");
    await page.getByRole("button", { name: "Vincular tablet" }).click();
    await expect(page.getByRole("alert")).toContainText("Código expirado");
    await expect(page).toHaveURL(/\/tablet\/pair$/);
    await page.emulateMedia({ colorScheme: "dark" });
    await page.screenshot({ path: resolve(evidence, "tablet-pair-error.png"), animations: "disabled" });
  });

  for (const [label, viewport] of [["landscape", { width: 1280, height: 800 }], ["portrait", { width: 800, height: 1280 }]] as const) {
    test(`paired tablet shell ${label}, light and dark`, async ({ page }) => {
      const errors: string[] = [];
      page.on("pageerror", error => errors.push(error.message));
      await page.setViewportSize(viewport);
      await terminal(page, 200);
      await page.goto("/tablet");
      await expect(page).toHaveURL(/\/tablet\/menu$/);
      await expect(page.getByText("Mesa 07")).toBeVisible();
      await expect(page.getByText("Unidade Centro")).toBeVisible();
      expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(true);
      const nav = page.getByRole("navigation", { name: "Navegação do atendimento" });
      expect((await nav.getByRole("button", { name: "Meus pedidos" }).boundingBox())?.height).toBeGreaterThanOrEqual(48);
      await page.screenshot({ path: resolve(evidence, `tablet-shell-${label}-light.png`), animations: "disabled" });
      await nav.getByRole("button", { name: "Meus pedidos" }).click();
      await expect(page).toHaveURL(/\/tablet\/orders$/);
      await expect(page.getByRole("heading", { name: "Meus pedidos" })).toBeVisible();
      await page.getByRole("button", { name: "Usar tema escuro" }).click();
      await expect(page.locator("html")).toHaveAttribute("data-theme", "dark");
      await page.screenshot({ path: resolve(evidence, `tablet-shell-${label}-dark.png`), animations: "disabled" });
      await page.getByRole("button", { name: "Usar tema claro" }).click();
      expect(errors).toEqual([]);
    });
  }

  test("connection loss shows recovery and returns when the server answers again", async ({ page }) => {
    await terminal(page, "offline");
    await page.goto("/tablet");
    await expect(page.getByRole("heading", { name: "Sem conexão com o servidor" })).toBeVisible({ timeout: 15_000 });
    await terminal(page, 200);
    await page.getByRole("button", { name: "Tentar novamente" }).click();
    await expect(page.getByText("Mesa 07")).toBeVisible();
  });

  test("revoked terminal returns to pairing on the next check", async ({ page }) => {
    await page.clock.install();
    await terminal(page, 200);
    await page.goto("/tablet/bill");
    await expect(page.getByRole("heading", { name: "Minha conta" })).toBeVisible();
    await terminal(page, 401);
    await page.clock.fastForward(61_000); // revalidação periódica da identidade (60 s)
    await expect(page).toHaveURL(/\/tablet\/pair$/);
  });

  test("legacy laboratory shortcut still opens the administrative client", async ({ page }) => {
    await page.goto("/#laboratorio");
    await expect(page).toHaveURL(/\/admin$/);
    await expect(page.getByLabel("Senha")).toBeVisible();
  });

  test("root is the access portal", async ({ page }) => {
    await page.goto("/");
    await expect(page.getByText("Central de acesso do servidor")).toBeVisible();
    await expect(page.getByRole("link", { name: /Retaguarda/ })).toHaveAttribute("href", "/admin");
    await expect(page.getByRole("link", { name: /PDV e caixa/ })).toHaveAttribute("href", "/pdv");
  });
});

test("installable manifest and service worker caching only static files", async ({ page, request }) => {
  const manifest = await (await request.get("/manifest.webmanifest")).json() as Record<string, unknown>;
  expect(manifest).toMatchObject({ start_url: "/tablet", display: "standalone", orientation: "landscape" });
  await page.route("**/v1/tablet/terminal", route => route.fulfill({ status: 401, body: "{}" }));
  await page.goto("/tablet");
  await expect(page.locator('link[rel="manifest"]')).toHaveCount(1);
  const cached = await page.evaluate(async () => {
    await navigator.serviceWorker.ready;
    const urls: string[] = [];
    for (const name of await caches.keys())
      for (const key of await (await caches.open(name)).keys()) urls.push(new URL(key.url).pathname);
    return urls;
  });
  expect(cached).toContain("/index.html");
  expect(cached.some(url => url.endsWith("/icons/icon-512.png"))).toBe(true);
  expect(cached.filter(url => url.startsWith("/v1") || url.startsWith("/health"))).toEqual([]);
});
