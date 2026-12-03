/**
 * Deterministic verification scenarios (engine independent, no DOM).
 * The SAME code runs in vitest (Node) and inside the page on a real device ("Verify" panel),
 * so a PASS on Android means this exact logic produced the same numbers there.
 *
 * Groups:
 *   SIM  - fixed-step loop: render/sim separation, frame drops, tab return, runtime rate switch
 *   CHR  - character & terrain scenarios, each run at 30Hz and 60Hz
 *   HZ   - cross-rate comparison of movement speed, jump height, air time, gravity, landing
 */
import { createCharacter, stepCharacter, DEFAULT_CHARACTER_PARAMS as P, type CharacterState, type TerrainFn } from "../core/character";
import { FixedStepLoop, defaultLoopConfig } from "../core/loop";
import { InputBuffer } from "../core/input";
import type { Obstacle } from "../core/world";

export type VerifyStatus = "PASS" | "FAIL";

export interface VerifyResult {
  id: string;
  group: "SIM" | "CHR" | "HZ" | "CBT";
  name: string;
  hz?: number;
  status: VerifyStatus;
  criteria: string;
  measured: Record<string, number | string | boolean>;
}

/** A single simulation step may not move the character more than this (3D, metres). */
export const TELEPORT_STEP_M = 0.6;

const r4 = (v: number) => Math.round(v * 1e4) / 1e4;

// ---------------------------------------------------------------- flat test world
const flat: TerrainFn = () => 0;
function box(id: string, minX: number, maxX: number, minZ: number, maxZ: number, topY: number): Obstacle {
  return { id, minX, maxX, minZ, maxZ, topY, bottomY: -1 };
}
/** Lanes: z=-25 open field, z=0 low step, z=10 platform, z=-10 wall. */
export const TEST_OBSTACLES: readonly Obstacle[] = [
  box("tw_step_0.3", 3, 5, -1, 1, 0.3),
  box("tw_platform_1.0", 8, 12, 8, 12, 1.0),
  box("tw_wall_3.0", 20, 21, -15, -5, 3.0),
];
const STEP = TEST_OBSTACLES[0]!;
const PLAT = TEST_OBSTACLES[1]!;
const WALL = TEST_OBSTACLES[2]!;
const SUPPORT_MARGIN = P.radius * 0.5;

interface Cmd {
  x: number;
  z: number;
  jump?: boolean;
}
type Script = (s: CharacterState, t: number, step: number) => Cmd;

interface Frame {
  t: number;
  x: number;
  y: number;
  z: number;
  vx: number;
  vy: number;
  vz: number;
  yaw: number;
  grounded: boolean;
  jumped: boolean;
  landed: boolean;
  wallHits: number;
}

interface Trace {
  frames: Frame[];
  maxStepMove: number;
  teleports: number;
  final: CharacterState;
}

function simulate(hz: number, seconds: number, start: CharacterState, script: Script): Trace {
  const dt = 1 / hz;
  const n = Math.round(seconds * hz);
  const s = start;
  const frames: Frame[] = [];
  let maxStepMove = 0;
  let teleports = 0;
  for (let i = 0; i < n; i++) {
    const t = i * dt;
    const c = script(s, t, i);
    const px = s.x;
    const py = s.y;
    const pz = s.z;
    const r = stepCharacter(s, { moveX: 0, moveY: 0, jump: !!c.jump, worldX: c.x, worldZ: c.z }, dt, P, TEST_OBSTACLES, flat);
    const d = Math.hypot(s.x - px, s.y - py, s.z - pz);
    if (d > maxStepMove) maxStepMove = d;
    if (d > TELEPORT_STEP_M) teleports++;
    frames.push({ t: t + dt, x: s.x, y: s.y, z: s.z, vx: s.vx, vy: s.vy, vz: s.vz, yaw: s.yaw, grounded: s.grounded, jumped: r.jumped, landed: r.landed, wallHits: r.wallHits });
  }
  return { frames, maxStepMove, teleports, final: s };
}

const at = (x: number, z: number) => createCharacter(x, z, flat);

function result(id: string, group: VerifyResult["group"], name: string, hz: number | undefined, pass: boolean, criteria: string, measured: VerifyResult["measured"]): VerifyResult {
  return { id, group, name, ...(hz === undefined ? {} : { hz }), status: pass ? "PASS" : "FAIL", criteria, measured };
}

