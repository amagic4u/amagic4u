import { describe, expect, it } from "vitest";
import { MOVES, HEAVY, STORM_COOLDOWN, DASH, heavyDamage } from "../../src/game/moves";
import { makeTestWorld, runScript } from "../../src/game/testkit";
import type { CombatEvent } from "../../src/game/combat";

const RATES = [30, 60] as const;
const hits = (ev: CombatEvent[]) => ev.filter((e): e is Extract<CombatEvent, { type: "hit" }> => e.type === "hit");
const swings = (ev: CombatEvent[]) => ev.filter((e): e is Extract<CombatEvent, { type: "swing" }> => e.type === "swing");

describe.each(RATES)("BLADE combat @%iHz", (hz) => {
  it("4-hit combo: L1 -> L2 -> L3 -> L4, one hit each, exact damage", () => {
    const w = makeTestWorld([["d", "dummy", 0, 1.8]]);
    const r = runScript(w, hz, 2, { attackAt: [0, 0.15, 0.35, 0.6] });
    expect(swings(r.events).map((e) => e.move)).toEqual(["L1", "L2", "L3", "L4"]);
    expect(hits(r.events).map((e) => [e.move, e.damage])).toEqual([
      ["L1", 10],
      ["L2", 10],
      ["L3", 14],
      ["L4", 22],
    ]);
    expect(r.events.filter((e) => e.type === "combo4")).toHaveLength(1);
    expect(w.targets[0]!.hp).toBe(120 - 56);
    expect(w.player.stats.misses).toBe(0);
  });

  it("each hit lands inside its move's active window (sim time since swing start)", () => {
    const w = makeTestWorld([["d", "dummy", 0, 1.8]]);
    const r = runScript(w, hz, 2, { attackAt: [0, 0.15, 0.35, 0.6] });
    for (const h of hits(r.events)) {
      const a = r.anim.find((s) => Math.abs(s.time - h.time) < 1e-9)!;
      const win = MOVES[h.move].windows[h.window]!;
      expect(a.clip).toBe(MOVES[h.move].clip);
      // clip-local time at the hit step is within [start, end + one step]
      expect(a.t).toBeGreaterThanOrEqual(win.start - 1e-9);
      expect(a.t).toBeLessThanOrEqual(win.end + 1 / hz + 1e-9);
    }
  });

  it("combo resets to L1 after the link window; mashing never exceeds L4", () => {
    const w = makeTestWorld([]);
    const r = runScript(w, hz, 1.5, { attackAt: [0, 1.0] });
    expect(swings(r.events).map((e) => e.move)).toEqual(["L1", "L1"]);
    const w2 = makeTestWorld([]);
    const mash = Array.from({ length: 30 }, (_, i) => i * 0.1);
    const r2 = runScript(w2, hz, 3.2, { attackAt: mash });
    const seq = swings(r2.events).map((e) => e.move);
    expect(seq.slice(0, 5)).toEqual(["L1", "L2", "L3", "L4", "L1"]);
    expect(seq.join(",")).not.toMatch(/L4,L2|L4,L3|L4,L4/);
  });

  it("one target is hit at most once per hit window (no duplicate hits)", () => {
    const w = makeTestWorld([["d", "dummy", 0, 1.2]]);
    const r = runScript(w, hz, 0.6, { attackAt: [0] });
    expect(hits(r.events)).toHaveLength(1);
  });

  // LEGACY CONTRACT (STEP 2, stick direction overrode the soft lock) is superseded by the G1 W11 aim policy
  // (approved STEP 3-A, plan A). Original scenario and expectations are preserved in
  // docs/step3/01-legacy-step2-aim-contract.md. Same scenario, new expectation: the target decides the aim.
  it("target behind the player [STEP 2 legacy scenario, G1 W11 policy]: front slash aims at the target and hits, spin (L4) hits", () => {
    const fwdAtStart = (t: number) => ({ attackAt: [0], move: (t < 1e-9 ? [0, 1] : [0, 0]) as [number, number] });
    const w = makeTestWorld([["d", "dummy", 0, -1.6]]);
    w.player.ch.yaw = 0;
    const r = runScript(w, hz, 0.6, fwdAtStart);
    expect(hits(r.events)).toHaveLength(1);
    expect(r.events.some((e) => e.type === "miss" && e.move === "L1")).toBe(false);
    const w2 = makeTestWorld([["d", "dummy", 0, -1.6]]);
    w2.player.ch.yaw = 0;
    w2.player.lastComboIndex = 2;
    w2.player.sinceLightEnd = 0;
    const r2 = runScript(w2, hz, 0.8, fwdAtStart);
    expect(swings(r2.events)[0]!.move).toBe("L4");
    expect(hits(r2.events).map((h) => h.move)).toEqual(["L4"]);
  });

  it("heavy: tap fires at minimum charge (30), long hold auto-fires at max charge (50)", () => {
    const w = makeTestWorld([["d", "dummy", 0, 2.4]]);
    const r = runScript(w, hz, 1.5, { heavyHold: [[0, 0.1]] });
    const rel = r.events.find((e) => e.type === "heavyRelease") as Extract<CombatEvent, { type: "heavyRelease" }>;
    expect(rel.charge).toBeCloseTo(HEAVY.minCharge, 6);
    expect(hits(r.events).map((h) => h.damage)).toEqual([heavyDamage(HEAVY.minCharge)]);
    const w2 = makeTestWorld([["d", "dummy", 0, 2.4]]);
    const r2 = runScript(w2, hz, 2.5, { heavyHold: [[0, 3]] });
    const rel2 = r2.events.find((e) => e.type === "heavyRelease") as Extract<CombatEvent, { type: "heavyRelease" }>;
    expect(rel2.charge).toBeCloseTo(HEAVY.maxCharge, 6);
    expect(hits(r2.events).map((h) => h.damage)).toEqual([50]);
  });

  it("heavy has stronger reaction than a light hit (knockback distance and hitstun)", () => {
    const wl = makeTestWorld([["d", "dummy", 0, 1.8]]);
    runScript(wl, hz, 1.2, { attackAt: [0] });
    const wh = makeTestWorld([["d", "dummy", 0, 1.8]]);
    let maxStun = 0;
    runScript(wh, hz, 2, (t) => {
      maxStun = Math.max(maxStun, wh.targets[0]!.hitstun);
      return { heavyHold: [[0, 0.1]], move: t < 0 ? [0, 1] : [0, 0] };
    });
    const pushL = wl.targets[0]!.z - 1.8;
    const pushH = wh.targets[0]!.z - 1.8;
    expect(pushH).toBeGreaterThan(pushL * 3);
    expect(maxStun).toBeGreaterThan(MOVES.L1.windows[0]!.hitstun);
  });

  it("Storm Breaker: 5 ticks hit every surrounding target, cooldown blocks re-use, miss is reported", () => {
    const w = makeTestWorld([
      ["a", "dummy", 2.5, 0],
      ["b", "dummy", -2.5, 0],
      ["c", "dummy", 0, -2.5],
    ]);
    const r = runScript(w, hz, 3, { skillAt: [0, 2] });
    expect(r.events.filter((e) => e.type === "stormStart")).toHaveLength(1);
    const end = r.events.find((e) => e.type === "stormEnd") as Extract<CombatEvent, { type: "stormEnd" }>;
    expect(end.hits).toBe(15);
    for (const t of w.targets) expect(t.damageTaken).toBe(12 * 4 + 20);
    expect(w.player.stormCd).toBeGreaterThan(0);
    const w2 = makeTestWorld([]);
    const r2 = runScript(w2, hz, STORM_COOLDOWN + 2, { skillAt: [0, STORM_COOLDOWN + 0.1] });
    const ends = r2.events.filter((e) => e.type === "stormEnd") as Extract<CombatEvent, { type: "stormEnd" }>[];
    expect(ends.map((e) => e.hits)).toEqual([0, 0]);
    expect(w2.player.stats.misses).toBe(2);
  });

  it("dash: exact burst distance, i-frames dodge the drone pulse; no dash = hurt", () => {
    const w = makeTestWorld([]);
    runScript(w, hz, 1, { dashAt: [0] });
    expect(w.player.ch.z).toBeCloseTo(DASH.speed * DASH.duration + 0.45, 2);

    // Drone fires at chargeSec + warnSec of player proximity.
    const fireAt = 2.6 + 0.9;
    const wd = makeTestWorld([["drone", "drone", 0, 2]]);
    const rd = runScript(wd, hz, 4, { dashAt: [fireAt - 0.1], move: [0, 0] });
    const pulse = rd.events.find((e) => e.type === "pulse") as Extract<CombatEvent, { type: "pulse" }>;
    expect(pulse).toBeDefined();
    expect(wd.player.stats.hurts).toBe(0);
    // dash moved the player out of or through the pulse: either dodged by i-frames or out of range
    expect(pulse.hitPlayer).toBe(false);

    const wn = makeTestWorld([["drone", "drone", 0, 2]]);
    const rn = runScript(wn, hz, 4, {});
    expect(rn.events.some((e) => e.type === "playerHurt")).toBe(true);
    expect(wn.player.hp).toBe(100 - 12);
  });

  it("dash i-frames: pulse at point blank during the dash is dodged", () => {
    const fireAt = 2.6 + 0.9;
    const w = makeTestWorld([["drone", "drone", 0, 1.3]]);
    // Dash sideways and back toward the drone so the player stays in range but invulnerable.
    const r = runScript(w, hz, 4, (t) => ({ dashAt: [fireAt - 0.05], move: t >= fireAt - 0.05 && t < fireAt ? [1, 0] : [0, 0] }));
    const pulse = r.events.find((e) => e.type === "pulse") as Extract<CombatEvent, { type: "pulse" }>;
    expect(pulse.dodged).toBe(true);
    expect(w.player.hp).toBe(100);
  });

  it("input priority on the same step: dash > storm > heavy > light", () => {
    const w = makeTestWorld([]);
    const r = runScript(w, hz, 0.1, { attackAt: [0], skillAt: [0], dashAt: [0], heavyHold: [[0, 1]] });
    expect(r.anim[0]!.action).toBe("dash");
    const w2 = makeTestWorld([]);
    const r2 = runScript(w2, hz, 0.1, { attackAt: [0], skillAt: [0], heavyHold: [[0, 1]] });
    expect(r2.anim[0]!.action).toBe("storm");
    const w3 = makeTestWorld([]);
    const r3 = runScript(w3, hz, 0.1, { attackAt: [0], heavyHold: [[0, 1]] });
    expect(r3.anim[0]!.action).toBe("heavyCharge");
  });

  it("dash cancels light startup/recovery but not the active frames", () => {
    const w = makeTestWorld([]);
    const r = runScript(w, hz, 0.4, { attackAt: [0], dashAt: [0.05] });
    // the press is consumed on the first step at/after 0.05 s and reported at the end of that step
    const pressStepEnd = Math.ceil(0.05 * hz - 1e-9) / hz + 1 / hz;
    expect(r.anim.find((a) => Math.abs(a.time - pressStepEnd) < 1e-9)!.action).toBe("dash");
    const w2 = makeTestWorld([]);
    const r2 = runScript(w2, hz, 0.4, { attackAt: [0], dashAt: [MOVES.L1.startup + 0.02] });
    const during = r2.anim.filter((a) => a.time > MOVES.L1.startup + 0.03 && a.time < MOVES.L1.startup + MOVES.L1.active - 0.01);
    expect(during.every((a) => a.action === "light")).toBe(true);
    expect(r2.anim.some((a) => a.action === "dash")).toBe(true); // buffered dash fires after the active window
  });

  it("killed target respawns after 3 s with full HP", () => {
    const w = makeTestWorld([["d", "dummy", 0, 1.6]]);
    w.targets[0]!.hp = 5;
    const r = runScript(w, hz, 4, { attackAt: [0] });
    expect(r.events.some((e) => e.type === "kill")).toBe(true);
    expect(r.events.some((e) => e.type === "respawn")).toBe(true);
    expect(w.targets[0]!.hp).toBe(120);
  });
});

