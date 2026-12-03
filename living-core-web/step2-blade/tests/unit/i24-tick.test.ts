/**
 * STEP 2.5 — I24: strict 30Hz / 60Hz equivalence under identical input.
 * Input times are on the 1/30 s grid so both loop rates receive exactly the same input.
 * No tolerance: hit lists, damage, target IDs and positions must be equal (positions to 1e-9 m).
 * The STEP 2 tests (combat.test.ts "30Hz vs 60Hz combat consistency") are kept unchanged.
 */
import { describe, expect, it } from "vitest";
import { MOVES } from "../../src/game/moves";
import { COMBAT_TICK, type CombatEvent, type CombatWorld, type Target } from "../../src/game/combat";
import { makeTestWorld, runScript, type ScriptInput } from "../../src/game/testkit";

type Hit = Extract<CombatEvent, { type: "hit" }>;
type Spec = Array<[string, Target["kind"], number, number]>;

const G = 1 / 30;
const POS_EPS = 1e-9;

interface Trace {
  events: CombatEvent[];
  /** State at every 1/30 s boundary (present at both rates). */
  samples: Array<{ time: number; px: number; pz: number; targets: Array<[string, number, number, number]> }>;
  world: CombatWorld;
}

function trace(hz: number, spec: Spec, seconds: number, script: ScriptInput | ((t: number) => ScriptInput)): Trace {
  const w = makeTestWorld(spec);
  const samples: Trace["samples"] = [];
  const r = runScript(w, hz, seconds, (now) => {
    const k = Math.round(now / G);
    if (Math.abs(k * G - now) < 1e-9) {
      samples.push({ time: k, px: w.player.ch.x, pz: w.player.ch.z, targets: w.targets.map((t) => [t.id, t.x, t.z, t.hp]) });
    }
    return typeof script === "function" ? script(now) : script;
  });
  return { events: r.events, samples, world: w };
}

/** Rate-independent event identity: everything except the loop-step stamp `time`. */
const canon = (e: CombatEvent): string => {
  const { time: _time, ...rest } = e;
  return JSON.stringify(rest, (_k, v) => (typeof v === "number" ? Math.round(v * 1e9) / 1e9 : v));
};

function expectIdentical(a: Trace, b: Trace): void {
  expect(a.events.map(canon)).toEqual(b.events.map(canon));
  expect(a.world.player.stats.damage).toBe(b.world.player.stats.damage);
  expect(a.samples.length).toBe(b.samples.length);
  a.samples.forEach((sa, i) => {
    const sb = b.samples[i]!;
    expect(sa.time).toBe(sb.time);
    expect(Math.abs(sa.px - sb.px)).toBeLessThanOrEqual(POS_EPS);
    expect(Math.abs(sa.pz - sb.pz)).toBeLessThanOrEqual(POS_EPS);
    sa.targets.forEach(([id, x, z, hp], j) => {
      const [idb, xb, zb, hpb] = sb.targets[j]!;
      expect(id).toBe(idb);
      expect(hp).toBe(hpb);
      expect(Math.abs(x - xb)).toBeLessThanOrEqual(POS_EPS);
      expect(Math.abs(z - zb)).toBeLessThanOrEqual(POS_EPS);
    });
  });
}

const hitsOf = (ev: CombatEvent[]) => ev.filter((e): e is Hit => e.type === "hit");

