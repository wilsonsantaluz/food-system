// Tokens de design compartilhados pelos clientes React (administrativo e tablet).
// Fonte única de cores, tipografia, espaçamentos, raios e estados. O CSS do administrativo
// (apps/admin/styles.css) replica as cores como variáveis; tokens.test.ts confere a paridade.
import type { Theme } from "./preference";

export type Palette = {
  background: string; surface: string; surfaceSecondary: string;
  text: string; textSecondary: string; primary: string; onPrimary: string;
  accent: string; success: string; warning: string; danger: string; border: string;
};

// Identidade operacional aprovada em 2026-12-04. Substitui a paleta provisória
// verde-azulada do laboratório; o Desktop VCL não é afetado.
export const palettes: Record<Theme, Palette> = {
  light: {
    background: "#faf7f2", surface: "#ffffff", surfaceSecondary: "#f5f1ea",
    text: "#292524", textSecondary: "#57534e", primary: "#b91c1c", onPrimary: "#ffffff",
    accent: "#44403c", success: "#15803d", warning: "#b45309", danger: "#be123c", border: "#e7e5e4",
  },
  dark: {
    background: "#171412", surface: "#292524", surfaceSecondary: "#3a3532",
    text: "#fafaf9", textSecondary: "#d6d3d1", primary: "#f87171", onPrimary: "#171412",
    accent: "#a8a29e", success: "#4ade80", warning: "#fbbf24", danger: "#fb7185", border: "#57534e",
  },
};

/** Estados operacionais; sempre acompanhados de texto e ícone, nunca só cor. */
export type OperationalState = "waiting" | "preparing" | "ready" | "delivered" | "cancelled" | "closing";

export const operationalStates: Record<Theme, Record<OperationalState, string>> = {
  light: {
    waiting: "#64748b", preparing: "#b45309", ready: "#15803d",
    delivered: "#1d4ed8", cancelled: "#be123c", closing: "#7c3aed",
  },
  dark: {
    waiting: "#94a3b8", preparing: "#fbbf24", ready: "#4ade80",
    delivered: "#60a5fa", cancelled: "#fb7185", closing: "#c4b5fd",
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
