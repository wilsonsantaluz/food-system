#!/usr/bin/env node
// Validação visual/localizada do console administrativo contra um ambiente de desenvolvimento
// já em execução (Vite dev + API). Não cria banco, não sobe servidor, não compila Delphi e não
// executa roteiro operacional: abre UMA rota (ou as rotas pedidas), inspeciona DOM/estilos,
// estados de hover/foco, transbordo, erros de console e, somente quando pedido, captura uma
// imagem recortada.
//
// Uso (dentro de src/web, com o Vite dev e a API já rodando):
//   npm run visual -- --route /admin --component "main" --screenshot build/visual
//   npm run visual -- --route /admin --theme both --viewport 1366x768
//
// Limites fixos: ação 5 s, navegação 10 s, execução 60 s, zero nova tentativa. Não há espera
// fixa: a estabilidade vem de aguardar os esqueletos sumirem e as animações terminarem
// (document.getAnimations), com teto de 3 s. Aumentar limites não é opção para mascarar falhas.
import { chromium } from "@playwright/test";
import { existsSync, mkdirSync, readFileSync } from "node:fs";
import { dirname, extname, isAbsolute, join, resolve } from "node:path";

const ACTION_MS = 5_000;
const NAV_MS = 10_000;
const GLOBAL_MS = 60_000;
const SETTLE_MS = 3_000;

const STYLE_PROPS = [
  "display", "position", "width", "height", "padding", "margin", "gap",
  "color", "background-color", "border-color", "border-radius", "box-shadow",
  "font-size", "font-weight", "line-height", "overflow-x", "overflow-y",
];

function parseArgs(argv) {
  const args = { routes: [], themes: [], viewports: [], url: "http://127.0.0.1:5173" };
  for (let i = 0; i < argv.length; i++) {
    const key = argv[i];
    const value = () => argv[++i];
    switch (key) {
      case "--route": args.routes.push(value()); break;
      case "--component": args.component = value(); break;
      case "--theme": args.themes.push(value()); break;
      case "--viewport": args.viewports.push(value()); break;
      case "--hover": args.hover = value(); break;
      case "--focus": args.focus = value(); break;
      case "--screenshot": args.screenshot = value(); break;
      case "--url": args.url = value(); break;
      case "--json": args.json = true; break;
      case "--help": args.help = true; break;
      default: throw new Error(`argumento desconhecido: ${key}`);
    }
  }
  if (!args.routes.length) args.routes.push("/admin");
  if (!args.themes.length) args.themes.push("light");
  if (!args.viewports.length) args.viewports.push("1366x768");
  for (const theme of args.themes) {
    if (!["light", "dark", "both"].includes(theme)) throw new Error(`tema inválido: ${theme}`);
  }
  if (args.themes.includes("both")) args.themes = ["light", "dark"];
  return args;
}

function parseViewport(text) {
  const match = /^(\d{3,4})x(\d{3,4})$/.exec(text);
  if (!match) throw new Error(`viewport inválido: ${text} (use LARGURAxALTURA)`);
  return { width: Number(match[1]), height: Number(match[2]) };
}

/** Credenciais vêm do ambiente ou do arquivo da base de demonstração; nunca são impressas. */
function readCredentials() {
  if (process.env.RHEMALICE_VISUAL_LOGIN && process.env.RHEMALICE_VISUAL_PASSWORD) {
    return { login: process.env.RHEMALICE_VISUAL_LOGIN,
      password: process.env.RHEMALICE_VISUAL_PASSWORD };
  }
  const file = process.env.RHEMALICE_VISUAL_CREDENTIALS ?? (process.env.LOCALAPPDATA
    ? join(process.env.LOCALAPPDATA, "RhemAliceFood-Demo", "demo-credentials.txt") : "");
  if (!file || !existsSync(file)) return null;
  const map = {};
  for (const line of readFileSync(file, "utf8").split(/\r?\n/)) {
    const match = /^(\w+)=(.*)$/.exec(line);
    if (match) map[match[1]] = match[2];
  }
  return map.login && map.password ? { login: map.login, password: map.password } : null;
}

function urlFor(base, route) {
  return base.replace(/\/+$/, "") + (route.startsWith("/") ? route : "/" + route);
}

/** Aguarda o fim das animações em curso (sem espera fixa); o teto evita travar em loop infinito. */
async function settle(page, selector) {
  await page.waitForFunction(() => !document.querySelector(".MuiSkeleton-root"), null,
    { timeout: ACTION_MS }).catch(() => {});
  await page.evaluate(async ({ selector, cap }) => {
    const root = selector ? document.querySelector(selector) : document.documentElement;
    if (!root?.getAnimations) return;
    const done = Promise.all(root.getAnimations({ subtree: true })
      .map(animation => animation.finished.catch(() => {})));
    await Promise.race([done, new Promise(resolve => setTimeout(resolve, cap))]);
  }, { selector: selector ?? null, cap: SETTLE_MS });
}

