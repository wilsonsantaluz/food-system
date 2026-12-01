import { useCallback, useEffect, useState } from "react";
import { nextTheme, readTheme, saveTheme, themeKey } from "./preference";
import type { Theme } from "./preference";

/**
 * Preferência de tema do dispositivo (só a preferência fica no localStorage).
 * Sem preferência salva, segue o tema do sistema operacional.
 */
export function useThemePreference(): [Theme, () => void] {
  const [theme, setTheme] = useState<Theme>(() => initialTheme());
  useEffect(() => { document.documentElement.dataset.theme = theme; }, [theme]);
  const toggle = useCallback(() => setTheme(current => {
    const value = nextTheme(current);
    try { saveTheme(window.localStorage, value); } catch { /* preferência opcional */ }
    return value;
  }), []);
  return [theme, toggle];
}

function initialTheme(): Theme {
  if (typeof window === "undefined") return "light";
  try {
    if (window.localStorage.getItem(themeKey) !== null) return readTheme(window.localStorage);
  } catch { /* armazenamento bloqueado */ }
  return window.matchMedia?.("(prefers-color-scheme: dark)").matches ? "dark" : "light";
}
