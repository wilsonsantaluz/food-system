// Gera os PNG da PWA a partir de public/icons/icon.svg usando o Chrome do Playwright.
// Uso (em src/web): node scripts/generate-pwa-icons.mjs
import { chromium } from "@playwright/test";
import { readFile } from "node:fs/promises";
import { resolve } from "node:path";

const dir = resolve("public/icons");
const svg = await readFile(resolve(dir, "icon.svg"), "utf8");
// Maskable: fundo cheio e desenho dentro da zona segura (80% central).
const maskable = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><rect width="512" height="512" fill="#0f766e"/>` +
  `<g transform="translate(51.2 51.2) scale(0.8)">${svg.replace(/<\/?svg[^>]*>/g, "")}</g></svg>`;
const browser = await chromium.launch({ channel: "chrome" });
const page = await browser.newPage();
for (const [name, source, size] of [["icon-192.png", svg, 192], ["icon-512.png", svg, 512], ["icon-maskable-512.png", maskable, 512]]) {
  await page.setViewportSize({ width: size, height: size });
  await page.setContent(`<html><body style="margin:0;background:transparent">` +
    source.replace("<svg ", `<svg width="${size}" height="${size}" `) + `</body></html>`);
  await page.locator("svg").screenshot({ path: resolve(dir, name), omitBackground: true });
}
await browser.close();