describe("30Hz vs 60Hz combat consistency", () => {
  const targets: Array<[string, "dummy", number, number]> = [
    ["a", "dummy", 0, 1.8],
    ["b", "dummy", 1.6, 0.8],
    ["c", "dummy", -1.6, 0.8],
  ];
  const run = (hz: number, script: Parameters<typeof runScript>[3], seconds: number) => {
    const w = makeTestWorld(targets);
    const r = runScript(w, hz, seconds, script);
    return {
      hits: hits(r.events).map((h) => `${h.move}:${h.window}:${h.target}:${h.damage}`).sort(),
      damage: w.player.stats.damage,
      kills: w.player.stats.kills,
      p: [w.player.ch.x, w.player.ch.z],
      t: w.targets.map((t) => [t.x, t.z]),
    };
  };

  it("combo + heavy + dash: identical hits and damage, positions within 5 cm", () => {
    const script = { attackAt: [0, 0.15, 0.35, 0.6], heavyHold: [[1.6, 1.9]] as [number, number][], dashAt: [3.0] };
    const [a, b] = [run(30, script, 4), run(60, script, 4)];
    expect(a.hits).toEqual(b.hits);
    expect(a.damage).toBe(b.damage);
    expect(a.kills).toBe(b.kills);
    expect(Math.hypot(a.p[0]! - b.p[0]!, a.p[1]! - b.p[1]!)).toBeLessThan(0.05);
    a.t.forEach(([x, z], i) => expect(Math.hypot(x! - b.t[i]![0]!, z! - b.t[i]![1]!)).toBeLessThan(0.05));
  });

  it("long mixed sequence incl. Storm Breaker: player within 5 cm, hit count differs by at most 1 (range edge)", () => {
    const script = { attackAt: [0, 0.15, 0.35, 0.6], heavyHold: [[1.6, 1.9]] as [number, number][], skillAt: [3.0], dashAt: [4.8] };
    const [a, b] = [run(30, script, 6), run(60, script, 6)];
    expect(Math.hypot(a.p[0]! - b.p[0]!, a.p[1]! - b.p[1]!)).toBeLessThan(0.05);
    // Known limit (docs/step2 I24): a target ending ~1 cm from the 3.5 m Storm radius can receive one
    // tick more at one rate. Bound the difference explicitly instead of hiding it.
    expect(Math.abs(a.hits.length - b.hits.length)).toBeLessThanOrEqual(1);
  });
});
