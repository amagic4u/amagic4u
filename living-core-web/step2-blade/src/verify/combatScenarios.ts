/**
 * STEP 2 combat scenarios (pure). Same logic as tests/unit/combat.test.ts and blade-anim.test.ts,
 * packaged as VerifyResult rows so the on-device panel can run them on the device's JS engine.
 */
import { bladeTips, yawOf } from "../blade/fk";
import type { CombatEvent } from "../game/combat";
import { DASH, HEAVY, MOVES, type MoveId } from "../game/moves";
import { makeTestWorld, runScript } from "../game/testkit";
import type { VerifyResult } from "./scenarios";

const r4 = (v: number) => Math.round(v * 1e4) / 1e4;
const row = (id: string, name: string, hz: number | undefined, pass: boolean, criteria: string, measured: VerifyResult["measured"]): VerifyResult => ({
  id,
  group: "CBT",
  name,
  ...(hz === undefined ? {} : { hz }),
  status: pass ? "PASS" : "FAIL",
  criteria,
  measured,
});
type Hit = Extract<CombatEvent, { type: "hit" }>;
const hitsOf = (ev: CombatEvent[]) => ev.filter((e): e is Hit => e.type === "hit");

function perRate(hz: number): VerifyResult[] {
  const out: VerifyResult[] = [];
  {
    const w = makeTestWorld([["d", "dummy", 0, 1.8]]);
    const r = runScript(w, hz, 2, { attackAt: [0, 0.15, 0.35, 0.6] });
    const seq = r.events.filter((e) => e.type === "swing").map((e) => (e as { move: string }).move).join(">");
    const dmg = hitsOf(r.events).map((h) => h.damage);
    const inWin = hitsOf(r.events).every((h) => {
      const a = r.anim.find((s) => Math.abs(s.time - h.time) < 1e-9);
      const win = MOVES[h.move].windows[h.window]!;
      return !!a && a.clip === MOVES[h.move].clip && a.t >= win.start - 1e-9 && a.t <= win.end + 1 / hz + 1e-9;
    });
    out.push(row(`K01@${hz}`, "4연타 콤보", hz, seq === "L1>L2>L3>L4" && dmg.join(",") === "10,10,14,22", "L1>L2>L3>L4 순서, 각 1회 적중, 피해 10/10/14/22", { sequence: seq, damage: dmg.join(","), hp: w.targets[0]!.hp }));
    out.push(row(`K02@${hz}`, "적중 시점 = 공격 활성 구간", hz, inWin, "적중 스텝의 클립 시간이 해당 히트 윈도우 안 (+1스텝)", { hits: dmg.length, allInWindow: inWin }));
  }
  {
    const w = makeTestWorld([["d", "dummy", 0, 1.2]]);
    const r = runScript(w, hz, 0.6, { attackAt: [0] });
    out.push(row(`K03@${hz}`, "중복 판정 방지", hz, hitsOf(r.events).length === 1, "한 윈도우에서 같은 대상 1회만 적중", { hits: hitsOf(r.events).length }));
  }
  {
    const w1 = makeTestWorld([["d", "dummy", 0, 2.4]]);
    const r1 = runScript(w1, hz, 1.5, { heavyHold: [[0, 0.1]] });
    const w2 = makeTestWorld([["d", "dummy", 0, 2.4]]);
    const r2 = runScript(w2, hz, 2.5, { heavyHold: [[0, 3]] });
    const d1 = hitsOf(r1.events).map((h) => h.damage).join(",");
    const d2 = hitsOf(r2.events).map((h) => h.damage).join(",");
    out.push(row(`K04@${hz}`, "강공격 충전 (최소/최대)", hz, d1 === "30" && d2 === "50", `짧게 누름 → ${HEAVY.minCharge}s 충전 30, 계속 누름 → ${HEAVY.maxCharge}s 자동 발동 50`, { tapDamage: d1, holdDamage: d2 }));
    const wl = makeTestWorld([["d", "dummy", 0, 1.8]]);
    runScript(wl, hz, 1.2, { attackAt: [0] });
    const wh = makeTestWorld([["d", "dummy", 0, 1.8]]);
    let stun = 0;
    runScript(wh, hz, 2, () => {
      stun = Math.max(stun, wh.targets[0]!.hitstun);
      return { heavyHold: [[0, 0.1]] };
    });
    const pl = wl.targets[0]!.z - 1.8;
    const ph = wh.targets[0]!.z - 1.8;
    out.push(row(`K05@${hz}`, "강공격 경직·넉백 차별화", hz, ph > pl * 3 && stun > MOVES.L1.windows[0]!.hitstun, "강공격 넉백 > 일반 ×3, 경직 > 일반", { knockLightM: r4(pl), knockHeavyM: r4(ph), maxHitstun: r4(stun) }));
  }
  {
    const w = makeTestWorld([
      ["a", "dummy", 2.5, 0],
      ["b", "dummy", -2.5, 0],
      ["c", "dummy", 0, -2.5],
    ]);
    const r = runScript(w, hz, 3, { skillAt: [0, 2] });
    const starts = r.events.filter((e) => e.type === "stormStart").length;
    const end = r.events.find((e) => e.type === "stormEnd") as { hits: number } | undefined;
    const w2 = makeTestWorld([]);
    const r2 = runScript(w2, hz, 1.6, { skillAt: [0] });
    const miss = (r2.events.find((e) => e.type === "stormEnd") as { hits: number } | undefined)?.hits;
    const dmg = w.targets.map((t) => t.damageTaken);
    out.push(row(`K06@${hz}`, "Storm Breaker", hz, starts === 1 && end?.hits === 15 && dmg.every((d) => d === 68) && miss === 0, "주변 3대상 × 5타 (피해 68씩), 재사용 대기 중 재발동 없음, 대상 없음 = 빗나감(0타)", { starts, hits: end?.hits ?? -1, damage: dmg.join(","), missHits: miss ?? -1 }));
  }
  {
    const w = makeTestWorld([]);
    runScript(w, hz, 1, { dashAt: [0] });
    const wd = makeTestWorld([["drone", "drone", 0, 1.3]]);
    const fireAt = 3.5;
    const rd = runScript(wd, hz, 4, (t) => ({ dashAt: [fireAt - 0.05], move: t >= fireAt - 0.05 && t < fireAt ? [1, 0] : [0, 0] }));
    const pulse = rd.events.find((e) => e.type === "pulse") as { dodged: boolean } | undefined;
    const expected = DASH.speed * DASH.duration + 0.45;
    out.push(row(`K07@${hz}`, "대시 거리·무적 회피", hz, Math.abs(w.player.ch.z - expected) < 0.01 && pulse?.dodged === true, `대시 거리 ${expected}m ±0.01, 무적 시간 중 펄스 회피`, { dashM: r4(w.player.ch.z), dodged: pulse?.dodged ?? false }));
  }
  {
    const a = runScript(makeTestWorld([]), hz, 0.1, { attackAt: [0], skillAt: [0], dashAt: [0], heavyHold: [[0, 1]] }).anim[0]!.action;
    const b = runScript(makeTestWorld([]), hz, 0.1, { attackAt: [0], skillAt: [0], heavyHold: [[0, 1]] }).anim[0]!.action;
    const c = runScript(makeTestWorld([]), hz, 0.1, { attackAt: [0], heavyHold: [[0, 1]] }).anim[0]!.action;
    out.push(row(`K08@${hz}`, "입력 우선순위", hz, a === "dash" && b === "storm" && c === "heavyCharge", "동시 입력 시 대시 > Storm > 강공격 > 공격", { all: a, noDash: b, noSkill: c }));
  }
  return out;
}

