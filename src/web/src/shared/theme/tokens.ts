// Tokens de design compartilhados pelos clientes React (administrativo e tablet).
// Fonte única de cores, tipografia, espaçamentos, raios e estados. O CSS do administrativo
// (apps/admin/styles.css) replica as cores como variáveis; tokens.test.ts confere a paridade.
import type { Theme } from "./preference";

export type Palette = {
  background: string; surface: string; surfaceSecondary: string;
  text: string; textSecondary: string; primary: string; onPrimary: string;
  accent: string; success: string; warning: string; danger: string; border: string;
};

export const palettes: Record<Theme, Palette> = {
  light: {
    background: "#f5f7fa", surface: "#ffffff", surfaceSecondary: "#edf2f5",
    text: "#172337", textSecondary: "#526176", primary: "#0f766e", onPrimary: "#ffffff",
    accent: "#c2410c", success: "#218451", warning: "#92540e", danger: "#c43d45", border: "#dce3ea",
  },
  dark: {
    background: "#111827", surface: "#1f2937", surfaceSecondary: "#293548",
    text: "#f3f4f6", textSecondary: "#a7b2c4", primary: "#2dd4bf", onPrimary: "#062925",
    accent: "#fb923c", success: "#4ade80", warning: "#fbbf24", danger: "#fb7185", border: "#3b475a",
  },
};

// Sem fontes externas: a rede do restaurante pode estar sem internet.
export const typography = {
  fontFamily: 'system-ui, -apple-system, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif',
  sizes: { caption: 14, body: 16, bodyLarge: 18, title: 22, headline: 28, display: 36 },
  weights: { regular: 400, medium: 500, bold: 700 },
} as const;

/** Escala de espaçamento em px (base 8). */
export const spacing = { unit: 8, gutter: 16, section: 32 } as const;

export const radius = { small: 8, medium: 12, large: 20 } as const;

/** Área mínima de toque (WCAG 2.5.5 / Material): botões do tablet usam a maior. */
export const touch = { minimum: 48, comfortable: 56 } as const;

/** Estados de interface com texto padrão, usados por telas de carregamento/erro/vazio. */
export type UiState = "loading" | "empty" | "error" | "offline" | "unavailable";