async function ensureSignedIn(page, base, route) {
  await page.goto(urlFor(base, route), { waitUntil: "domcontentloaded", timeout: NAV_MS });
  const nav = page.getByRole("navigation", { name: "Módulos administrativos" });
  await page.waitForFunction(() => document.querySelector('nav[aria-label="Módulos administrativos"]')
    || document.querySelector('input[type="password"]'), null, { timeout: NAV_MS });
  if (!await nav.isVisible()) {
    const credentials = readCredentials();
    if (!credentials) {
      throw new Error("a rota pediu login e não há credenciais: defina RHEMALICE_VISUAL_LOGIN e "
        + "RHEMALICE_VISUAL_PASSWORD (ou aponte RHEMALICE_VISUAL_CREDENTIALS para o arquivo da demo)");
    }
    await page.getByLabel("Usuário").fill(credentials.login, { timeout: ACTION_MS });
    await page.locator('input[type="password"]').fill(credentials.password, { timeout: ACTION_MS });
    await page.getByRole("button", { name: "Entrar no sistema" }).click({ timeout: ACTION_MS });
    await nav.waitFor({ state: "visible", timeout: NAV_MS });
  }
}

/** Navegação do SPA sem recarregar: o token da sessão vive apenas em memória. */
async function navigate(page, route) {
  const target = route.startsWith("/") ? route : "/" + route;
  const moved = await page.evaluate(path => {
    if (location.pathname === path) return false;
    history.pushState({}, "", path);
    window.dispatchEvent(new PopStateEvent("popstate"));
    return true;
  }, target);
  if (moved) {
    await page.waitForFunction(path => location.pathname === path, target, { timeout: NAV_MS });
    await page.waitForFunction(() => document.querySelector("main"), null, { timeout: NAV_MS });
  }
}

async function setTheme(page, theme) {
  const current = await page.locator("html").getAttribute("data-theme");
  if (current !== theme) {
    await page.getByRole("button", { name: "Alternar tema" }).click({ timeout: ACTION_MS });
    await page.waitForFunction(value => document.documentElement.dataset.theme === value, theme,
      { timeout: NAV_MS });
  }
}

async function snapshot(locator, properties) {
  return locator.evaluate((element, props) => {
    const style = getComputedStyle(element);
    return Object.fromEntries(props.map(prop => [prop, style.getPropertyValue(prop)]));
  }, properties);
}

function diff(before, after) {
  const changed = {};
  for (const key of Object.keys(before)) {
    if (before[key] !== after[key]) changed[key] = { before: before[key], after: after[key] };
  }
  return changed;
}

async function inspectRoute(page, entry) {
  const result = { ...entry, errors: [], warnings: [] };
  const errors = result.errors;
  const warnings = result.warnings;

  const overflow = await page.evaluate(() => ({
    scrollWidth: document.documentElement.scrollWidth,
    innerWidth: window.innerWidth,
  }));
  result.overflow = { ...overflow, ok: overflow.scrollWidth <= overflow.innerWidth + 1 };
  if (!result.overflow.ok) errors.push("a página tem rolagem horizontal");

  if (entry.component) {
    const locator = page.locator(entry.component);
    const count = await locator.count();
    if (count !== 1) {
      errors.push(`componente "${entry.component}" encontrado ${count} vez(es); esperado 1`);
    } else {
      const box = await locator.boundingBox();
      const styles = await snapshot(locator, STYLE_PROPS);
      result.component = { selector: entry.component, box, styles };
      if (!box || box.width <= 0 || box.height <= 0) {
        errors.push(`componente "${entry.component}" sem dimensão visível`);
      } else if (box.x < -1 || box.x + box.width > entry.viewport.width + 1) {
        // A página pode rolar na vertical; o que é defeito é sair da largura do viewport.
        errors.push(`componente "${entry.component}" ultrapassa a largura do viewport`);
      } else if (box.y + box.height > entry.viewport.height + 1) {
        warnings.push(`componente "${entry.component}" é mais alto que o viewport `
          + `(${Math.round(box.height)}px); conferir se a rolagem vertical é intencional`);
      }
    }
  }

  if (entry.hover) {
    const locator = page.locator(entry.hover);
    if (await locator.count() !== 1) {
      errors.push(`alvo de hover "${entry.hover}" não é único`);
    } else {
      const before = await snapshot(locator, ["transform", "box-shadow", "background-color",
        "border-color", "color", "opacity"]);
      await locator.hover({ timeout: ACTION_MS });
      await settle(page, entry.hover);
      const after = await snapshot(locator, ["transform", "box-shadow", "background-color",
        "border-color", "color", "opacity"]);
      result.hover = { selector: entry.hover, changed: diff(before, after) };
      if (!Object.keys(result.hover.changed).length) {
        warnings.push(`hover em "${entry.hover}" não altera estilo computado`);
      }
      await page.mouse.move(0, 0);
    }
  }

  if (entry.focus) {
    const locator = page.locator(entry.focus);
    if (await locator.count() !== 1) {
      errors.push(`alvo de foco "${entry.focus}" não é único`);
    } else {
      const before = await snapshot(locator, ["outline-style", "outline-width", "outline-color",
        "box-shadow", "border-color"]);
      await locator.focus({ timeout: ACTION_MS });
      await settle(page, entry.focus);
      const after = await snapshot(locator, ["outline-style", "outline-width", "outline-color",
        "box-shadow", "border-color"]);
      result.focus = { selector: entry.focus, changed: diff(before, after) };
      if (!Object.keys(result.focus.changed).length) {
        warnings.push(`foco em "${entry.focus}" não altera estilo computado`);
      }
    }
  }

  return result;
}

