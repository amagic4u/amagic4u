/**
 * STEP 3-A final aim policy (G1 rev6 F-26 / W11, approved plan A):
 * 1. move input never changes aimYaw  2. at attack start the nearest living target inside SOFT_LOCK_RANGE decides the aim
 * 3. no target -> the current facing (ch.yaw)  4. the attack direction is fixed after it starts
 * 5. dash keeps its move-direction rule and does not touch aimYaw  6. SOFT_LOCK_RANGE stays 4.
 * The superseded STEP 2 stick-priority contract is recorded in docs/step3/01-legacy-step2-aim-contract.md.
 */
import { describe, expect, it } from "vitest";
import { DASH } from "../../src/game/moves";
import { makeTestWorld, runScript } from "../../src/game/testkit";
import { aimFacing, createPlayer, SOFT_LOCK_RANGE } from "../../src/game/combat";
import type { CombatEvent } from "../../src/game/combat";

const hits = (ev: CombatEvent[]) => ev.filter((e) => e.type === "hit");
const swings = (ev: CombatEvent[]) => ev.filter((e): e is Extract<CombatEvent, { type: "swing" }> => e.type === "swing");

describe("aimFacing (direct)", () => {
  it("SOFT_LOCK_RANGE stays 4", () => expect(SOFT_LOCK_RANGE).toBe(4));
  it("target present: aim = target direction; ch.yaw is composed to it", () => {
    const w = makeTestWorld([["d", "dummy", 2, 0]]);
    w.player.ch.yaw = 1.1;
    aimFacing(w);
    expect(w.player.aimYaw).toBeCloseTo(Math.PI / 2, 12);
    expect(w.player.ch.yaw).toBeCloseTo(Math.PI / 2, 12);
  });
  it("no target (or out of range, or dead): aim = current facing", () => {
    for (const w of [makeTestWorld([]), makeTestWorld([["far", "dummy", 0, 30]])]) {
      w.player.ch.yaw = 1.1;
      aimFacing(w);
      expect(w.player.aimYaw).toBeCloseTo(1.1, 12);
      expect(w.player.ch.yaw).toBeCloseTo(1.1, 12);
    }
    const w = makeTestWorld([["d", "dummy", 0, 2]]);
    w.targets[0]!.alive = false;
    w.player.ch.yaw = -0.4;
    aimFacing(w);
    expect(w.player.aimYaw).toBeCloseTo(-0.4, 12);
  });
  it("multiple targets: the nearest wins", () => {
    const w = makeTestWorld([["far", "dummy", 3, 0], ["near", "dummy", 0, 1.6]]);
    aimFacing(w);
    expect(w.player.aimYaw).toBeCloseTo(0, 12);
  });
  it("position and velocity are untouched", () => {
    const w = makeTestWorld([["d", "dummy", 0, 2]]);
    const c = w.player.ch;
    const before = [c.x, c.y, c.z, c.vx, c.vy, c.vz];
    aimFacing(w);
    expect([c.x, c.y, c.z, c.vx, c.vy, c.vz]).toEqual(before);
  });
  it("initial aimYaw equals the initial facing", () => {
    const p = createPlayer(0, 0, () => 0);
    expect(p.aimYaw).toBe(p.ch.yaw);
  });
});

