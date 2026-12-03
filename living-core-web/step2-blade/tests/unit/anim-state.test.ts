import { describe, expect, it } from "vitest";
import { makeTestWorld, runScript } from "../../src/game/testkit";

const seq = (clips: string[]) => clips.filter((c, i) => i === 0 || c !== clips[i - 1]);

describe.each([30, 60])("locomotion animation states @%iHz", (hz) => {
  it("Idle -> Start -> Run -> Stop -> Idle", () => {
    const w = makeTestWorld([]);
    const r = runScript(w, hz, 2.5, (t) => ({ move: t < 1 ? [0, 1] : [0, 0] }));
    expect(seq(r.anim.map((a) => a.clip))).toEqual(["Start", "Run", "Stop", "Idle"]);
  });

  it("partial stick gives Walk", () => {
    const w = makeTestWorld([]);
    const r = runScript(w, hz, 1, { move: [0, 0.4] });
    expect(r.anim.at(-1)!.clip).toBe("Walk");
  });

  it("Jump -> Fall -> Land -> Idle", () => {
    const w = makeTestWorld([]);
    const r = runScript(w, hz, 1.2, { jumpAt: [0.1] });
    expect(seq(r.anim.map((a) => a.clip))).toEqual(["Idle", "Jump", "Fall", "Land", "Idle"]);
  });

  it("reversing direction at speed plays Turn", () => {
    const w = makeTestWorld([]);
    const r = runScript(w, hz, 1.5, (t) => ({ move: t < 0.8 ? [0, 1] : [0, -1] }));
    expect(seq(r.anim.map((a) => a.clip))).toContain("Turn");
  });

  it("Dash and attack clips are driven by action time", () => {
    const w = makeTestWorld([]);
    const r = runScript(w, hz, 0.6, { dashAt: [0] });
    const d = r.anim.filter((a) => a.clip === "Dash");
    expect(d.length).toBeGreaterThan(0);
    d.forEach((a, i) => expect(a.t).toBeCloseTo((i + 1) / hz, 6));
  });
});