function syncRows(): VerifyResult[] {
  const sample = (id: MoveId, w = 0, n = 9) => {
    const m = MOVES[id];
    const win = m.windows[w]!;
    return Array.from({ length: n }, (_, i) => bladeTips(m.clip, win.start + ((win.end - win.start) * i) / (n - 1)));
  };
  const inside = (id: MoveId, p: [number, number, number]) => {
    const s = MOVES[id].shape;
    return Math.hypot(p[0], p[2]) <= s.range && p[1] >= s.minY && p[1] <= s.maxY && (s.arcDeg >= 360 || Math.abs(yawOf(p)) <= s.arcDeg / 2);
  };
  const s1 = sample("L1");
  const s2 = sample("L2");
  const ok =
    s1.every((x) => inside("L1", x.right)) &&
    yawOf(s1[0]!.right) > 60 &&
    yawOf(s1[s1.length - 1]!.right) < -45 &&
    s2.every((x) => inside("L2", x.left)) &&
    (["L3", "L4", "HEAVY"] as MoveId[]).every((id) => sample(id).every((x) => inside(id, x.right) && inside(id, x.left))) &&
    MOVES.STORM.windows.every((_, i) => sample("STORM", i, 5).every((x) => inside("STORM", x.right)));
  return [
    row("K09", "애니메이션-판정 동기화 (리그 FK)", undefined, ok, "모든 히트 윈도우 동안 공격 블레이드 끝이 판정 범위 안, L1/L2 스윙이 윈도우 안에서 정면을 가로지름", {
      L1startYaw: Math.round(yawOf(s1[0]!.right)),
      L1endYaw: Math.round(yawOf(s1[s1.length - 1]!.right)),
    }),
  ];
}