describe.each([30, 60] as const)("aim policy in combat @%iHz", (hz) => {
  it("move input alone never changes aimYaw", () => {
    const w = makeTestWorld([["d", "dummy", 0, 6]]);
    const a0 = w.player.aimYaw;
    runScript(w, hz, 0.6, { move: [1, 0] });
    expect(w.player.aimYaw).toBe(a0);
    expect(w.player.ch.yaw).toBeGreaterThan(0.3); // facing did follow the stick
  });
  it("W9 item 9 scenario: target +X 1.6 m, stick toward (-X,+Z), attack -> aims at the target and hits", () => {
    const w = makeTestWorld([["d", "dummy", 1.6, 0]]);
    const r = runScript(w, hz, 0.7, { attackAt: [0], move: [-Math.SQRT1_2, Math.SQRT1_2] });
    expect(w.player.aimYaw).toBeCloseTo(Math.PI / 2, 6);
    expect(hits(r.events).length).toBe(1);
  });
  it("stick opposite to the target: still aims at the target and hits", () => {
    const w = makeTestWorld([["d", "dummy", 0, -1.6]]);
    const r = runScript(w, hz, 0.6, { attackAt: [0], move: [0, 1] });
    expect(hits(r.events).length).toBe(1);
  });
  it("no target: the attack uses the current facing, not the stick", () => {
    const w = makeTestWorld([]);
    w.player.ch.yaw = 1.1;
    runScript(w, hz, 1 / hz, { attackAt: [0], move: [-1, 0] });
    expect(w.player.action).toBe("light");
    expect(w.player.aimYaw).toBeCloseTo(1.1, 6);
    expect(w.player.ch.yaw).toBeCloseTo(1.1, 6);
  });
  it("target lost: next attack falls back to the facing at that time", () => {
    const w = makeTestWorld([["d", "dummy", 2, 0]]);
    w.targets[0]!.alive = false;
    w.player.ch.yaw = 0.3;
    runScript(w, hz, 1 / hz, { attackAt: [0] });
    expect(w.player.aimYaw).toBeCloseTo(0.3, 6);
  });
  it("direction is fixed after the attack starts (target moving away mid-swing does not turn it)", () => {
    const w = makeTestWorld([["d", "dummy", 0, 1.8]]);
    const yaws: number[] = [];
    runScript(w, hz, 0.25, (t) => {
      if (t > 0.05) w.targets[0]!.x = 3;
      yaws.push(w.player.ch.yaw);
      return { attackAt: [0], move: [1, 0] };
    });
    expect(w.player.action === "light" || w.player.action === "none").toBe(true);
    for (const y of yaws) expect(Math.abs(y)).toBeLessThan(1e-9);
    expect(w.player.aimYaw).toBeCloseTo(0, 9);
  });
  it("after the attack the body turns to the stick; aimYaw is independent", () => {
    const w = makeTestWorld([["d", "dummy", 0, 1.8]]);
    runScript(w, hz, 1.5, { attackAt: [0], move: [1, 0] });
    expect(w.player.aimYaw).toBeCloseTo(0, 9);
    expect(w.player.ch.yaw).toBeGreaterThan(1.2);
  });
  it("4-hit combo: every swing aims at the target while the stick points away", () => {
    const w = makeTestWorld([["d", "dummy", 0, 1.8]]);
    const r = runScript(w, hz, 2, { attackAt: [0, 0.15, 0.35, 0.6], move: [0, -1] });
    expect(swings(r.events).map((e) => e.move)).toEqual(["L1", "L2", "L3", "L4"]);
    expect(hits(r.events).length).toBeGreaterThanOrEqual(4);
  });
  it("heavy and Storm Breaker aim at the target while the stick points away", () => {
    const wh = makeTestWorld([["d", "dummy", 0, 2.4]]);
    expect(hits(runScript(wh, hz, 1.5, { heavyHold: [[0, 0.1]], move: [0, -1] }).events).length).toBeGreaterThanOrEqual(1);
    const ws = makeTestWorld([["d", "dummy", 0, 2.4]]);
    expect(hits(runScript(ws, hz, 1.5, { skillAt: [0], move: [0, -1] }).events).length).toBeGreaterThanOrEqual(1);
  });
  it("dash keeps its move-direction rule and does not change aimYaw", () => {
    const w = makeTestWorld([["d", "dummy", 0, 8]]);
    const a0 = w.player.aimYaw;
    const r = runScript(w, hz, 0.3, { dashAt: [0], move: [1, 0] });
    expect(r.events.some((e) => e.type === "dash")).toBe(true);
    expect(w.player.ch.x).toBeGreaterThan(0.5);
    expect(w.player.aimYaw).toBe(a0);
  });
  it("attack after a dash aims at a target near the landing point, not at the dash direction", () => {
    const d = DASH.speed * DASH.duration;
    const w = makeTestWorld([["d", "dummy", d, 1.8]]);
    const r = runScript(w, hz, 1.2, { dashAt: [0], attackAt: [0.5], move: [1, 0] });
    expect(swings(r.events).length).toBeGreaterThanOrEqual(1);
    expect(w.player.aimYaw).toBeLessThan(Math.PI / 2 - 0.3); // dash faced +X (pi/2); the target is mostly +Z
  });
});
