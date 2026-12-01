import { describe, expect, it } from "vitest";
import { idleBeforeUpdateMs, isActivityBusy, setActivityBusy, shouldApplyUpdate } from "./updatePolicy";

describe("PWA update policy", () => {
  const base = { available: true, paired: true, busy: false, idleMs: idleBeforeUpdateMs };

  it("applies right away on an unpaired tablet (nobody is being served)", () => {
    expect(shouldApplyUpdate({ ...base, paired: false, idleMs: 0 })).toBe(true);
  });
  it("waits for an idle screen while paired, so a consumer is never interrupted", () => {
    expect(shouldApplyUpdate({ ...base, idleMs: idleBeforeUpdateMs - 1 })).toBe(false);
    expect(shouldApplyUpdate(base)).toBe(true);
  });
  it("defers while any activity (pairing, cart, order submission) is in progress", () => {
    expect(shouldApplyUpdate({ ...base, busy: true })).toBe(false);
    expect(shouldApplyUpdate({ ...base, paired: false, busy: true })).toBe(false);
    expect(shouldApplyUpdate({ ...base, available: false })).toBe(false);
  });
  it("tracks activities by key", () => {
    setActivityBusy("submit", true);
    setActivityBusy("cart", true);
    setActivityBusy("submit", false);
    expect(isActivityBusy()).toBe(true);
    setActivityBusy("cart", false);
    expect(isActivityBusy()).toBe(false);
  });
});