function crossRate(): VerifyResult[] {
  const targets: Array<[string, "dummy", number, number]> = [
    ["a", "dummy", 0, 1.8],
    ["b", "dummy", 1.6, 0.8],
    ["c", "dummy", -1.6, 0.8],
  ];
  const script = { attackAt: [0, 0.15, 0.35, 0.6], heavyHold: [[1.6, 1.9]] as [number, number][], dashAt: [3.0] };
  const res = [30, 60].map((hz) => {
    const w = makeTestWorld(targets);
    const r = runScript(w, hz, 4, script);
    return { hits: hitsOf(r.events).map((h) => `${h.move}:${h.window}:${h.target}:${h.damage}`).sort().join("|"), dmg: w.player.stats.damage, x: w.player.ch.x, z: w.player.ch.z };
  });
  const dp = Math.hypot(res[0]!.x - res[1]!.x, res[0]!.z - res[1]!.z);
  return [
    row("K10", "30/60Hz 전투 일관성", undefined, res[0]!.hits === res[1]!.hits && res[0]!.dmg === res[1]!.dmg && dp < 0.05, "콤보+강공격+대시: 적중 목록·피해 동일, 위치 차 < 5cm", { damage30: res[0]!.dmg, damage60: res[1]!.dmg, posDiffM: r4(dp) }),
    strictStorm(targets),
  ];
}

/** STEP 2.5 (I24): Storm 포함 장기 시퀀스, 1/30 격자 입력. 허용 오차 없음 (위치 1e-9 m). */
function strictStorm(targets: Array<[string, "dummy", number, number]>): VerifyResult {
  const G = 1 / 30;
  const script = { attackAt: [0, 4 * G, 10 * G, 18 * G], heavyHold: [[48 * G, 57 * G]] as [number, number][], skillAt: [90 * G], dashAt: [144 * G] };
  const res = [30, 60].map((hz) => {
    const w = makeTestWorld(targets);
    const r = runScript(w, hz, 6, script);
    const hits = hitsOf(r.events);
    return {
      log: hits.map((h) => `${h.move}:${h.window}:${h.target}:${h.damage}@${Math.round(h.tickTime! * 1e6)}`).join("|"),
      n: hits.length,
      storm: hits.filter((h) => h.move === "STORM").length,
      dmg: w.player.stats.damage,
      pos: [w.player.ch.x, w.player.ch.z, ...w.targets.flatMap((t) => [t.x, t.z])],
    };
  });
  const a = res[0]!;
  const b = res[1]!;
  const dp = Math.max(...a.pos.map((v, i) => Math.abs(v - b.pos[i]!)));
  const pass = a.log === b.log && a.dmg === b.dmg && dp <= 1e-9;
  return row("K11", "30/60Hz 엄격 일치 (Storm 포함, I24)", undefined, pass, "동일 입력: 적중 순서·대상·피해·틱 시간 동일, 위치 차 ≤ 1e-9m", {
    hits30: a.n,
    hits60: b.n,
    storm30: a.storm,
    storm60: b.storm,
    damage30: a.dmg,
    damage60: b.dmg,
    maxPosDiffM: dp,
  });
}

export function runCombatScenarios(): VerifyResult[] {
  return [...perRate(30), ...perRate(60), ...syncRows(), ...crossRate()];
}
