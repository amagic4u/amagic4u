import { describe, expect, it } from "vitest";
import { makeTestWorld, runScript } from "../../src/game/testkit";
import { aimFacing } from "../../src/game/combat";
import type { CombatEvent } from "../../src/game/combat";

const hits = (ev: CombatEvent[]) => ev.filter((e) => e.type === "hit");
const swings = (ev: CombatEvent[]) => ev.filter((e): e is Extract<CombatEvent, { type: "swing" }> => e.type === "swing");
const yawOf = (x: number, z: number) => Math.atan2(x, z);

// Priority contract (STEP 2 kept): stick > 0.2, else soft-lock target, else keep facing.
describe("aimFacing priority (direct)", () => {
  it("stick + target present: stick wins", () => {
    const w = makeTestWorld([["d", "dummy", 0, 2]]);
    aimFacing(w, 1, 0);
    expect(w.player.ch.yaw).toBeCloseTo(yawOf(1, 0), 12);
  });
  it("stick opposite to target: stick wins", () => {
    const w = makeTestWorld([["d", "dummy", 0, 2]]);
    aimFacing(w, 0, -1);
    expect(Math.abs(w.player.ch.yaw)).toBeCloseTo(Math.PI, 12);
  });
  it("stick at or below 0.2 counts as no stick: target wins", () => {
    const w = makeTestWorld([["d", "dummy", 2, 0]]);
    aimFacing(w, 0, 0.2);
    expect(w.player.ch.yaw).toBeCloseTo(Math.PI / 2, 12);
  });
  it("no stick + target: nearest target (multiple targets)", () => {
    const w = makeTestWorld([["far", "dummy", 3, 0], ["near", "dummy", 0, 1.6]]);
    aimFacing(w, 0, 0);
    expect(w.player.ch.yaw).toBeCloseTo(0, 12);
  });
  it("no stick + no target (or out of SOFT_LOCK_RANGE): facing kept", () => {
    const w = makeTestWorld([["far", "dummy", 0, 30]]);
    w.player.ch.yaw = 1.1;
    aimFacing(w, 0, 0);
    expect(w.player.ch.yaw).toBe(1.1);
  });
  it("aim does not touch position or the move vector", () => {
    const w = makeTestWorld([["d", "dummy", 0, 2]]);
    const before = { x: w.player.ch.x, y: w.player.ch.y, z: w.player.ch.z, vx: w.player.ch.vx, vz: w.player.ch.vz };
    aimFacing(w, 0, -1);
    const c = w.player.ch;
    expect({ x: c.x, y: c.y, z: c.z, vx: c.vx, vz: c.vz }).toEqual(before);
  });
});

describe.each([30, 60] as const)("aim in combat @%iHz", (hz) => {
  it("standing + stick + target: attack-start facing is the stick direction, not the target direction", () => {
    const w = makeTestWorld([["d", "dummy", 0, 1.8]]);
    runScript(w, hz, 1 / hz, { attackAt: [0], move: [1, 0] });
    expect(w.player.action).toBe("light");
    expect(w.player.ch.yaw).toBeCloseTo(Math.PI / 2, 6);
  });
  it("moving + stick toward target: hits", () => {
    const w = makeTestWorld([["d", "dummy", 0, 1.8]]);
    const r = runScript(w, hz, 0.6, { attackAt: [0], move: [0, 1] });
    expect(hits(r.events).length).toBe(1);
  });
  it("stick opposite to target: attack goes the stick way and misses", () => {
    const w = makeTestWorld([["d", "dummy", 0, 1.8]]);
    const r = runScript(w, hz, 0.6, { attackAt: [0], move: [0, -1] });
    expect(hits(r.events).length).toBe(0);
    expect(r.events.some((e) => e.type === "miss" && e.move === "L1")).toBe(true);
  });
  it("no stick + target: attack aims at the target and hits (standing, target to the side)", () => {
    const w = makeTestWorld([["d", "dummy", 1.5, 0]]);
    const r = runScript(w, hz, 0.6, { attackAt: [0] });
    expect(hits(r.events).length).toBe(1);
  });
  it("no stick + no target: facing kept", () => {
    const w = makeTestWorld([]);
    w.player.ch.yaw = 1.1;
    runScript(w, hz, 0.05, { attackAt: [0] });
    expect(w.player.ch.yaw).toBeCloseTo(1.1, 6);
  });
  it("move input object is not mutated; aim does not change the stick vector", () => {
    const w = makeTestWorld([["d", "dummy", 0, 3]]);
    const mv: [number, number] = [0, -1];
    runScript(w, hz, 0.3, { attackAt: [0], move: mv });
    expect(mv).toEqual([0, -1]);
  });
  it("auto aim (no stick) leaves lateral position untouched", () => {
    const w = makeTestWorld([["d", "dummy", 0, 3]]);
    const x0 = w.player.ch.x;
    runScript(w, hz, 0.4, { attackAt: [0] });
    expect(w.player.ch.x).toBeCloseTo(x0, 9);
  });
  it("dash keeps its movement-direction rule, then the attack uses the same priority", () => {
    const w = makeTestWorld([["d", "dummy", 0, 6]]);
    const r = runScript(w, hz, 0.3, { dashAt: [0], move: [1, 0] });
    expect(r.events.some((e) => e.type === "dash")).toBe(true);
    expect(w.player.ch.x).toBeGreaterThan(0.5);
    const w2 = makeTestWorld([["d", "dummy", 0, 1.8]]);
    const r2 = runScript(w2, hz, 0.8, { dashAt: [0], attackAt: [0.35] });
    expect(swings(r2.events).length).toBeGreaterThanOrEqual(1);
  });
  it("4-hit combo, heavy and Storm Breaker follow the same priority (stick toward target hits, stick away misses)", () => {
    const toward = makeTestWorld([["d", "dummy", 0, 1.8]]);
    const r = runScript(toward, hz, 2, { attackAt: [0, 0.15, 0.35, 0.6], move: [0, 1] });
    expect(swings(r.events).map((e) => e.move)).toEqual(["L1", "L2", "L3", "L4"]);
    expect(hits(r.events).length).toBeGreaterThanOrEqual(1);
    const wh = makeTestWorld([["d", "dummy", 0, 2.4]]);
    expect(hits(runScript(wh, hz, 1.5, { heavyHold: [[0, 0.1]], move: [0, 1] }).events).length).toBeGreaterThanOrEqual(1);
    const ws = makeTestWorld([["d", "dummy", 0, 2.4]]);
    expect(hits(runScript(ws, hz, 1.5, { skillAt: [0], move: [0, 1] }).events).length).toBeGreaterThanOrEqual(1);
    const away = makeTestWorld([["d", "dummy", 0, 2.4]]);
    expect(hits(runScript(away, hz, 1.5, { heavyHold: [[0, 0.1]], move: [0, -1] }).events).length).toBe(0);
  });
});
