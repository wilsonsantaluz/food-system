import { createTheme } from "@mui/material/styles";
import type { Theme as MuiTheme } from "@mui/material/styles";
import type { Theme } from "./preference";
import { palettes, radius, touch, typography } from "./tokens";

/** Sombras suaves da identidade Sage; nada de elevação dura do Material padrão. */
export const softShadow = "0 18px 44px -28px rgba(16, 38, 29, 0.55)";
const cardShadow = "0 1px 2px rgba(16, 38, 29, 0.05), 0 12px 32px -22px rgba(16, 38, 29, 0.45)";

/** Textura discreta aplicada ao fundo: dois brilhos muito leves, sem imagem externa. */
function backgroundTexture(mode: Theme): string {
  return mode === "light"
    ? "radial-gradient(circle at 12% 8%, rgba(143, 166, 140, 0.16), transparent 42%)," +
      " radial-gradient(circle at 88% 0%, rgba(191, 162, 106, 0.13), transparent 38%)"
    : "radial-gradient(circle at 12% 8%, rgba(157, 191, 166, 0.12), transparent 45%)," +
      " radial-gradient(circle at 88% 0%, rgba(214, 188, 134, 0.09), transparent 40%)";
}

/** Tema Material UI derivado dos tokens; usado pelos apps de autoatendimento e operação. */
export function createAppTheme(mode: Theme): MuiTheme {
  const p = palettes[mode];
  return createTheme({
    palette: {
      mode,
      primary: { main: p.primary, contrastText: p.onPrimary },
      secondary: { main: p.sage, contrastText: p.onPrimary },
      success: { main: p.success }, warning: { main: p.warning }, error: { main: p.danger },
      background: { default: p.background, paper: p.surface },
      text: { primary: p.text, secondary: p.textSecondary },
      divider: p.border,
    },
    shape: { borderRadius: radius.medium },
    typography: {
      fontFamily: typography.fontFamily,
      fontSize: typography.sizes.body - 2, // a escala do MUI parte de 14
      h1: { fontFamily: typography.headingFamily, fontSize: typography.sizes.display,
        fontWeight: typography.weights.regular, letterSpacing: "-0.01em" },
      h2: { fontFamily: typography.headingFamily, fontSize: typography.sizes.headline,
        fontWeight: typography.weights.regular, letterSpacing: "-0.01em" },
      h3: { fontFamily: typography.headingFamily, fontSize: typography.sizes.title,
        fontWeight: typography.weights.regular },
      h4: { fontFamily: typography.headingFamily, fontWeight: typography.weights.regular },
      button: { textTransform: "none", fontWeight: typography.weights.bold,
        fontSize: typography.sizes.bodyLarge - 1, letterSpacing: "0.01em" },
      overline: { letterSpacing: typography.tracking.wide, fontWeight: typography.weights.bold },
    },
    components: {
      MuiCssBaseline: {
        styleOverrides: {
          body: {
            backgroundImage: backgroundTexture(mode),
            backgroundAttachment: "fixed",
            color: p.text,
          },
          "::selection": { backgroundColor: p.champagne, color: mode === "light" ? p.text : "#10201a" },
        },
      },
      MuiButton: {
        styleOverrides: {
          root: {
            minHeight: touch.comfortable, borderRadius: radius.medium, paddingInline: 22,
            boxShadow: "none",
          },
          containedPrimary: {
            boxShadow: "0 12px 26px -16px rgba(16, 38, 29, 0.75)",
            "&:hover": { boxShadow: "0 16px 32px -16px rgba(16, 38, 29, 0.85)" },
          },
          outlined: { borderColor: p.border },
        },
      },
      MuiIconButton: {
        styleOverrides: { root: { minWidth: touch.minimum, minHeight: touch.minimum } },
      },
      MuiCard: {
        styleOverrides: {
          root: {
            borderRadius: radius.large, border: `1px solid ${p.border}`, boxShadow: cardShadow,
            backgroundImage: "none",
          },
        },
      },
      MuiPaper: {
        styleOverrides: {
          root: { backgroundImage: "none" },
          rounded: { borderRadius: radius.large },
          outlined: { borderColor: p.border },
          elevation1: { boxShadow: cardShadow },
        },
      },
      MuiAppBar: {
        styleOverrides: {
          root: { boxShadow: "none", backgroundImage: "none",
            borderBottom: `1px solid ${p.border}` },
        },
      },
      MuiOutlinedInput: {
        styleOverrides: {
          root: {
            minHeight: touch.minimum,
            borderRadius: radius.medium,
            backgroundColor: mode === "light" ? "#fffdf7cc" : `${p.surfaceSecondary}b3`,
            "& .MuiOutlinedInput-input": { padding: "12px 14px" },
            "& fieldset": { borderColor: p.border },
            "&:hover fieldset": { borderColor: p.sage },
            "&.Mui-focused fieldset": { borderColor: p.primary, borderWidth: 1.5 },
          },
        },
      },
      MuiChip: {
        styleOverrides: {
          root: { borderRadius: radius.pill, fontWeight: typography.weights.medium },
          outlined: { borderColor: p.border },
        },
      },
      MuiDialog: {
        styleOverrides: {
          paper: {
            borderRadius: radius.large, border: `1px solid ${p.border}`, boxShadow: softShadow,
            maxHeight: "calc(100dvh - 32px)",
            "&.MuiDialog-paperFullScreen": { maxHeight: "100dvh" },
          },
        },
      },
      MuiTooltip: {
        styleOverrides: {
          tooltip: { borderRadius: radius.small, fontSize: typography.sizes.caption,
            backgroundColor: mode === "light" ? "#20302a" : "#f2efe7",
            color: mode === "light" ? "#f6f2e9" : "#10201a" },
        },
      },
      MuiTab: { styleOverrides: { root: { textTransform: "none",
        fontWeight: typography.weights.medium } } },
      MuiBottomNavigationAction: {
        styleOverrides: { root: { minHeight: touch.comfortable } },
      },
      MuiTableCell: {
        styleOverrides: { head: { fontWeight: typography.weights.bold, color: p.textSecondary } },
      },
      MuiAlert: {
        styleOverrides: { root: { borderRadius: radius.medium, border: `1px solid ${p.border}` } },
      },
    },
  });
}
