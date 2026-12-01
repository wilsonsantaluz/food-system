import { createTheme } from "@mui/material/styles";
import type { Theme as MuiTheme } from "@mui/material/styles";
import type { Theme } from "./preference";
import { palettes, radius, touch, typography } from "./tokens";

/** Tema Material UI derivado dos tokens; usado pelos apps de autoatendimento. */
export function createAppTheme(mode: Theme): MuiTheme {
  const p = palettes[mode];
  return createTheme({
    palette: {
      mode,
      primary: { main: p.primary, contrastText: p.onPrimary },
      secondary: { main: p.accent },
      success: { main: p.success }, warning: { main: p.warning }, error: { main: p.danger },
      background: { default: p.background, paper: p.surface },
      text: { primary: p.text, secondary: p.textSecondary },
      divider: p.border,
    },
    shape: { borderRadius: radius.medium },
    typography: {
      fontFamily: typography.fontFamily,
      fontSize: typography.sizes.body - 2, // a escala do MUI parte de 14
      h1: { fontSize: typography.sizes.display, fontWeight: typography.weights.bold },
      h2: { fontSize: typography.sizes.headline, fontWeight: typography.weights.bold },
      h3: { fontSize: typography.sizes.title, fontWeight: typography.weights.bold },
      button: { textTransform: "none", fontWeight: typography.weights.medium, fontSize: typography.sizes.bodyLarge - 1 },
    },
    components: {
      MuiButton: { styleOverrides: { root: { minHeight: touch.comfortable, borderRadius: radius.medium, paddingInline: 20 } } },
      MuiIconButton: { styleOverrides: { root: { minWidth: touch.minimum, minHeight: touch.minimum } } },
      MuiCard: { styleOverrides: { root: { borderRadius: radius.large } } },
      MuiBottomNavigationAction: { styleOverrides: { root: { minHeight: touch.comfortable } } },
    },
  });
}