// ---------------------------------------------------------------- analytic references
const ACCEL_DIST = (P.walkSpeed * P.walkSpeed) / (2 * P.accel); // distance covered while accelerating 0 -> walkSpeed
const APEX = (P.jumpSpeed * P.jumpSpeed) / (2 * -P.gravity);
const AIRTIME = (2 * P.jumpSpeed) / -P.gravity;

/** Jump on flat ground; returns apex, air time, landing height and measured gravity. */
function jumpProfile(hz: number) {
  const tr = simulate(hz, 1.5, at(-30, -25), (_s, _t, i) => ({ x: 0, z: 0, jump: i === 2 }));
  const jumpIdx = tr.frames.findIndex((f) => f.jumped);
  const landIdx = tr.frames.findIndex((f, i) => i > jumpIdx && f.landed);
  let apex = 0;
  let apexT = 0;
  for (const f of tr.frames) if (f.y > apex) { apex = f.y; apexT = f.t; }
  // Measured gravity: second difference of height over three consecutive airborne steps.
  const k = jumpIdx + 3;
  const dt = 1 / hz;
  const g = (tr.frames[k + 1]!.y - 2 * tr.frames[k]!.y + tr.frames[k - 1]!.y) / (dt * dt);
  const jumpT = tr.frames[jumpIdx]!.t - dt; // jump applied at the start of that step
  const landT = landIdx >= 0 ? tr.frames[landIdx]!.t : NaN;
  return { tr, apex, airtime: landT - jumpT, rise: apexT - jumpT, landY: landIdx >= 0 ? tr.frames[landIdx]!.y : NaN, gravity: g, landings: tr.final.landings, jumps: tr.final.jumps };
}

function straightRun(hz: number) {
  const tr = simulate(hz, 2, at(-30, -25), () => ({ x: 1, z: 0 }));
  return { tr, dist: tr.final.x - -30, drift: Math.abs(tr.final.z - -25), speed: Math.hypot(tr.final.vx, tr.final.vz), allGrounded: tr.frames.every((f) => f.grounded) };
}

function platformLanding(hz: number) {
  const tr = simulate(hz, 2, at(4, 10), (s) => ({ x: s.landings === 0 ? 1 : 0, z: 0, jump: s.x >= 5.5 && s.jumps === 0 }));
  return { tr, y: tr.final.y, x: tr.final.x, landings: tr.final.landings, onPlat: tr.final.x >= PLAT.minX - SUPPORT_MARGIN && tr.final.x <= PLAT.maxX + SUPPORT_MARGIN };
}

function edgeFall(hz: number) {
  const s0 = at(10, 10);
  s0.y = PLAT.topY;
  const tr = simulate(hz, 2, s0, () => ({ x: 1, z: 0 }));
  const offIdx = tr.frames.findIndex((f) => !f.grounded);
  const landIdx = tr.frames.findIndex((f, i) => i > offIdx && f.landed);
  const fallT = offIdx >= 0 && landIdx >= 0 ? tr.frames[landIdx]!.t - tr.frames[offIdx]!.t + 1 / hz : NaN;
  const offX = offIdx >= 0 ? tr.frames[offIdx]!.x : NaN;
  return { tr, fallT, offX, landY: landIdx >= 0 ? tr.frames[landIdx]!.y : NaN, landings: tr.final.landings, airSteps: tr.frames.filter((f) => !f.grounded).length };
}

function wallPush(hz: number) {
  const tr = simulate(hz, 2, at(15, -10), () => ({ x: 1, z: 0 }));
  let maxPen = 0;
  for (const f of tr.frames) maxPen = Math.max(maxPen, f.x - (WALL.minX - P.radius));
  return { tr, x: tr.final.x, maxPen };
}

