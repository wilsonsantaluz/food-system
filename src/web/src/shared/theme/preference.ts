export type Theme = "light" | "dark";
export const themeKey = "rhemalice-food.theme";
type ThemeStorage = Pick<Storage, "getItem" | "setItem">;
export function readTheme(storage: Pick<ThemeStorage, "getItem">): Theme {
  return storage.getItem(themeKey) === "dark" ? "dark" : "light";
}
export function nextTheme(theme: Theme): Theme { return theme === "light" ? "dark" : "light"; }
export function saveTheme(storage: Pick<ThemeStorage, "setItem">, theme: Theme) {
  storage.setItem(themeKey, theme);
}