async function capture(page, args, key, viewport, theme) {
  if (!args.screenshot) return null;
  const requested = isAbsolute(args.screenshot)
    ? args.screenshot : resolve(process.cwd(), args.screenshot);
  const directory = extname(requested).toLowerCase() === ".png" ? dirname(requested) : requested;
  mkdirSync(directory, { recursive: true });
  const name = `${key.replace(/[^\w-]+/g, "-").replace(/^-|-$/g, "")}-${viewport.width}-${theme}.png`;
  const path = extname(requested).toLowerCase() === ".png" ? requested : join(directory, name);
  const component = args.component ? page.locator(args.component) : null;
  if (component && await component.count() === 1) {
    await component.screenshot({ path, timeout: ACTION_MS });
  } else {
    await page.screenshot({ path, timeout: ACTION_MS });
  }
  return path;
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  if (args.help) {
    console.log("Uso: npm run visual -- --route /admin [--component SELETOR] [--hover SELETOR]\n"
      + "  [--focus SELETOR] [--theme light|dark|both] [--viewport 1366x768] [--screenshot DIR|ARQUIVO.png]\n"
      + "  [--url http://127.0.0.1:5173] [--json]");
    return 0;
  }
  if (process.env.RHEMALICE_VISUAL_LOGIN && !process.env.RHEMALICE_VISUAL_PASSWORD) {
    throw new Error("RHEMALICE_VISUAL_LOGIN definido sem RHEMALICE_VISUAL_PASSWORD");
  }

  const watchdog = setTimeout(() => {
    console.error(`visual-check: limite global de ${GLOBAL_MS / 1000}s excedido — diagnóstico `
      + "interrompido; reduza o escopo (uma rota/tema) antes de tentar de novo.");
    process.exit(3);
  }, GLOBAL_MS);

  const browser = await chromium.launch({ channel: "chrome", headless: true });
  const output = { ok: true, url: args.url, routes: [], consoleErrors: [], failedRequests: [] };
  try {
    for (const viewportText of args.viewports) {
      const viewport = parseViewport(viewportText);
      const context = await browser.newContext({ viewport, reducedMotion: "no-preference" });
      const page = await context.newPage();
      page.setDefaultTimeout(ACTION_MS);
      page.setDefaultNavigationTimeout(NAV_MS);

      await ensureSignedIn(page, args.url, args.routes[0]);
      page.on("pageerror", error => output.consoleErrors.push(error.message));
      page.on("console", message => {
        if (message.type() === "error") output.consoleErrors.push(message.text());
      });
      page.on("requestfailed", request => {
        if (request.url().includes("/v1/")) {
          output.failedRequests.push(`${request.method()} ${request.url()} ${request.failure()?.errorText}`);
        }
      });
      page.on("response", response => {
        if (response.url().includes("/v1/") && response.status() >= 500) {
          output.failedRequests.push(`${response.request().method()} ${response.url()} ${response.status()}`);
        }
      });

      for (const theme of args.themes) {
        await setTheme(page, theme);
        for (const route of args.routes) {
          await navigate(page, route);
          await settle(page, args.component);
          const entry = { route, theme, viewport, component: args.component,
            hover: args.hover, focus: args.focus };
          const result = await inspectRoute(page, entry);
          try {
            result.screenshot = await capture(page, args, route, viewport, theme);
          } catch (error) {
            result.errors.push(`falha ao capturar: ${error.message}`);
          }
          output.routes.push(result);
        }
      }
      await context.close();
    }
  } finally {
    clearTimeout(watchdog);
    await browser.close();
  }

  const failures = output.routes.filter(route => route.errors.length);
  output.ok = failures.length === 0 && output.consoleErrors.length === 0
    && output.failedRequests.length === 0;
  console.log(JSON.stringify(output, null, args.json ? undefined : 2));
  for (const route of output.routes) {
    const status = route.errors.length ? "FALHOU" : "ok";
    console.log(`[${status}] ${route.theme} ${route.viewport.width}x${route.viewport.height} `
      + `${route.route}${route.component ? ` · ${route.component.selector}` : ""}`);
    for (const warning of route.warnings) console.log(`  aviso: ${warning}`);
    for (const error of route.errors) console.log(`  erro: ${error}`);
  }
  if (output.failedRequests.length) {
    for (const request of output.failedRequests) console.log(`  requisição: ${request}`);
  }
  return output.ok ? 0 : 1;
}

main().then(code => process.exit(code)).catch(error => {
  console.error(`visual-check: ${error.message}`);
  process.exit(2);
});
