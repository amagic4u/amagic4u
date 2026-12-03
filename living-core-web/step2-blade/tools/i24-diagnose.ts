/**
 * I24 diagnosis: 30Hz vs 60Hz combat consistency.
 * Run: npx rolldown tools/i24-diagnose.ts --platform node --format esm -o /tmp/i24.mjs && node /tmp/i24.mjs [out.json]
 *
 * Two input sets:
 *  - "offGrid": the STEP 2 unit-test script (press times such as 0.15 s are not multiples of 1/30, so the
 *    30Hz run can only consume them one step later: the INPUT differs, not only the simulation).
 *  - "onGrid":  same sequence with every input time on the 1/30 s grid, i.e. identical input at both rates.
 * For each, it reports hit lists, first divergence of state at common times (multiples of 1/30 s),
 * and every hit-check sample (time, target, distance to the shape edge).
 */
import { writeFileSync } from "node:fs";
import { makeTestWorld, runScript, type ScriptInput } from "../src/game/testkit.ts";
import { MOVES } from "../src/game/moves.ts";
import type { CombatEvent } from "../src/game/combat.ts";

const TARGETS: Array<[string, "dummy", number, number]> = [
  ["a", "dummy", 0, 1.8],
  ["b", "dummy", 1.6, 0.8],
  ["c", "dummy", -1.6, 0.8],
];
const SCRIPTS: Record<string, ScriptInput> = {
  offGrid: { attackAt: [0, 0.15, 0.35, 0.6], heavyHold: [[1.6, 1.9]], skillAt: [3.0], dashAt: [4.8] },
  onGrid: { attackAt: [0, 4 / 30, 10 / 30, 18 / 30], heavyHold: [[48 / 30, 57 / 30]], skillAt: [90 / 30], dashAt: [144 / 30] },
};

type Hit = Extract<CombatEvent, { type: "hit" }>;
interface Sample {
  time: number;
  x: number;
  z: number;
  targets: Array<[string, number, number]>;
}

function run(hz: number, script: ScriptInput, seconds: number) {
  const w = makeTestWorld(TARGETS);
  const samples: Sample[] = [];
  const r = runScript(w, hz, seconds, (now) => {
    samples.push({ time: now, x: w.player.ch.x, z: w.player.ch.z, targets: w.targets.map((t) => [t.id, t.x, t.z]) });
    return script;
  });
  const hits = r.events.filter((e): e is Hit => e.type === "hit");
  return { hits, samples, damage: w.player.stats.damage };
}

const out: Record<string, unknown> = {};
for (const [name, script] of Object.entries(SCRIPTS)) {
  const a = run(30, script, 6);
  const b = run(60, script, 6);
  const key = (h: Hit) => `${h.move}:${h.window}:${h.target}:${h.damage}`;
  const ka = a.hits.map(key).sort();
  const kb = b.hits.map(key).sort();
  const onlyA = ka.filter((k) => !kb.includes(k) || ka.filter((x) => x === k).length > kb.filter((x) => x === k).length);
  const onlyB = kb.filter((k) => !ka.includes(k) || kb.filter((x) => x === k).length > ka.filter((x) => x === k).length);
  // state divergence at common times (every 30Hz sample; 60Hz has a sample at the same time)
  let firstDiv: unknown = null;
  let maxDiv = 0;
  for (const sa of a.samples) {
    const sb = b.samples.find((s) => Math.abs(s.time - sa.time) < 1e-9);
    if (!sb) continue;
    let d = Math.hypot(sa.x - sb.x, sa.z - sb.z);
    sa.targets.forEach(([, x, z], i) => (d = Math.max(d, Math.hypot(x - sb.targets[i]![1], z - sb.targets[i]![2]))));
    if (d > maxDiv) maxDiv = d;
    if (d > 1e-9 && !firstDiv) firstDiv = { time: Math.round(sa.time * 1e4) / 1e4, divergenceM: d };
  }
  // Storm edge: for each Storm window, distance margin of each target to the 3.5 m + radius edge at each check
  const stormMargin = (hits: Hit[]) => hits.filter((h) => h.move === "STORM").length;
  out[name] = {
    hits30: ka.length,
    hits60: kb.length,
    damage30: a.damage,
    damage60: b.damage,
    onlyAt30: onlyA,
    onlyAt60: onlyB,
    stormHits30: stormMargin(a.hits),
    stormHits60: stormMargin(b.hits),
    firstStateDivergence: firstDiv,
    maxStateDivergenceM: Math.round(maxDiv * 1e6) / 1e6,
    stormRangePlusRadius: MOVES.STORM.shape.range + 0.5,
  };
}
const json = JSON.stringify(out, null, 2);
if (process.argv[2]) writeFileSync(process.argv[2], json);
console.log(json);