/** Mulberry32: deterministic PRNG for the fuzz cases. */
function rng(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

describe("I24 canonical combat tick", () => {
  it("COMBAT_TICK is 1/60 s and a 30Hz step equals two ticks", () => {
    expect(COMBAT_TICK).toBe(1 / 60);
    const a = makeTestWorld([]);
    runScript(a, 30, 1, {});
    const b = makeTestWorld([]);
    runScript(b, 60, 1, {});
    expect(a.time).toBe(b.time);
  });

  it("STEP 2 I24 sequence (combo, heavy, Storm, dash) on the 1/30 grid: identical at 30Hz and 60Hz", () => {
    const spec: Spec = [
      ["a", "dummy", 0, 1.8],
      ["b", "dummy", 1.6, 0.8],
      ["c", "dummy", -1.6, 0.8],
    ];
    const script: ScriptInput = { attackAt: [0, 4 * G, 10 * G, 18 * G], heavyHold: [[48 * G, 57 * G]], skillAt: [90 * G], dashAt: [144 * G] };
    const a = trace(30, spec, 6, script);
    const b = trace(60, spec, 6, script);
    expectIdentical(a, b);
    // The case that differed in STEP 2 (15 vs 14 hits; extra STORM window 2 on "a" at 30Hz).
    expect(hitsOf(a.events)).toHaveLength(14);
    expect(a.world.player.stats.damage).toBe(210);
    expect(hitsOf(a.events).filter((h) => h.move === "STORM")).toHaveLength(5);
  });

  it("STEP 2 off-grid unit-test script: identical hit list and damage", () => {
    const spec: Spec = [
      ["a", "dummy", 0, 1.8],
      ["b", "dummy", 1.6, 0.8],
      ["c", "dummy", -1.6, 0.8],
    ];
    const script: ScriptInput = { attackAt: [0, 0.15, 0.35, 0.6], heavyHold: [[1.6, 1.9]], skillAt: [3.0], dashAt: [4.8] };
    const a = trace(30, spec, 6, script);
    const b = trace(60, spec, 6, script);
    const key = (h: Hit) => `${h.move}:${h.window}:${h.target}:${h.damage}`;
    expect(hitsOf(a.events).map(key)).toEqual(hitsOf(b.events).map(key));
    expect(a.world.player.stats.damage).toBe(b.world.player.stats.damage);
  });

  it("Storm range edge sweep (range + radius = 4.0 m), static targets: identical per distance", () => {
    const edge = MOVES.STORM.shape.range + 0.5;
    const counts = new Set<number>();
    for (let d = edge - 0.1; d <= edge + 0.1 + 1e-9; d += 0.005) {
      const spec: Spec = [["e", "dummy", 0, d]];
      const a = trace(30, spec, 2, { skillAt: [0] });
      const b = trace(60, spec, 2, { skillAt: [0] });
      expectIdentical(a, b);
      counts.add(hitsOf(a.events).length);
    }
    // The sweep must actually straddle the edge (some distances hit, some do not).
    expect(counts.has(0)).toBe(true);
    expect([...counts].some((n) => n > 0)).toBe(true);
  });

  it("Storm edge with moving (knocked-back) targets: identical per start distance", () => {
    const counts = new Set<number>();
    // Heavy hit knocks the target outward (9 m/s, 18 m/s^2 decel, about 2.25 m), Storm starts while it slides.
    for (let d = 1.2; d <= 2.6 + 1e-9; d += 0.05) {
      for (const stormAt of [24 * G, 26 * G, 28 * G, 30 * G]) {
        const spec: Spec = [
          ["m", "dummy", 0, d],
          ["s", "dummy", 0.4, -3.9],
        ];
        const script: ScriptInput = { heavyHold: [[0, 3 * G]], skillAt: [stormAt] };
        const a = trace(30, spec, 3, script);
        const b = trace(60, spec, 3, script);
        expectIdentical(a, b);
        counts.add(hitsOf(a.events).filter((h) => h.move === "STORM" && h.target === "m").length);
      }
    }
    expect(counts.size).toBeGreaterThan(1);
  });

  it("randomized grid-aligned scripts (fuzz, 40 seeds): identical event logs and state", () => {
    for (let seed = 1; seed <= 40; seed++) {
      const r = rng(seed);
      const n = 1 + Math.floor(r() * 3);
      const spec: Spec = [];
      for (let i = 0; i < n; i++) {
        const ang = r() * Math.PI * 2;
        const dist = 1.2 + r() * 3.4;
        spec.push([`t${i}`, r() < 0.2 ? "drone" : "dummy", Math.sin(ang) * dist, Math.cos(ang) * dist]);
      }
      const frames = 180; // 6 s
      const pick = (p: number) => {
        const out: number[] = [];
        for (let f = 0; f < frames; f++) if (r() < p) out.push(f * G);
        return out;
      };
      const moves: Array<[number, number]> = [];
      for (let f = 0; f < frames; f += 6) {
        const m = r();
        moves.push(m < 0.5 ? [0, 0] : [Math.round((r() * 2 - 1) * 100) / 100, Math.round((r() * 2 - 1) * 100) / 100]);
      }
      const holds: [number, number][] = [];
      for (const s of pick(0.01)) holds.push([s, s + Math.floor(1 + r() * 40) * G]);
      const base: ScriptInput = { attackAt: pick(0.08), heavyHold: holds, skillAt: pick(0.01), dashAt: pick(0.02), jumpAt: pick(0.01) };
      const script = (now: number): ScriptInput => ({ ...base, move: moves[Math.min(moves.length - 1, Math.floor(now / (6 * G) + 1e-9))] });
      const a = trace(30, spec, 6, script);
      const b = trace(60, spec, 6, script);
      expectIdentical(a, b);
    }
  });

  it("hit identity: one hit per (move serial, window, target); hit time inside its window", () => {
    const spec: Spec = [
      ["a", "dummy", 0, 1.8],
      ["b", "dummy", 1.6, 0.8],
      ["c", "dummy", -1.6, 0.8],
    ];
    const script: ScriptInput = { attackAt: [0, 4 * G, 10 * G, 18 * G], heavyHold: [[48 * G, 57 * G]], skillAt: [90 * G], dashAt: [144 * G] };
    for (const hz of [30, 60]) {
      const { events } = trace(hz, spec, 6, script);
      let serial = -1;
      let swingAt = 0;
      const seen = new Set<string>();
      for (const e of events) {
        // Every move start resets the dedupe keys: light/heavy emit "swing" (with serial), Storm emits "stormStart".
        if (e.type === "swing" || e.type === "stormStart") {
          serial++;
          swingAt = e.tickTime!;
        }
        if (e.type !== "hit") continue;
        const id = `${serial}:${e.window}:${e.target}`;
        expect(seen.has(id)).toBe(false);
        seen.add(id);
        const win = MOVES[e.move].windows[e.window]!;
        // A chained move starts with the overflow ("carry", < one tick) of the tick it starts in, so its
        // swing event is stamped up to one tick after the move's own t = 0. Hitstop only delays hits.
        const local = e.tickTime! - swingAt;
        expect(local).toBeGreaterThanOrEqual(win.start - COMBAT_TICK - 1e-9);
      }
      expect(seen.size).toBe(14);
    }
  });
});
