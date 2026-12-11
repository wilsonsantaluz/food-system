import { describe, expect, it } from "vitest";
import { apiNavigationDenylist, pwaOptions } from "./config";

const denied = (path: string) => apiNavigationDenylist.some(pattern => pattern.test(path));

describe("PWA configuration", () => {
  it("installs as a standalone landscape app that starts on the tablet route", () => {
    const manifest = pwaOptions.manifest;
    if (!manifest) throw new Error("manifest ausente");
    expect(manifest.start_url).toBe("/tablet");
    expect(manifest.display).toBe("standalone");
    expect(manifest.orientation).toBe("landscape");
    expect(manifest.icons?.map(icon => `${icon.sizes}:${icon.purpose}`))
      .toEqual(["192x192:any", "512x512:any", "512x512:maskable"]);
  });
  it("keeps API and health routes out of the navigation fallback", () => {
    expect(pwaOptions.workbox?.navigateFallbackDenylist).toBe(apiNavigationDenylist);
    expect(denied("/v1/tablet/terminal")).toBe(true);
    expect(denied("/v1")).toBe(true);
    expect(denied("/health")).toBe(true);
    expect(denied("/setup")).toBe(true);
    expect(denied("/setup/rhemalice-food-ca.mobileconfig")).toBe(true);
    expect(denied("/setup?platform=ipad&step=2")).toBe(true);
    expect(denied("/setupx")).toBe(false);
    expect(denied("/tablet/menu")).toBe(false);
    expect(denied("/admin")).toBe(false);
  });
  it("never caches API responses and waits for the app to apply updates", () => {
    expect(pwaOptions.workbox?.runtimeCaching).toEqual([]);
    expect(pwaOptions.workbox?.globPatterns?.join()).not.toMatch(/json|v1/);
    expect(pwaOptions.workbox?.skipWaiting).toBe(false);
    expect(pwaOptions.workbox?.clientsClaim).toBe(false);
    expect(pwaOptions.registerType).toBe("prompt");
  });
});
