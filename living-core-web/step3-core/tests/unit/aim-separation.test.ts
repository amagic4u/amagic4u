import { describe, expect, it } from "vitest";
import { makeTestWorld, runScript } from "../../src/game/testkit";
import type { CombatEvent } from "../../src/game/combat";

const hits = (ev: CombatEvent[]) => ev.filter((e) => e.type === "hit");
const swings = (ev: CombatEvent[]) => ev.filter((e): e is Extract<CombatEvent, { type: "swing" }> => e.type === "swing");

describe.each([30, 60] as const)("aim separation (STEP 3-A) @%iHz", (hz) => {
  it("standing still: attacks the soft-locked target", () => {
    const w = makeTestWorld([["d", "dummy", 1.5, 0]]);
    const r = runScript(w, hz, 0.6, { attackAt: [0] });
    expect(hits(r.events).length).toBe(1);
  });
  it("moving away from the target: attack aims at the target, not the move direction (W9 item 9)", () => {
    const w = makeTestWorld([["d", "dummy", 0, 1.8]]);
    const r = runScript(w, hz, 0.6, { attackAt: [0], move: [0, -1] });
    expect(hits(r.events).length).toBe(1);
  });
  it("auto aim does not mutate the move input", () => {
    const w = makeTestWorld([["d", "dummy", 0, 3]]);
    const mv: [number, number] = [0, -1];
    runScript(w, hz, 0.3, { attackAt: [0], move: mv });
    expect(mv).toEqual([0, -1]);
  });
  it("no target: stick direction is used; no stick keeps facing", () => {
    const w = makeTestWorld([]);
    w.player.ch.yaw = 0;
    runScript(w, hz, 0.05, { attackAt: [0], move: [1, 0] });
    expect(w.player.ch.yaw).toBeCloseTo(Math.PI / 2, 6);
    const w2 = makeTestWorld([]);
    w2.player.ch.yaw = 1.1;
    runScript(w2, hz, 0.05, { attackAt: [0] });
    expect(w2.player.ch.yaw).toBeCloseTo(1.1, 6);
  });
  it("multiple targets: the nearest is aimed at", () => {
    const w = makeTestWorld([["far", "dummy", 3, 0], ["near", "dummy", 0, 1.6]]);
    const r = runScript(w, hz, 0.6, { attackAt: [0], move: [-1, 0] });
    const h = hits(r.events);
    expect(h.length).toBe(1);
    expect(w.targets.find((t) => t.id === "near")!.hp).toBeLessThan(120);
    expect(w.targets.find((t) => t.id === "far")!.hp).toBe(120);
  });
  it("4-hit combo while moving opposite to the target", () => {
    const w = makeTestWorld([["d", "dummy", 0, 1.8]]);
    const r = runScript(w, hz, 2, { attackAt: [0, 0.15, 0.35, 0.6], move: [0, -1] });
    expect(swings(r.events).map((e) => e.move)).toEqual(["L1", "L2", "L3", "L4"]);
    expect(hits(r.events).length).toBeGreaterThanOrEqual(1);
  });
  it("heavy and storm hit the target while the stick points away", () => {
    const w = makeTestWorld([["d", "dummy", 0, 2.4]]);
    const r = runScript(w, hz, 1.5, { heavyHold: [[0, 0.1]], move: [0, -1] });
    expect(hits(r.events).length).toBeGreaterThanOrEqual(1);
    const w2 = makeTestWorld([["d", "dummy", 0, 2.4]]);
    const r2 = runScript(w2, hz, 1.5, { skillAt: [0], move: [0, -1] });
    expect(hits(r2.events).length).toBeGreaterThanOrEqual(1);
  });
});