// ---------------------------------------------------------------- CHR scenarios (per rate)
export function characterScenarios(hz: number): VerifyResult[] {
  const out: VerifyResult[] = [];
  const dt = 1 / hz;
  const noTp = (tr: Trace) => tr.teleports === 0;

  // C01 straight movement
  {
    const r = straightRun(hz);
    const expected = P.walkSpeed * 2 - ACCEL_DIST;
    out.push(result(`C01@${hz}`, "CHR", "직선 이동", hz, Math.abs(r.dist - expected) < 0.02 && r.drift < 1e-9 && r.allGrounded && noTp(r.tr),
      `2초 전진 거리 ${r4(expected)}m ±0.02, 측면 이탈 0, 전 구간 접지, 순간이동 0`,
      { distance: r4(r.dist), expected: r4(expected), drift: r.drift, finalSpeed: r4(r.speed), allGrounded: r.allGrounded, maxStepMove: r4(r.tr.maxStepMove) }));
  }

  // C02 diagonal movement through the real InputBuffer (W+D style input must not be faster)
  {
    const ib = new InputBuffer();
    ib.setAxis("keyboard", 1, 1);
    const snap = ib.sampleForStep();
    const tr = simulate(hz, 1.5, at(-30, -25), () => ({ x: snap.moveX, z: snap.moveY }));
    const speed = Math.hypot(tr.final.vx, tr.final.vz);
    const heading = Math.atan2(tr.final.vx, tr.final.vz);
    out.push(result(`C02@${hz}`, "CHR", "대각선 이동", hz, Math.abs(speed - P.walkSpeed) < 1e-6 && Math.abs(heading - Math.PI / 4) < 1e-6 && Math.abs(tr.final.yaw - Math.PI / 4) < 0.01 && noTp(tr),
      `입력 (1,1) → 정규화, 속도 ${P.walkSpeed}m/s (√2배 아님), 진행·바라보는 방향 45°`,
      { inputLen: r4(Math.hypot(snap.moveX, snap.moveY)), speed: r4(speed), headingDeg: r4((heading * 180) / Math.PI), yawDeg: r4((tr.final.yaw * 180) / Math.PI) }));
  }

  // C03 direction change: +x for 1s then -z
  {
    const tr = simulate(hz, 1.6, at(-30, -25), (_s, t) => (t < 1 ? { x: 1, z: 0 } : { x: 0, z: -1 }));
    const after = tr.frames.filter((f) => f.t > 1);
    const target = Math.atan2(0, -1);
    const yawSettle = after.find((f) => Math.abs(Math.atan2(Math.sin(f.yaw - target), Math.cos(f.yaw - target))) < 1e-3);
    const velSettle = after.find((f) => Math.abs(f.vx) < 1e-9 && Math.abs(f.vz + P.walkSpeed) < 1e-9);
    const yawT = yawSettle ? yawSettle.t - 1 : NaN;
    const velT = velSettle ? velSettle.t - 1 : NaN;
    const yawRef = Math.PI / 2 / P.turnRate;
    const velRef = Math.hypot(P.walkSpeed, P.walkSpeed) / P.accel;
    out.push(result(`C03@${hz}`, "CHR", "방향 전환", hz, Math.abs(yawT - yawRef) <= dt + 1e-9 && Math.abs(velT - velRef) <= dt + 1e-9 && noTp(tr),
      `90° 회전 ${r4(yawRef)}s, 속도 전환 ${r4(velRef)}s (각 ±1 step)`,
      { yawSettleSec: r4(yawT), yawRef: r4(yawRef), velSettleSec: r4(velT), velRef: r4(velRef) }));
  }

  // C04 stop
  {
    const tr = simulate(hz, 2.5, at(-30, -25), (_s, t) => (t < 1 ? { x: 1, z: 0 } : { x: 0, z: 0 }));
    const xRelease = tr.frames.filter((f) => f.t <= 1 + 1e-9).at(-1)!.x;
    const stopF = tr.frames.find((f) => f.t > 1 && f.vx === 0)!;
    const stopDist = stopF.x - xRelease;
    const drift = tr.final.x - stopF.x;
    out.push(result(`C04@${hz}`, "CHR", "정지", hz, Math.abs(stopF.t - 1 - P.walkSpeed / P.accel) <= dt + 1e-9 && Math.abs(stopDist - ACCEL_DIST) < 0.02 && drift === 0 && tr.final.vx === 0,
      `감속 ${r4(P.walkSpeed / P.accel)}s ±1 step, 제동거리 ${r4(ACCEL_DIST)}m ±0.02, 정지 후 이동 0`,
      { stopSec: r4(stopF.t - 1), stopDistance: r4(stopDist), driftAfterStop: drift }));
  }

  // C05 platform enter and exit (0.3m step, walk over without jumping)
  {
    const tr = simulate(hz, 2, at(0, 0), () => ({ x: 1, z: 0 }));
    const onTop = tr.frames.filter((f) => f.x > STEP.minX + 0.5 && f.x < STEP.maxX - 0.5);
    const maxY = Math.max(...tr.frames.map((f) => f.y));
    const airborne = tr.frames.filter((f) => !f.grounded).length;
    out.push(result(`C05@${hz}`, "CHR", "플랫폼 진입 및 이탈", hz, onTop.length > 0 && onTop.every((f) => Math.abs(f.y - STEP.topY) < 1e-9) && maxY <= STEP.topY + 1e-9 && tr.final.y === 0 && tr.final.grounded && airborne === 0 && tr.final.landings === 0 && noTp(tr),
      `높이 ${STEP.topY}m 단차 진입 시 상면 유지, 이탈 후 지면 복귀, 체공 0 step, 순간이동 0`,
      { stepsOnTop: onTop.length, maxY: r4(maxY), finalY: r4(tr.final.y), airborneSteps: airborne, maxStepMove: r4(tr.maxStepMove) }));
  }

  // C06 jump rise and fall
  {
    const j = jumpProfile(hz);
    const asym = Math.abs(j.airtime - 2 * j.rise);
    out.push(result(`C06@${hz}`, "CHR", "점프 상승 및 하강", hz, Math.abs(j.apex - APEX) < 0.01 && j.airtime >= AIRTIME - 1e-9 && j.airtime <= AIRTIME + dt + 1e-9 && asym <= 2 * dt + 1e-9 && Math.abs(j.gravity - P.gravity) < 1e-6 && j.landY === 0 && j.landings === 1 && noTp(j.tr),
      `정점 ${r4(APEX)}m ±0.01, 체공 ${r4(AIRTIME)}s (+1 step 이내), 상승/하강 대칭, 측정 중력 ${P.gravity} m/s²`,
      { apex: r4(j.apex), airtimeSec: r4(j.airtime), riseSec: r4(j.rise), measuredGravity: r4(j.gravity), landY: j.landY, landings: j.landings }));
  }

  // C07 landing on a platform
  {
    const r = platformLanding(hz);
    out.push(result(`C07@${hz}`, "CHR", "플랫폼 위 착지", hz, Math.abs(r.y - PLAT.topY) < 1e-9 && r.onPlat && r.landings === 1 && r.tr.final.grounded && noTp(r.tr),
      `이동 중 점프 → 높이 ${PLAT.topY}m 플랫폼 상면 착지 1회`,
      { finalY: r4(r.y), finalX: r4(r.x), onPlatform: r.onPlat, landings: r.landings }));
  }

  // C08 falling off a platform edge (drop 1.0m > groundSnap 0.3m -> must fall, not snap)
  {
    const r = edgeFall(hz);
    const ref = Math.sqrt((2 * PLAT.topY) / -P.gravity);
    out.push(result(`C08@${hz}`, "CHR", "플랫폼 가장자리 낙하", hz, Math.abs(r.offX - (PLAT.maxX + SUPPORT_MARGIN)) <= P.walkSpeed * dt + 1e-9 && Math.abs(r.fallT - ref) <= dt + 1e-9 && r.landY === 0 && r.landings === 1 && noTp(r.tr),
      `가장자리(x=${PLAT.maxX + SUPPORT_MARGIN}) 통과 후 자유낙하 ${r4(ref)}s ±1 step, 지면 착지 1회, 순간이동 0`,
      { leftEdgeAtX: r4(r.offX), fallSec: r4(r.fallT), fallRef: r4(ref), airSteps: r.airSteps, landY: r.landY, maxStepMove: r4(r.tr.maxStepMove) }));
  }

  // C09 obstacle collision (+ slide)
  {
    const w = wallPush(hz);
    const slide = simulate(hz, 1.5, at(17, -14), () => ({ x: Math.SQRT1_2, z: Math.SQRT1_2 }));
    const slideZ = slide.final.z - -14;
    out.push(result(`C09@${hz}`, "CHR", "장애물 충돌", hz, Math.abs(w.x - (WALL.minX - P.radius)) < 1e-6 && w.maxPen < 1e-6 && slide.final.x <= WALL.minX - P.radius + 1e-6 && slideZ > 2 && noTp(w.tr) && noTp(slide),
      `벽 정면 2초: 벽면-반경 위치 정지, 침투 ≤1e-6m. 대각 입력: 벽 따라 미끄러짐 2m 이상`,
      { stopX: r4(w.x), expectedX: WALL.minX - P.radius, maxPenetration: w.maxPen, slideDistanceZ: r4(slideZ) }));
  }

  // C10 consecutive jumps: ground jump, mid-air press (no double jump), buffered press before landing, later jump
  {
    const presses = [0.1, 0.1 + AIRTIME / 2, 0.1 + AIRTIME - 0.06, 2.4];
    const pressSteps = new Set(presses.map((p) => Math.round(p * hz)));
    const tr = simulate(hz, 3.5, at(-30, -25), (_s, _t, i) => ({ x: 0, z: 0, jump: pressSteps.has(i) }));
    let airJumps = 0;
    let prevGrounded = true;
    for (const f of tr.frames) {
      if (f.jumped && !prevGrounded) airJumps++;
      prevGrounded = f.grounded;
    }
    // Spam: jump pressed every step for 3s -> jumps only on landing.
    const spam = simulate(hz, 3, at(-30, -25), () => ({ x: 0, z: 0, jump: true }));
    // Jumps at t=0 and on every landing: ceil(3 s / air time) within a 3 s window.
    const spamExpected = Math.ceil(3 / AIRTIME);
    out.push(result(`C10@${hz}`, "CHR", "연속 점프", hz, tr.final.jumps === 3 && tr.final.landings === 3 && airJumps === 0 && spam.final.jumps === spamExpected && noTp(tr) && noTp(spam),
      `입력 4회 (지상, 공중, 착지 직전 버퍼, 지상) → 점프 3회, 공중 점프 0. 매 step 연타 3초 → 착지 시에만 점프 (${spamExpected}회)`,
      { jumps: tr.final.jumps, landings: tr.final.landings, airJumps, spamJumps: spam.final.jumps, spamExpected }));
  }
  return out;
}

