import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { createAppTheme } from "./muiTheme";
import { palettes, touch } from "./tokens";

const css = readFileSync(new URL("../../apps/admin/styles.css", import.meta.url), "utf8");
const block = (selector: string) => css.slice(css.indexOf(selector), css.indexOf("}", css.indexOf(selector)));
const variable = (source: string, name: string) => source.match(new RegExp(`--${name}:\\s*(#[0-9a-f]{3,6})`, "i"))?.[1];

describe("design tokens", () => {
  it("keep the admin CSS variables in sync with the shared palette", () => {
    for (const [mode, selector] of [["light", ":root {"], ["dark", ':root[data-theme="dark"]']] as const) {
      const source = block(selector);
      const p = palettes[mode];
      expect(variable(source, "primary")).toBe(p.primary);
      expect(variable(source, "background")).toBe(p.background);
      expect(variable(source, "text")).toBe(p.text);
      expect(variable(source, "danger")).toBe(p.danger);
      expect(variable(source, "border")).toBe(p.border);
    }
  });
  it("builds light and dark MUI themes from the tokens with touch-sized buttons", () => {
    for (const mode of ["light", "dark"] as const) {
      const theme = createAppTheme(mode);
      expect(theme.palette.mode).toBe(mode);
      expect(theme.palette.primary.main).toBe(palettes[mode].primary);
      expect(theme.palette.background.default).toBe(palettes[mode].background);
      expect(theme.components?.MuiButton?.styleOverrides?.root).toMatchObject({ minHeight: touch.comfortable });
    }
  });
});
