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

/**
 * Paleta neutra do console administrativo (correção de 2026-12-05). Superfícies neutras,
 * verde sálvia apenas em identidade, ações e indicadores positivos; vermelho só em erro e
 * destruição. A identidade gastronômica do login e do menu permanece na paleta Sage acima.
 */
export type AdminPalette = {
  background: string; surface: string; sidebar: string; surfaceSecondary: string;
  text: string; textSecondary: string; primary: string; primarySoft: string;
  onPrimary: string; success: string; warning: string; danger: string; border: string;
  hover: string;
};

export const adminPalettes: Record<Theme, AdminPalette> = {
  light: {
    background: "#F4F6F5", surface: "#FFFFFF", sidebar: "#F8FAF9",
    surfaceSecondary: "#EDF0EE", text: "#25312B", textSecondary: "#5C6660",
    primary: "#557C65", primarySoft: "#E3ECE6", onPrimary: "#FFFFFF",
    success: "#2E7D5B", warning: "#8A5B00", danger: "#B3261E", border: "#E0E5E2",
    hover: "#EEF2F0",
  },
  dark: {
    background: "#181B1E", surface: "#22262A", sidebar: "#1D2124",
    surfaceSecondary: "#2A2F33", text: "#E6E9E7", textSecondary: "#9AA5A0",
    primary: "#A3C1AD", primarySoft: "#2C3A31", onPrimary: "#16211B",
    success: "#6FC79B", warning: "#E0B45C", danger: "#F08A82", border: "#343A3F",
    hover: "#2A2F33",
  },
};

/**
 * Densidade do console administrativo (desktop). Escala centralizada: qualquer tela que
 * precise de tamanhos específicos deve consumir estes valores, não repetir números.
 */
export const adminDensity = {
  fontSize: 13.5,
  titleSize: 23,
  rowHeight: 42,
  headerHeight: 40,
  fieldHeight: 38,
  buttonHeight: 34,
  iconSize: 19,
  sidebarWidth: 232,
  railWidth: 64,
  appBarHeight: 56,
  pagePadding: 22,
  cardGap: 14,
  radius: 8,
  tabHeight: 40,
} as const;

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

/**
 * Paleta semântica dos indicadores do painel: superfícies suaves em gradiente e um acento por
 * domínio (financeiro, vendas, clientes, pendências, estoque e alertas). Os tons escuros são
 * próprios para o grafite, não uma inversão dos claros.
 */
export type DashboardTone = "finance" | "sales" | "customers" | "pending" | "stock" | "alert";

export const dashboardPalettes: Record<Theme, Record<DashboardTone,
  { accent: string; tint: string }>> = {
  light: {
    finance: { accent: "#347B60", tint: "#E1F1E7" },
    sales: { accent: "#497DA8", tint: "#E1EDF8" },
    customers: { accent: "#8666AC", tint: "#ECE4F7" },
    pending: { accent: "#AA7937", tint: "#F7ECD6" },
    stock: { accent: "#348C92", tint: "#E0F1F1" },
    alert: { accent: "#B76060", tint: "#F8E7E7" },
  },
  dark: {
    finance: { accent: "#7FC79A", tint: "#1C2B23" },
    sales: { accent: "#8FB6EC", tint: "#1B2530" },
    customers: { accent: "#C3B4EC", tint: "#262033" },
    pending: { accent: "#E0B45C", tint: "#2E2718" },
    stock: { accent: "#6CC7CC", tint: "#17302F" },
    alert: { accent: "#F08A82", tint: "#301F1E" },
  },
};

/**
 * Série categórica dos gráficos, em ordem fixa e validadas para daltonismo e contraste nos dois
 * temas (os acentos dos cartões não formam uma série categórica: tons vizinhos se confundem).
 * Nunca gerar cor por índice além do fim da lista: a 7ª categoria entra como "Outras".
 */
export const chartPalettes: Record<Theme, readonly string[]> = {
  light: ["#2F6BA8", "#C07A1E", "#007B43", "#7E4FB0", "#C24B4B", "#00879B"],
  dark: ["#609AE8", "#C08F3C", "#37B07A", "#9E7FDC", "#DE6E64", "#28A8BA"],
};

/**
 * Paleta semântica do mapa de mesas: superfícies suaves (nunca saturadas em áreas grandes) e um
 * destaque por situação. O texto e o ícone acompanham a cor, então a leitura não depende dela.
 */
export type SalonStateKey = "free" | "occupied" | "call" | "ready" | "bill" | "pending";

export const salonStatePalettes: Record<Theme, Record<SalonStateKey,
  { background: string; accent: string }>> = {
  light: {
    free: { background: "#E4F1E9", accent: "#47866A" },
    occupied: { background: "#E6EEF8", accent: "#527AA8" },
    call: { background: "#FAF0DC", accent: "#B2873D" },
    ready: { background: "#E0F1F1", accent: "#348C92" },
    bill: { background: "#EEE7F7", accent: "#8565AA" },
    pending: { background: "#F8E7E7", accent: "#B76060" },
  },
  dark: {
    free: { background: "#1D2C25", accent: "#7FC79A" },
    occupied: { background: "#1B2530", accent: "#8FB6EC" },
    call: { background: "#2E2718", accent: "#E0B45C" },
    ready: { background: "#17302F", accent: "#6CC7CC" },
    bill: { background: "#262033", accent: "#C3B4EC" },
    pending: { background: "#301F1E", accent: "#F08A82" },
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
