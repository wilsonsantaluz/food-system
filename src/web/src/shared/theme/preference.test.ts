import { describe, expect, it } from "vitest";
import { nextTheme, readTheme, saveTheme, themeKey } from "./preference";
describe("theme preference", () => {
  it("defaults to light for absent or invalid preferences", () => {
    expect(readTheme({ getItem: () => null })).toBe("light");
    expect(readTheme({ getItem: () => "invalid" })).toBe("light");
  });
  it("toggles and restores the saved preference", () => {
    const values = new Map<string, string>();
    const storage = { getItem: (key: string) => values.get(key) ?? null,
      setItem: (key: string, value: string) => { values.set(key, value); } };
    saveTheme(storage, nextTheme(readTheme(storage)));
    expect(values.get(themeKey)).toBe("dark");
    expect(readTheme(storage)).toBe("dark");
    expect(nextTheme(readTheme(storage))).toBe("light");
  });
  it("surfaces storage failures to the caller", () => {
    expect(() => saveTheme({ setItem: () => { throw new Error("denied"); } }, "dark")).toThrow("denied");
    expect(() => readTheme({ getItem: () => { throw new Error("denied"); } })).toThrow("denied");
  });
});
