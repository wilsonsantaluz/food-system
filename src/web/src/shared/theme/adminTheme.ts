import { createTheme } from "@mui/material/styles";
import type { Theme as MuiTheme } from "@mui/material/styles";
import type { Theme } from "./preference";
import { adminDensity, adminPalettes } from "./tokens";

/**
 * Família tipográfica do console: sans-serif profissional, sem CDN (a rede do restaurante
 * pode ficar offline). Inter é usada quando instalada no equipamento; senão a pilha do
 * sistema. A serifa institucional do login/menu não é aplicada ao administrativo.
 */
export const adminFontFamily =
  'Inter, system-ui, -apple-system, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif';

const d = adminDensity;

/**
 * Tema compacto do console administrativo. Mesma estrutura do tema compartilhado, mas com a
 * paleta neutra aprovada e a densidade de ERP desktop (13–14 px, linhas de 42 px, campos de
 * 38 px, botões de 34 px, raio de 8 px). Login, tablet e menu continuam usando createAppTheme.
 */
export function createAdminTheme(mode: Theme): MuiTheme {
  const p = adminPalettes[mode];
  return createTheme({
    palette: {
      mode,
      primary: { main: p.primary, contrastText: p.onPrimary },
      secondary: { main: p.textSecondary, contrastText: p.surface },
      success: { main: p.success },
      warning: { main: p.warning },
      error: { main: p.danger },
      background: { default: p.background, paper: p.surface },
      text: { primary: p.text, secondary: p.textSecondary },
      divider: p.border,
      action: {
        hover: p.hover,
        selected: p.primarySoft,
        active: p.textSecondary,
      },
    },
    shape: { borderRadius: d.radius },
    typography: {
      fontFamily: adminFontFamily,
      fontSize: d.fontSize,
      h1: { fontSize: d.titleSize, fontWeight: 600, lineHeight: 1.25, letterSpacing: "-0.01em" },
      h2: { fontSize: 20, fontWeight: 600, lineHeight: 1.3 },
      h3: { fontSize: 17, fontWeight: 600, lineHeight: 1.35 },
      h4: { fontSize: 15, fontWeight: 600, lineHeight: 1.4 },
      h5: { fontSize: 14, fontWeight: 600 },
      h6: { fontSize: 13.5, fontWeight: 600 },
      body1: { fontSize: d.fontSize },
      body2: { fontSize: 12.5 },
      button: { textTransform: "none", fontWeight: 600, fontSize: 13, letterSpacing: 0 },
      caption: { fontSize: 11.5 },
      overline: { fontSize: 11, fontWeight: 600, letterSpacing: "0.06em" },
    },
    components: {
      MuiCssBaseline: {
        styleOverrides: {
          body: { backgroundColor: p.background, color: p.text },
          "::selection": { backgroundColor: p.primarySoft, color: p.text },
        },
      },
      MuiButton: {
        defaultProps: { disableElevation: true },
        styleOverrides: {
          root: {
            minHeight: d.buttonHeight,
            borderRadius: d.radius,
            paddingInline: 14,
            fontSize: 13,
            lineHeight: 1.2,
          },
          sizeSmall: { minHeight: 28, paddingInline: 10, fontSize: 12.5 },
          outlined: { borderColor: p.border },
        },
      },
      MuiIconButton: {
        styleOverrides: {
          root: { borderRadius: d.radius, padding: 6 },
          sizeSmall: { padding: 4 },
        },
      },
      MuiCard: {
        styleOverrides: {
          root: {
            borderRadius: d.radius,
            border: `1px solid ${p.border}`,
            boxShadow: "none",
            backgroundImage: "none",
          },
        },
      },
      MuiPaper: {
        styleOverrides: {
          root: { backgroundImage: "none" },
          rounded: { borderRadius: d.radius },
          outlined: { borderColor: p.border },
        },
      },
      MuiAppBar: {
        styleOverrides: {
          root: {
            boxShadow: "none",
            backgroundImage: "none",
            backgroundColor: p.surface,
            color: p.text,
            borderBottom: `1px solid ${p.border}`,
          },
        },
      },
      MuiOutlinedInput: {
        styleOverrides: {
          root: {
            borderRadius: d.radius,
            minHeight: d.fieldHeight,
            backgroundColor: p.surface,
            fontSize: d.fontSize,
            "& fieldset": { borderColor: p.border },
            "&:hover fieldset": { borderColor: p.textSecondary },
            "&.Mui-focused fieldset": { borderColor: p.primary, borderWidth: 1 },
          },
          input: {
            padding: "9px 12px",
            height: "auto",
            boxSizing: "border-box",
            "&::placeholder": { opacity: 0.7 },
          },
          inputSizeSmall: { padding: "7px 10px" },
        },
      },
      MuiInputLabel: {
        styleOverrides: { root: { fontSize: d.fontSize }, sizeSmall: { fontSize: 13 } },
      },
      MuiSelect: {
        styleOverrides: { select: { minHeight: "unset", display: "flex", alignItems: "center" } },
      },
      MuiTableCell: {
        styleOverrides: {
          root: { fontSize: d.fontSize, padding: "8px 12px", borderColor: p.border },
          head: {
            fontSize: 12,
            fontWeight: 600,
            color: p.textSecondary,
            backgroundColor: p.surfaceSecondary,
            whiteSpace: "nowrap",
          },
          sizeSmall: { padding: "6px 10px" },
        },
      },
      MuiChip: {
        styleOverrides: {
          root: { borderRadius: 6, fontWeight: 500, fontSize: 12 },
          outlined: { borderColor: p.border },
        },
      },
      MuiDialog: {
        styleOverrides: {
          paper: {
            borderRadius: 10,
            border: `1px solid ${p.border}`,
            boxShadow: "0 24px 64px -24px rgba(0, 0, 0, 0.45)",
          },
        },
      },
      MuiDialogTitle: {
        styleOverrides: { root: { fontSize: 17, fontWeight: 600, padding: "18px 22px 6px" } },
      },
      MuiDialogContent: {
        styleOverrides: { root: { padding: "10px 22px" } },
      },
      MuiDialogActions: {
        styleOverrides: { root: { padding: "12px 22px 18px", gap: 8 } },
      },
      MuiTooltip: {
        styleOverrides: {
          tooltip: {
            borderRadius: 6,
            fontSize: 11.5,
            padding: "5px 8px",
            backgroundColor: mode === "light" ? "#25312B" : "#E6E9E7",
            color: mode === "light" ? "#FFFFFF" : "#181B1E",
          },
        },
      },
      MuiTab: {
        styleOverrides: {
          root: {
            textTransform: "none",
            fontWeight: 500,
            fontSize: 13,
            minHeight: d.tabHeight,
            minWidth: 0,
            paddingInline: 14,
            "&.Mui-selected": { fontWeight: 600 },
          },
        },
      },
      MuiTabs: {
        styleOverrides: { root: { minHeight: d.tabHeight } },
      },
      MuiAlert: {
        styleOverrides: {
          root: { borderRadius: d.radius, border: `1px solid ${p.border}`, fontSize: 13 },
          standardError: { backgroundColor: mode === "light" ? "#FCEDEC" : "#3A2220" },
        },
      },
      MuiMenu: {
        styleOverrides: { paper: { border: `1px solid ${p.border}`, borderRadius: d.radius } },
      },
      MuiMenuItem: {
        styleOverrides: { root: { fontSize: 13, minHeight: 34 } },
      },
      MuiListItemButton: {
        styleOverrides: { root: { borderRadius: 6 } },
      },
      MuiAvatar: {
        styleOverrides: { root: { fontSize: 13, fontWeight: 600 } },
      },
      MuiSkeleton: {
        styleOverrides: { root: { borderRadius: 6 } },
      },
      MuiTablePagination: {
        styleOverrides: {
          root: { fontSize: 12.5 },
          toolbar: { minHeight: 44 },
          selectLabel: { fontSize: 12.5 },
          displayedRows: { fontSize: 12.5 },
        },
      },
    },
  });
}