// ---------------------------------------------------------------- HZ cross-rate comparison
export function crossRateScenarios(): VerifyResult[] {
  const out: VerifyResult[] = [];
  const s60 = straightRun(60);
  const s30 = straightRun(30);
  out.push(result("H01", "HZ", "이동 속도 (30Hz vs 60Hz)", undefined, Math.abs(s60.dist - s30.dist) < 0.01 && Math.abs(s60.speed - s30.speed) < 1e-9,
    "2초 이동 거리 차 < 0.01m, 최종 속도 동일", { dist60: r4(s60.dist), dist30: r4(s30.dist), speed60: r4(s60.speed), speed30: r4(s30.speed) }));
  const j60 = jumpProfile(60);
  const j30 = jumpProfile(30);
  out.push(result("H02", "HZ", "점프 높이 (30Hz vs 60Hz)", undefined, Math.abs(j60.apex - j30.apex) < 0.01,
    "샘플 정점 차 < 0.01m (연속 해 1.62m)", { apex60: r4(j60.apex), apex30: r4(j30.apex) }));
  out.push(result("H03", "HZ", "체공 시간 (30Hz vs 60Hz)", undefined, Math.abs(j60.airtime - j30.airtime) <= 1 / 30 + 1e-9,
    "체공 시간 차 ≤ 1/30s (착지 판정 양자화)", { airtime60: r4(j60.airtime), airtime30: r4(j30.airtime) }));
  out.push(result("H04", "HZ", "중력 (30Hz vs 60Hz)", undefined, Math.abs(j60.gravity - P.gravity) < 1e-6 && Math.abs(j30.gravity - P.gravity) < 1e-6,
    `궤적 2계 차분 가속도 = ${P.gravity} m/s² (두 주기 모두)`, { gravity60: r4(j60.gravity), gravity30: r4(j30.gravity) }));
  const p60 = platformLanding(60);
  const p30 = platformLanding(30);
  const e60 = edgeFall(60);
  const e30 = edgeFall(30);
  const w60 = wallPush(60);
  const w30 = wallPush(30);
  out.push(result("H05", "HZ", "착지 결과 (30Hz vs 60Hz)", undefined,
    j60.landY === j30.landY && p60.y === p30.y && p60.onPlat && p30.onPlat && e60.landY === e30.landY && Math.abs(w60.x - w30.x) < 1e-9 && p60.landings === p30.landings,
    "평지·플랫폼·낙하 착지 높이 동일, 플랫폼 위 착지 여부 동일, 벽 정지 위치 동일",
    { flatLand60: j60.landY, flatLand30: j30.landY, platY60: r4(p60.y), platY30: r4(p30.y), platX60: r4(p60.x), platX30: r4(p30.x), wallX60: r4(w60.x), wallX30: r4(w30.x) }));
  return out;
}

