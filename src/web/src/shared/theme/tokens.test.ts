import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { createAppTheme } from "./muiTheme";
import { operationalStates, palettes, touch } from "./tokens";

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
  it("keeps operational text and status colors at WCAG AA contrast", () => {
    const luminance = (hex: string) => {
      const channels = [1, 3, 5].map(index => parseInt(hex.slice(index, index + 2), 16) / 255)
        .map(value => value <= 0.04045 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4);
      return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2];
    };
    const contrast = (a: string, b: string) => {
      const [high, low] = [luminance(a), luminance(b)].sort((left, right) => right - left);
      return (high + 0.05) / (low + 0.05);
    };
    for (const mode of ["light", "dark"] as const) {
      const p = palettes[mode];
      expect(contrast(p.text, p.background)).toBeGreaterThanOrEqual(4.5);
      expect(contrast(p.textSecondary, p.surface)).toBeGreaterThanOrEqual(4.5);
      expect(contrast(p.onPrimary, p.primary)).toBeGreaterThanOrEqual(4.5);
      for (const color of Object.values(operationalStates[mode]))
        expect(contrast(color, p.surface)).toBeGreaterThanOrEqual(4.5);
    }
  });
});
