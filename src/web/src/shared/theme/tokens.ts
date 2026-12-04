// Tokens de design compartilhados pelos clientes React (administrativo, operacional e tablet).
// Fonte única de cores, tipografia, espaçamentos, raios e estados. O CSS do administrativo
// (apps/admin/styles.css) replica as cores como variáveis; tokens.test.ts confere a paridade.
import type { Theme } from "./preference";

export type Palette = {
  background: string; surface: string; surfaceSecondary: string;
  text: string; textSecondary: string; primary: string; onPrimary: string;
  accent: string; sage: string; champagne: string;
  success: string; warning: string; danger: string; border: string;
};

// Identidade Sage Hospitality aprovada em 2026-12-04: verde profundo e verde sálvia sobre
// superfícies marfim, com detalhes champagne. O vermelho fica restrito aos estados semânticos.
// O Desktop VCL não é afetado.
export const palettes: Record<Theme, Palette> = {
  light: {
    background: "#f6f2e9", surface: "#fffdf7", surfaceSecondary: "#efe9dc",
    text: "#20302a", textSecondary: "#5a6a60", primary: "#1e4a3b", onPrimary: "#f6f2e9",
    accent: "#7e9479", sage: "#8fa68c", champagne: "#bfa26a",
    success: "#2f6b45", warning: "#9a6a1f", danger: "#b3413a", border: "#ded6c5",
  },
  dark: {
    background: "#101915", surface: "#17231d", surfaceSecondary: "#20302a",
    text: "#f2efe7", textSecondary: "#b9c4b8", primary: "#9dbfa6", onPrimary: "#10201a",
    accent: "#a9c4ae", sage: "#7e9479", champagne: "#d6bc86",
    success: "#6fbf8e", warning: "#e0b45c", danger: "#f08a82", border: "#2e4038",
  },
};

/** Estados operacionais; sempre acompanhados de texto e ícone, nunca só cor. */
export type OperationalState = "waiting" | "preparing" | "ready" | "delivered" | "cancelled" | "closing";

export const operationalStates: Record<Theme, Record<OperationalState, string>> = {
  light: {
    waiting: "#5a6b7a", preparing: "#8a5a16", ready: "#2f6b45",
    delivered: "#2a5a9a", cancelled: "#a33b36", closing: "#5b4a8a",
  },
  dark: {
    waiting: "#9fb3c8", preparing: "#e3b45e", ready: "#7fc79a",
    delivered: "#8fb6ec", cancelled: "#f58c84", closing: "#c3b4ec",
  },
};

// Sem fontes externas: a rede do restaurante pode estar sem internet. A serifa institucional
// usa apenas famílias locais (Georgia e equivalentes do sistema).
export const typography = {
  fontFamily: 'system-ui, -apple-system, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif',
  headingFamily: 'Georgia, "Times New Roman", "Book Antiqua", "Palatino Linotype", serif',
  sizes: { caption: 14, body: 16, bodyLarge: 18, title: 22, headline: 28, display: 36 },
  weights: { regular: 400, medium: 500, bold: 700 },
  tracking: { brand: "0.18em", wide: "0.08em" },
} as const;

/** Escala de espaçamento em px (base 8). */
export const spacing = { unit: 8, gutter: 16, section: 32 } as const;

export const radius = { small: 8, medium: 12, large: 20, pill: 999 } as const;

/** Área mínima de toque (WCAG 2.5.5 / Material): botões do tablet usam a maior. */
export const touch = { minimum: 48, comfortable: 56 } as const;

/** Estados de interface com texto padrão, usados por telas de carregamento/erro/vazio. */
export type UiState = "loading" | "empty" | "error" | "offline" | "unavailable";