// ---------------------------------------------------------------- SIM loop scenarios
function loopRun(hz: number, deltas: number[], moving = true) {
  const s = at(-30, -25);
  const loop = new FixedStepLoop(defaultLoopConfig(hz), (dt) => {
    stepCharacter(s, { moveX: 0, moveY: 0, jump: false, worldX: moving ? 1 : 0, worldZ: 0 }, dt, P, TEST_OBSTACLES, flat);
  }, () => 0);
  let maxSteps = 0;
  let maxFrameMove = 0;
  let maxAcc = 0;
  let lastX = s.x;
  let conservationErr = 0;
  let wall = 0;
  for (const d of deltas) {
    const n = loop.advance(d);
    wall += d;
    maxSteps = Math.max(maxSteps, n);
    maxFrameMove = Math.max(maxFrameMove, Math.abs(s.x - lastX));
    lastX = s.x;
    maxAcc = Math.max(maxAcc, loop.alpha);
    const simulated = loop.stats.steps * loop.dtMs + loop.stats.droppedMs + loop.alpha * loop.dtMs;
    conservationErr = Math.max(conservationErr, Math.abs(simulated - wall));
  }
  return { s, loop, maxSteps, maxFrameMove, maxAlpha: maxAcc, conservationErr, wallMs: wall };
}

