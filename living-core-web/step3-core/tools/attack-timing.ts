/**
 * STEP 2.6 — attack clips: visual strike interval vs hit-judgment interval (docs/step2.6/04-animation.md).
 *  - hit-judgment interval = moves.ts windows (the only thing that deals damage; model independent)
 *  - strike interval = clip time where the faster blade tip moves at >= 50% of its peak speed (FK, rig.ts + clips.ts)
 *  - tip-in-range = fraction of hit-window samples where a blade tip is inside the move's horizontal range
 * Run: npx rolldown tools/attack-timing.ts --platform node --format esm -o /tmp/at.mjs && node /tmp/at.mjs
 */
import { bladeTips } from "../src/blade/fk";
import { MOVES, type MoveId } from "../src/game/moves";

const DT = 1 / 240;
const rows: string[] = [];
for (const id of Object.keys(MOVES) as MoveId[]) {
  const m = MOVES[id];
  const dur = m.startup + m.active + m.recovery;
  const speed: number[] = [];
  let prev = bladeTips(m.clip, 0);
  for (let t = DT; t <= dur + 1e-9; t += DT) {
    const cur = bladeTips(m.clip, t);
    const v = Math.max(Math.hypot(cur.right[0] - prev.right[0], cur.right[1] - prev.right[1], cur.right[2] - prev.right[2]), Math.hypot(cur.left[0] - prev.left[0], cur.left[1] - prev.left[1], cur.left[2] - prev.left[2])) / DT;
    speed.push(v);
    prev = cur;
  }
  const peak = Math.max(...speed);
  const fast = speed.map((v, i) => [v, (i + 1) * DT] as const).filter(([v]) => v >= 0.5 * peak);
  const s0 = fast[0]![1];
  const s1 = fast[fast.length - 1]![1];
  const wins = m.windows.map((w) => `${w.start.toFixed(3)}-${w.end.toFixed(3)}`);
  let inside = 0;
  let n = 0;
  for (const w of m.windows)
    for (let t = w.start; t <= w.end + 1e-9; t += DT) {
      const tips = bladeTips(m.clip, t);
      const r = Math.min(Math.hypot(tips.right[0], tips.right[2]), Math.hypot(tips.left[0], tips.left[2]));
      n++;
      if (r <= m.shape.range) inside++;
    }
  rows.push(`| ${id} | ${m.clip} | ${m.startup} | ${wins.length > 3 ? `${wins[0]} ... ${wins[wins.length - 1]} (${wins.length}회)` : wins.join(", ")} | ${s0.toFixed(3)}-${s1.toFixed(3)} | ${peak.toFixed(1)} | ${m.shape.range} m / ${m.shape.arcDeg}° | ${((100 * inside) / n).toFixed(0)}% |`);
}
console.log("| 기술 | 클립 | 선딜 (s) | 판정 구간 (s, moves.ts) | 타격 구간 (s, 끝점 속도 ≥ 최고의 50%) | 끝점 최고 속도 (m/s) | 판정 범위 | 판정 중 끝점 범위 안 |");
console.log("|---|---|---|---|---|---|---|---|");
for (const r of rows) console.log(r);