export function loopScenarios(): VerifyResult[] {
  const out: VerifyResult[] = [];

  // L01 render rate vs simulation rate are independent (120fps render at 30Hz and 60Hz sim)
  for (const hz of [30, 60]) {
    const r = loopRun(hz, Array.from({ length: 1200 }, () => 1000 / 120));
    const stepsPerSec = r.loop.stats.steps / (r.wallMs / 1000);
    out.push(result(`L01@${hz}`, "SIM", "렌더 120fps에서 시뮬레이션 주기 분리", hz, Math.abs(stepsPerSec - hz) < 0.05 && r.loop.stats.frames === 1200 && r.maxAlpha < 1,
      `렌더 1200프레임(10초) → 스텝 ${hz * 10} (초당 ${hz}), 보간 계수 < 1`, { frames: r.loop.stats.frames, steps: r.loop.stats.steps, stepsPerSec: r4(stepsPerSec), maxAlpha: r4(r.maxAlpha) }));
  }

  // L02 same simulated time -> identical state regardless of render rate
  {
    const runs = {
      // +1ms tail absorbs floating-point shortfall of the summed frame times (still < 1 extra step)
      fps60: loopRun(60, [...Array.from({ length: 180 }, () => 1000 / 60), 1]),
      fps120: loopRun(60, [...Array.from({ length: 360 }, () => 1000 / 120), 1]),
      fps144: loopRun(60, [...Array.from({ length: 432 }, () => 1000 / 144), 1]),
      jitter: loopRun(60, [...Array.from({ length: 300 }, (_, i) => [5, 13, 9, 7, 16][i % 5]!), 1]),
    };
    const ref = runs.fps60;
    const m: Record<string, number> = {};
    let ok = true;
    for (const [k, r] of Object.entries(runs)) {
      m[`${k}_steps`] = r.loop.stats.steps;
      m[`${k}_x`] = r.s.x;
      if (r.loop.stats.steps !== 180 || r.s.x !== ref.s.x) ok = false;
    }
    out.push(result("L02", "SIM", "렌더 FPS와 무관한 결정성", 60, ok,
      "3초 경과를 렌더 60/120/144fps와 불규칙 프레임(5-16ms)으로 공급 → 스텝 180 동일, 최종 위치 비트 단위 동일", m));
  }

  // L03 frame drops: spikes must not cause catch-up bursts or teleports
  for (const hz of [30, 60]) {
    const deltas: number[] = [];
    for (let i = 0; i < 600; i++) {
      const spike = { 100: 50, 200: 100, 300: 250, 400: 1000, 500: 5000 }[i];
      deltas.push(spike ?? 1000 / 120);
    }
    const r = loopRun(hz, deltas);
    const cap = defaultLoopConfig(hz).maxStepsPerFrame;
    const maxLegit = cap * P.walkSpeed * (1 / hz) + 1e-9;
    out.push(result(`L03@${hz}`, "SIM", "프레임 드롭 시 누적·순간이동 방지", hz,
      r.maxSteps <= cap && r.maxAlpha < 1 && r.maxFrameMove <= maxLegit && r.conservationErr < 1e-6 && r.loop.stats.clampedFrames === 2,
      `스파이크 50/100/250/1000/5000ms: 프레임당 스텝 ≤ ${cap}, 누적 < 1 step, 프레임당 이동 ≤ ${r4(maxLegit)}m, 시간 보존 (실행+폐기+잔여 = 경과)`,
      { maxStepsPerFrame: r.maxSteps, cap, maxFrameMove: r4(r.maxFrameMove), clampedFrames: r.loop.stats.clampedFrames, stepCapFrames: r.loop.stats.stepCapFrames, droppedMs: r4(r.loop.stats.droppedMs), conservationErrMs: r.conservationErr }));
  }

  // L04 tab hidden -> visible: no steps while paused, no catch-up after resume
  for (const hz of [30, 60]) {
    const s = at(-30, -25);
    const loop = new FixedStepLoop(defaultLoopConfig(hz), (dt) => {
      stepCharacter(s, { moveX: 0, moveY: 0, jump: false, worldX: 1, worldZ: 0 }, dt, P, TEST_OBSTACLES, flat);
    }, () => 0);
    for (let i = 0; i < 60; i++) loop.advance(1000 / 60);
    const stepsBefore = loop.stats.steps;
    const xBefore = s.x;
    loop.pause();
    let hiddenSteps = 0;
    for (let i = 0; i < 100; i++) hiddenSteps += loop.advance(16.7);
    loop.resume();
    // Worst case: the first frame after resume still reports the whole hidden duration (30s).
    const first = loop.advance(30000);
    const cap = defaultLoopConfig(hz).maxStepsPerFrame;
    const jump = s.x - xBefore;
    out.push(result(`L04@${hz}`, "SIM", "탭 비활성화 후 복귀", hz, hiddenSteps === 0 && first <= cap && jump <= cap * P.walkSpeed / hz + 1e-9 && loop.stats.steps - stepsBefore === first,
      `숨김 중 스텝 0, 복귀 첫 프레임에 30초 경과가 들어와도 스텝 ≤ ${cap}, 이동 ≤ ${r4((cap * P.walkSpeed) / hz)}m`,
      { hiddenSteps, firstFrameSteps: first, cap, moveAfterResume: r4(jump), droppedMs: r4(loop.stats.droppedMs) }));
  }

  // L05 runtime rate switch 60 -> 30 -> 60 keeps state continuous
  {
    const s = at(-30, -25);
    const loop = new FixedStepLoop(defaultLoopConfig(60), (dt) => {
      stepCharacter(s, { moveX: 0, moveY: 0, jump: false, worldX: 1, worldZ: 0 }, dt, P, TEST_OBSTACLES, flat);
    }, () => 0);
    const seg = (n: number) => {
      const st0 = loop.stats.steps;
      for (let i = 0; i < n; i++) loop.advance(1000 / 120);
      return loop.stats.steps - st0;
    };
    const a = seg(240);
    const xA = s.x;
    loop.reconfigure(defaultLoopConfig(30));
    const firstAfter = loop.advance(1000 / 120);
    const jumpAtSwitch = s.x - xA;
    const b = seg(240);
    loop.reconfigure(defaultLoopConfig(60));
    const c = seg(240);
    out.push(result("L05", "SIM", "실행 중 60↔30Hz 전환", undefined, a === 120 && Math.abs(b - 60) <= 1 && Math.abs(c - 120) <= 1 && jumpAtSwitch <= P.walkSpeed / 30 + 1e-9 && loop.stats.rateChanges === 2,
      "2초 구간별 스텝: 60Hz 120, 30Hz 60(±1), 60Hz 120(±1). 전환 직후 이동 ≤ 1 step 거리, 위치 연속",
      { steps60a: a, steps30: b, steps60b: c, firstFrameAfterSwitch: firstAfter, moveAtSwitch: r4(jumpAtSwitch), finalX: r4(s.x), rateChanges: loop.stats.rateChanges }));
  }
  return out;
}

export function runAllScenarios(): VerifyResult[] {
  return [...loopScenarios(), ...characterScenarios(30), ...characterScenarios(60), ...crossRateScenarios()];
}

export function summarize(results: VerifyResult[]): { pass: number; fail: number; total: number } {
  const pass = results.filter((r) => r.status === "PASS").length;
  return { pass, fail: results.length - pass, total: results.length };
}
