/**
 * BLADE action + combat simulation (engine independent, fixed step, deterministic).
 *
 * Ordering per step:
 *   1. input edges -> buffers (light / heavy / storm / dash), hitstop consumption
 *   2. action transitions by priority (ACTION_PRIORITY) and cancel rules
 *   3. character step with action modifiers (lunge, movement lock, dash velocity)
 *   4. hit detection over the [tPrev, t] interval of every hit window (no skipped windows at 30Hz)
 *   5. targets: knockback, hitstun, respawn, training drone pulse
 *   6. animation state (clip name + clip-local time driven by simulation time)
 */
import {
  DEFAULT_CHARACTER_PARAMS,
  createCharacter,
  resolveWalls,
  stepCharacter,
  type CharacterParams,
  type CharacterState,
  type StepModifiers,
  type TerrainFn,
} from "../core/character";
import type { InputSnapshot } from "../core/input";
import { OBSTACLES, WORLD_HALF_SIZE, terrainHeight, type Obstacle } from "../core/world";
import {
  COMBO,
  DASH,
  HEAVY,
  HURT,
  LIGHT_CHAIN,
  MOVES,
  PLAYER_MAX_HP,
  STORM_COOLDOWN,
  heavyDamage,
  moveTotal,
  type MoveId,
  type MoveData,
} from "./moves";

export type ActionKind = "none" | "light" | "heavyCharge" | "heavy" | "storm" | "dash" | "hurt";
export type Phase = "startup" | "active" | "recovery" | "none";

export interface Target {
  id: string;
  kind: "dummy" | "drone";
  homeX: number;
  homeZ: number;
  x: number;
  y: number;
  z: number;
  vx: number;
  vz: number;
  radius: number;
  height: number;
  hp: number;
  maxHp: number;
  alive: boolean;
  respawnT: number;
  hitstun: number;
  hitstop: number;
  /** Seconds since the last hit (render: flash, recoil). */
  sinceHit: number;
  lastHitDirX: number;
  lastHitDirZ: number;
  lastHitHeavy: boolean;
  hitsTaken: number;
  damageTaken: number;
  /** Training drone: charge time toward the next pulse. */
  pulseT: number;
  warned: boolean;
}

export interface PlayerStats {
  swings: number;
  hits: number;
  damage: number;
  misses: number;
  combos4: number;
  heavies: number;
  storms: number;
  stormHitsTotal: number;
  dashes: number;
  hurts: number;
  dodges: number;
  kills: number;
}

export interface Player {
  ch: CharacterState;
  /**
   * Attack aim direction (rad, 0 = +Z, same convention as ch.yaw). Set only when an attack starts (aimFacing);
   * movement input never writes it. ch.yaw is the body facing: locomotion owns it, and an attack start
   * composes it to aimYaw (hit shape, lunge and knockback keep reading ch.yaw, which is locked during the attack).
   */
  aimYaw: number;
  hp: number;
  action: ActionKind;
  move: MoveId | null;
  /** Time in the current action (s). */
  t: number;
  /** Unique id of the current move instance (hit de-duplication key). */
  moveSerial: number;
  comboIndex: number;
  chainQueued: boolean;
  lastComboIndex: number;
  sinceLightEnd: number;
  swingHits: number;
  hitKeys: Set<string>;
  chargeT: number;
  /** Charge time when the button was released (-1 while held). */
  chargeAtRelease: number;
  heavyDamage: number;
  dashDirX: number;
  dashDirZ: number;
  dashCd: number;
  airDashUsed: boolean;
  iframeT: number;
  stormCd: number;
  hitstop: number;
  buf: { light: number; heavy: number; storm: number; dash: number };
  // Locomotion animation bookkeeping.
  loco: { state: string; t: number; phase: number };
  landT: number;
  moveT: number;
  stopT: number;
  turnT: number;
  wasMoving: boolean;
  stopFromSpeed: number;
  airT: number;
  anim: { clip: string; t: number };
  stats: PlayerStats;
}

/**
 * `time`: end of the loop step in which the event was produced (what the frame observes; STEP 2 contract).
 * `tickTime`: exact internal combat tick time (STEP 2.5, I24). Equal to `time` at 60Hz; at 30Hz it can be
 * one COMBAT_TICK earlier. Compare `tickTime` across loop rates.
 */
export type CombatEvent = CombatEventBody & { tickTime?: number };
type CombatEventBody =
  | { type: "swing"; move: MoveId; serial: number; time: number }
  | { type: "hit"; move: MoveId; window: number; target: string; damage: number; x: number; y: number; z: number; heavy: boolean; time: number }
  | { type: "kill"; target: string; time: number }
  | { type: "miss"; move: MoveId; time: number }
  | { type: "heavyCharge"; time: number }
  | { type: "heavyRelease"; charge: number; damage: number; time: number }
  | { type: "stormStart"; time: number }
  | { type: "stormEnd"; hits: number; time: number }
  | { type: "dash"; time: number }
  | { type: "combo4"; time: number }
  | { type: "pulseWarn"; target: string; time: number }
  | { type: "pulse"; target: string; hitPlayer: boolean; dodged: boolean; time: number }
  | { type: "playerHurt"; damage: number; time: number }
  | { type: "playerReset"; time: number }
  | { type: "respawn"; target: string; time: number };

export interface CombatWorld {
  time: number;
  player: Player;
  targets: Target[];
  obstacles: readonly Obstacle[];
  terrain: TerrainFn;
  params: CharacterParams;
  events: CombatEvent[];
}

export const TARGET_RESPAWN_SEC = 3;
export const KNOCKBACK_DECEL = 18;
export const SOFT_LOCK_RANGE = 4;
export const LUNGE_STOP = 0.6;
/** Tolerance for comparing accumulated step times against frame-data boundaries (n * 1/30 != 0.2 in floats). */
const EPS = 1e-7;
export const DRONE = { range: 5, chargeSec: 2.6, warnSec: 0.9, radius: 3, damage: 12 } as const;

export function createPlayer(x: number, z: number, terrain: TerrainFn = terrainHeight): Player {
  const ch = createCharacter(x, z, terrain);
  return {
    ch,
    aimYaw: ch.yaw,
    hp: PLAYER_MAX_HP,
    action: "none",
    move: null,
    t: 0,
    moveSerial: 0,
    comboIndex: 0,
    chainQueued: false,
    lastComboIndex: -1,
    sinceLightEnd: Infinity,
    swingHits: 0,
    hitKeys: new Set(),
    chargeT: 0,
    chargeAtRelease: -1,
    heavyDamage: 0,
    dashDirX: 0,
    dashDirZ: 1,
    dashCd: 0,
    airDashUsed: false,
    iframeT: 0,
    stormCd: 0,
    hitstop: 0,
    buf: { light: 0, heavy: 0, storm: 0, dash: 0 },
    loco: { state: "Idle", t: 0, phase: 0 },
    landT: 1,
    moveT: 1,
    stopT: 1,
    turnT: 0,
    wasMoving: false,
    stopFromSpeed: 0,
    airT: 0,
    anim: { clip: "Idle", t: 0 },
    stats: { swings: 0, hits: 0, damage: 0, misses: 0, combos4: 0, heavies: 0, storms: 0, stormHitsTotal: 0, dashes: 0, hurts: 0, dodges: 0, kills: 0 },
  };
}

export function createTarget(id: string, kind: Target["kind"], x: number, z: number, terrain: TerrainFn = terrainHeight): Target {
  const maxHp = kind === "drone" ? 160 : 120;
  return {
    id,
    kind,
    homeX: x,
    homeZ: z,
    x,
    y: terrain(x, z),
    z,
    vx: 0,
    vz: 0,
    radius: kind === "drone" ? 0.55 : 0.5,
    height: kind === "drone" ? 1.4 : 1.5,
    hp: maxHp,
    maxHp,
    alive: true,
    respawnT: 0,
    hitstun: 0,
    hitstop: 0,
    sinceHit: 99,
    lastHitDirX: 0,
    lastHitDirZ: 1,
    lastHitHeavy: false,
    hitsTaken: 0,
    damageTaken: 0,
    pulseT: 0,
    warned: false,
  };
}

/** Default training arena (open ground south-east of spawn; no obstacle overlaps). */
export function createDefaultWorld(): CombatWorld {
  return {
    time: 0,
    player: createPlayer(0, 0),
    targets: [
      createTarget("dummy_a", "dummy", 3.5, -3.5),
      createTarget("dummy_b", "dummy", 6, -1.5),
      createTarget("dummy_c", "dummy", 5.5, -6),
      createTarget("drone_a", "drone", 1, -8),
    ],
    obstacles: OBSTACLES,
    terrain: terrainHeight,
    params: DEFAULT_CHARACTER_PARAMS,
    events: [],
  };
}

export function phaseOf(move: MoveData, t: number): Phase {
  if (t < move.startup - EPS) return "startup";
  if (t < move.startup + move.active - EPS) return "active";
  return "recovery";
}

export function playerPhase(p: Player): Phase {
  if (!p.move || (p.action !== "light" && p.action !== "heavy" && p.action !== "storm")) return "none";
  return phaseOf(MOVES[p.move], p.t);
}

function wrap(a: number): number {
  while (a > Math.PI) a -= 2 * Math.PI;
  while (a < -Math.PI) a += 2 * Math.PI;
  return a;
}

function nearestTarget(w: CombatWorld, range: number): Target | null {
  const p = w.player.ch;
  let best: Target | null = null;
  let bd = range;
  for (const t of w.targets) {
    if (!t.alive) continue;
    const d = Math.hypot(t.x - p.x, t.z - p.z) - t.radius;
    if (d < bd) {
      bd = d;
      best = t;
    }
  }
  return best;
}

/**
 * Attack aim at action start (G1 W11 / F-26 policy, STEP 3-A). The move stick never decides the aim:
 * 1. nearest living target inside SOFT_LOCK_RANGE -> its direction, 2. no target -> the current facing (ch.yaw).
 * The result is stored in aimYaw and composed into ch.yaw, which stays locked for the whole attack
 * (`lockFacing`). Position and velocity are untouched.
 */
export function aimFacing(w: CombatWorld): void {
  const p = w.player;
  const t = nearestTarget(w, SOFT_LOCK_RANGE);
  p.aimYaw = t ? Math.atan2(t.x - p.ch.x, t.z - p.ch.z) : p.ch.yaw;
  p.ch.yaw = p.aimYaw;
}

/** Is a target inside a move's hit shape for the player's current pose? */
export function inHitShape(ch: CharacterState, move: MoveData, t: Target): boolean {
  const dx = t.x - ch.x;
  const dz = t.z - ch.z;
  const dist = Math.hypot(dx, dz);
  if (dist > move.shape.range + t.radius) return false;
  if (t.y + t.height < ch.y + move.shape.minY || t.y > ch.y + move.shape.maxY) return false;
  if (move.shape.arcDeg >= 360 || dist <= t.radius) return true;
  const ang = Math.abs(wrap(Math.atan2(dx, dz) - ch.yaw));
  const allow = ((move.shape.arcDeg / 2) * Math.PI) / 180 + Math.atan2(t.radius, dist);
  return ang <= allow;
}

function startLight(w: CombatWorld, index: number, carry: number): void {
  const p = w.player;
  p.action = "light";
  p.move = LIGHT_CHAIN[index]!;
  p.comboIndex = index;
  p.t = carry;
  p.moveSerial++;
  p.chainQueued = false;
  p.swingHits = 0;
  p.hitKeys.clear();
  aimFacing(w);
  p.stats.swings++;
  w.events.push({ type: "swing", move: p.move, serial: p.moveSerial, time: w.time });
}

function endAction(p: Player): void {
  p.action = "none";
  p.move = null;
  p.t = 0;
  p.chainQueued = false;
}

function startHurt(w: CombatWorld, fromX: number, fromZ: number, damage: number): void {
  const p = w.player;
  if (p.action === "light" || p.action === "heavy" || p.action === "storm") {
    if (p.swingHits === 0 && p.move) {
      p.stats.misses++;
      w.events.push({ type: "miss", move: p.move, time: w.time });
    }
  }
  p.hp -= damage;
  p.stats.hurts++;
  w.events.push({ type: "playerHurt", damage, time: w.time });
  const dx = p.ch.x - fromX;
  const dz = p.ch.z - fromZ;
  const d = Math.hypot(dx, dz) || 1;
  p.ch.vx = (dx / d) * HURT.knockback;
  p.ch.vz = (dz / d) * HURT.knockback;
  p.action = "hurt";
  p.move = null;
  p.t = 0;
  p.chainQueued = false;
  if (p.hp <= 0) {
    p.hp = PLAYER_MAX_HP;
    w.events.push({ type: "playerReset", time: w.time });
  }
}

function canDash(p: Player): boolean {
  if (p.dashCd > 0 || (!p.ch.grounded && p.airDashUsed)) return false;
  const ph = playerPhase(p);
  switch (p.action) {
    case "none":
    case "heavyCharge":
      return true;
    case "light":
      return ph !== "active";
    case "heavy":
      return ph === "recovery";
    case "dash":
      return p.t >= DASH.duration - EPS;
    default:
      return false;
  }
}

function freeOrRecovering(p: Player): boolean {
  if (p.action === "none") return true;
  if (p.action === "light") return playerPhase(p) === "recovery" && !p.chainQueued;
  if (p.action === "dash") return p.t >= DASH.duration - EPS;
  return false;
}

/**
 * Canonical internal combat tick (I24, STEP 2.5). The combat world always advances in ticks of this size:
 * a 30Hz loop runs 2 ticks per step with the same input, so the 30Hz and 60Hz modes produce the same
 * simulation for the same input (identical hit list, damage, target IDs and positions).
 */
export const COMBAT_TICK = 1 / 60;

type CombatInput = InputSnapshot & { worldX: number; worldZ: number };

/**
 * Advance the combat world by one fixed loop step. `input.worldX/Z` is the world-space move vector.
 * If `dt` is an integer multiple of COMBAT_TICK, it is split into that many ticks; press edges (attack,
 * heavyPress, skill, dash, jump) are delivered on the first tick only, held state and axes on every tick.
 * Any other `dt` runs as a single tick (STEP 2 behavior).
 */
export function stepCombat(w: CombatWorld, input: CombatInput, dt: number): void {
  const first = w.events.length;
  const n = Math.round(dt / COMBAT_TICK);
  if (n <= 1 || Math.abs(n * COMBAT_TICK - dt) > 1e-9) {
    stepCombatTick(w, input, dt);
  } else {
    stepCombatTick(w, input, COMBAT_TICK);
    const held: CombatInput = { ...input, jump: false, attack: false, heavyPress: false, skill: false, dash: false };
    for (let i = 1; i < n; i++) stepCombatTick(w, held, COMBAT_TICK);
  }
  for (let i = first; i < w.events.length; i++) {
    const e = w.events[i]!;
    e.tickTime ??= e.time;
    e.time = w.time;
  }
}

function stepCombatTick(w: CombatWorld, input: CombatInput, dt: number): void {
  w.time += dt;
  const p = w.player;
  const ch = p.ch;

  // 1. Buffers (presses latched by InputBuffer arrive here exactly once).
  if (input.attack) p.buf.light = COMBO.buffer;
  if (input.heavyPress) p.buf.heavy = COMBO.buffer;
  if (input.skill) p.buf.storm = COMBO.buffer;
  if (input.dash) p.buf.dash = COMBO.buffer;

  // Hitstop consumes part (or all) of this step; the remainder advances the simulation, so total
  // simulated time is identical at 30Hz and 60Hz.
  let simDt = dt;
  if (p.hitstop > 0) {
    const use = Math.min(p.hitstop, dt);
    p.hitstop -= use;
    simDt = dt - use;
  }

  if (simDt > 1e-9) {
    for (const k of ["light", "heavy", "storm", "dash"] as const) p.buf[k] = Math.max(0, p.buf[k] - simDt);
    p.dashCd = Math.max(0, p.dashCd - simDt);
    p.stormCd = Math.max(0, p.stormCd - simDt);
    p.iframeT = Math.max(0, p.iframeT - simDt);
    p.sinceLightEnd += simDt;

    const ix = input.worldX;
    const iz = input.worldZ;

    // 2. Action start by priority: dash > storm > heavy > light (jump is handled by the controller).
    if (p.buf.dash > 0 && canDash(p)) {
      if (p.action === "light" && p.swingHits === 0 && p.move && playerPhase(p) !== "startup") {
        p.stats.misses++;
        w.events.push({ type: "miss", move: p.move, time: w.time });
      }
      p.buf.dash = 0;
      p.action = "dash";
      p.move = null;
      p.t = 0;
      p.chainQueued = false;
      p.dashCd = DASH.cooldown;
      p.iframeT = DASH.iframes;
      if (!ch.grounded) p.airDashUsed = true;
      const il = Math.hypot(ix, iz);
      p.dashDirX = il > 0.2 ? ix / il : Math.sin(ch.yaw);
      p.dashDirZ = il > 0.2 ? iz / il : Math.cos(ch.yaw);
      ch.yaw = Math.atan2(p.dashDirX, p.dashDirZ);
      ch.vy = 0; // horizontal dash: cancel vertical speed
      p.stats.dashes++;
      w.events.push({ type: "dash", time: w.time });
    } else if (p.buf.storm > 0 && p.stormCd <= 0 && freeOrRecovering(p)) {
      p.buf.storm = 0;
      p.action = "storm";
      p.move = "STORM";
      p.t = 0;
      p.moveSerial++;
      p.swingHits = 0;
      p.hitKeys.clear();
      p.stormCd = STORM_COOLDOWN;
      aimFacing(w);
      p.stats.storms++;
      w.events.push({ type: "stormStart", time: w.time });
    } else if (p.buf.heavy > 0 && freeOrRecovering(p)) {
      p.buf.heavy = 0;
      p.action = "heavyCharge";
      p.move = null;
      p.t = 0;
      p.chargeT = 0;
      p.chargeAtRelease = -1;
      p.chainQueued = false;
      w.events.push({ type: "heavyCharge", time: w.time });
    } else if (p.buf.light > 0) {
      if (p.action === "light") {
        if (p.comboIndex < LIGHT_CHAIN.length - 1 && !p.chainQueued) {
          p.chainQueued = true;
          p.buf.light = 0;
        }
      } else if (p.action === "none" || (p.action === "dash" && p.t >= DASH.duration - EPS)) {
        p.buf.light = 0;
        const next =
          p.sinceLightEnd <= COMBO.linkWindow && p.lastComboIndex >= 0 && p.lastComboIndex < LIGHT_CHAIN.length - 1
            ? p.lastComboIndex + 1
            : 0;
        startLight(w, next, 0);
      }
    }

    // 3. Movement modifiers for the current action.
    const mods: StepModifiers = {};
    const ph = playerPhase(p);
    const fwdX = Math.sin(ch.yaw);
    const fwdZ = Math.cos(ch.yaw);
    // Lunge never closes in past LUNGE_STOP of the nearest target's surface. The speed is capped so the
    // stop point is exact (independent of the simulation rate).
    const lungeCap = (lunge: number): number => {
      const t = nearestTarget(w, Infinity);
      if (!t) return lunge;
      const gap = Math.hypot(t.x - ch.x, t.z - ch.z) - t.radius - LUNGE_STOP;
      return Math.max(0, Math.min(lunge, gap / simDt));
    };
    switch (p.action) {
      case "light":
      case "heavy": {
        const m = MOVES[p.move!];
        mods.lockFacing = true;
        mods.allowJump = ph === "recovery";
        // Lunge only for the part of this step inside startup+active, so its length is exact at any rate.
        const lungeFrac = Math.max(0, Math.min(1, (m.startup + m.active - p.t) / simDt));
        if (lungeFrac > EPS) {
          const v = lungeCap(m.lunge) * lungeFrac;
          mods.velocityOverride = { x: fwdX * v, z: fwdZ * v };
        } else mods.speedScale = m.moveScale;
        break;
      }
      case "heavyCharge":
        mods.speedScale = 0.25;
        mods.allowJump = false;
        break;
      case "storm":
        mods.speedScale = MOVES.STORM.moveScale;
        mods.lockFacing = true;
        mods.allowJump = false;
        break;
      case "dash":
        if (p.t < DASH.duration - EPS) {
          mods.velocityOverride = { x: p.dashDirX * DASH.speed, z: p.dashDirZ * DASH.speed };
          mods.gravityScale = 0;
          mods.lockFacing = true;
          mods.allowJump = false;
        }
        break;
      case "hurt":
        mods.speedScale = 0;
        mods.lockFacing = true;
        mods.allowJump = false;
        break;
      default:
        break;
    }
    const res = stepCharacter(ch, input, simDt, w.params, w.obstacles, w.terrain, mods);
    // Leaving the dash burst: carry at most walk speed so the dash does not slide.
    if (p.action === "dash" && p.t + simDt >= DASH.duration - EPS && p.t < DASH.duration - EPS) {
      const s = Math.hypot(ch.vx, ch.vz);
      const cap = w.params.walkSpeed;
      if (s > cap) {
        ch.vx *= cap / s;
        ch.vz *= cap / s;
      }
    }
    if (res.jumped && p.action !== "none") endAction(p);
    if (res.landed) {
      p.landT = 0;
      p.airDashUsed = false;
    }
    if (ch.grounded) p.airDashUsed = false;

    // Player vs targets: keep the player outside target circles.
    for (const t of w.targets) {
      if (!t.alive) continue;
      const dx = ch.x - t.x;
      const dz = ch.z - t.z;
      const d = Math.hypot(dx, dz);
      const minD = w.params.radius + t.radius;
      if (d < minD) {
        const k = d > 1e-6 ? (minD - d) / d : 0;
        ch.x += dx * k;
        ch.z += dz * k;
      }
    }

    // 4. Advance action time and resolve hit windows over [tPrev, t].
    const tPrev = p.t;
    p.t += simDt;
    if (p.action === "heavyCharge") {
      p.chargeT += simDt;
      if (!input.heavyHeld && p.chargeAtRelease < 0) p.chargeAtRelease = p.chargeT - simDt;
      const atMax = p.chargeT >= HEAVY.maxCharge - EPS;
      if (atMax || (!input.heavyHeld && p.chargeT >= HEAVY.minCharge - EPS)) {
        // A release before minCharge fires exactly at minCharge; the auto-release fires exactly at
        // maxCharge. The time past that point carries into the slash, so timing is rate independent.
        const releasedEarly = !input.heavyHeld && p.chargeAtRelease >= 0 && p.chargeAtRelease < HEAVY.minCharge;
        const charge = atMax ? HEAVY.maxCharge : releasedEarly ? HEAVY.minCharge : p.chargeT;
        const carry = Math.max(0, p.chargeT - charge);
        p.heavyDamage = heavyDamage(charge);
        p.action = "heavy";
        p.move = "HEAVY";
        p.moveSerial++;
        p.t = carry;
        p.swingHits = 0;
        p.hitKeys.clear();
        aimFacing(w);
        p.stats.heavies++;
        if (carry > 0) resolveHits(w, 0, carry);
        w.events.push({ type: "heavyRelease", charge, damage: p.heavyDamage, time: w.time });
        w.events.push({ type: "swing", move: "HEAVY", serial: p.moveSerial, time: w.time });
      }
    } else if (p.move && (p.action === "light" || p.action === "heavy" || p.action === "storm")) {
      resolveHits(w, tPrev, p.t);
      const m = MOVES[p.move];
      if (p.action === "light" && p.chainQueued && p.t >= m.cancelAt - EPS && p.comboIndex < LIGHT_CHAIN.length - 1) {
        if (p.swingHits === 0) {
          p.stats.misses++;
          w.events.push({ type: "miss", move: p.move, time: w.time });
        }
        startLight(w, p.comboIndex + 1, Math.max(0, p.t - m.cancelAt));
        if (p.comboIndex === LIGHT_CHAIN.length - 1) {
          p.stats.combos4++;
          w.events.push({ type: "combo4", time: w.time });
        }
      } else if (p.t >= moveTotal(p.move) - EPS) {
        if (p.action === "storm") {
          p.stats.stormHitsTotal += p.swingHits;
          w.events.push({ type: "stormEnd", hits: p.swingHits, time: w.time });
          if (p.swingHits === 0) p.stats.misses++;
        } else if (p.swingHits === 0) {
          p.stats.misses++;
          w.events.push({ type: "miss", move: p.move, time: w.time });
        }
        if (p.action === "light") {
          p.lastComboIndex = p.comboIndex === LIGHT_CHAIN.length - 1 ? -1 : p.comboIndex;
          p.sinceLightEnd = 0;
        }
        endAction(p);
      }
    } else if (p.action === "dash" && p.t >= DASH.duration + DASH.recovery - EPS) {
      endAction(p);
    } else if (p.action === "hurt" && p.t >= HURT.duration - EPS) {
      endAction(p);
    }

    updateLocomotion(p, input, simDt, res.jumped);
  }

  // 5. Targets.
  for (const t of w.targets) stepTarget(w, t, dt);

  // 6. Animation state.
  tickAnimClock(p, simDt);
  p.anim = animationFor(p);
}

function resolveHits(w: CombatWorld, t0: number, t1: number): void {
  const p = w.player;
  const m = MOVES[p.move!];
  m.windows.forEach((win, i) => {
    if (t1 < win.start - EPS || t0 >= win.end - EPS) return;
    for (const t of w.targets) {
      if (!t.alive) continue;
      const key = `${p.moveSerial}:${i}:${t.id}`;
      if (p.hitKeys.has(key)) continue;
      if (!inHitShape(p.ch, m, t)) continue;
      p.hitKeys.add(key);
      const damage = p.move === "HEAVY" ? p.heavyDamage : win.damage;
      let dx = t.x - p.ch.x;
      let dz = t.z - p.ch.z;
      const d = Math.hypot(dx, dz);
      if (d < 1e-6) {
        dx = Math.sin(p.ch.yaw);
        dz = Math.cos(p.ch.yaw);
      } else {
        dx /= d;
        dz /= d;
      }
      t.hp -= damage;
      t.hitsTaken++;
      t.damageTaken += damage;
      t.vx = dx * win.knockback;
      t.vz = dz * win.knockback;
      t.hitstun = Math.max(t.hitstun, win.hitstun);
      t.hitstop = Math.max(t.hitstop, win.hitstop);
      t.sinceHit = 0;
      t.lastHitDirX = dx;
      t.lastHitDirZ = dz;
      t.lastHitHeavy = p.move === "HEAVY" || (p.move === "STORM" && i === m.windows.length - 1);
      t.pulseT = 0;
      t.warned = false;
      p.hitstop = Math.max(p.hitstop, win.hitstop);
      p.swingHits++;
      p.stats.hits++;
      p.stats.damage += damage;
      w.events.push({
        type: "hit",
        move: p.move!,
        window: i,
        target: t.id,
        damage,
        x: t.x,
        y: t.y + t.height * 0.6,
        z: t.z,
        heavy: t.lastHitHeavy,
        time: w.time,
      });
      if (t.hp <= 0) {
        t.alive = false;
        t.respawnT = TARGET_RESPAWN_SEC;
        p.stats.kills++;
        w.events.push({ type: "kill", target: t.id, time: w.time });
      }
    }
  });
}

function stepTarget(w: CombatWorld, t: Target, dt: number): void {
  t.sinceHit += dt;
  if (!t.alive) {
    t.respawnT -= dt;
    if (t.respawnT <= 0) {
      Object.assign(t, createTarget(t.id, t.kind, t.homeX, t.homeZ, w.terrain));
      w.events.push({ type: "respawn", target: t.id, time: w.time });
    }
    return;
  }
  let simDt = dt;
  if (t.hitstop > 0) {
    const use = Math.min(t.hitstop, dt);
    t.hitstop -= use;
    simDt = dt - use;
  }
  if (simDt <= 1e-9) return;
  t.hitstun = Math.max(0, t.hitstun - simDt);

  // Knockback with constant deceleration, integrated exactly (rate independent).
  const s = Math.hypot(t.vx, t.vz);
  if (s > 1e-6) {
    const ux = t.vx / s;
    const uz = t.vz / s;
    const tStop = s / KNOCKBACK_DECEL;
    const tt = Math.min(simDt, tStop);
    const dist = s * tt - 0.5 * KNOCKBACK_DECEL * tt * tt;
    const ns = Math.max(0, s - KNOCKBACK_DECEL * simDt);
    const [rx, rz] = resolveWalls(t.x + ux * dist, t.z + uz * dist, t.y, { ...w.params, radius: t.radius }, w.obstacles);
    t.x = Math.max(-WORLD_HALF_SIZE + t.radius, Math.min(WORLD_HALF_SIZE - t.radius, rx));
    t.z = Math.max(-WORLD_HALF_SIZE + t.radius, Math.min(WORLD_HALF_SIZE - t.radius, rz));
    t.vx = ux * ns;
    t.vz = uz * ns;
    t.y = w.terrain(t.x, t.z);
  }

  if (t.kind === "drone" && t.hitstun <= 0) {
    const p = w.player;
    const d = Math.hypot(p.ch.x - t.x, p.ch.z - t.z);
    if (d <= DRONE.range || t.pulseT > 0) {
      t.pulseT += simDt;
      if (!t.warned && t.pulseT >= DRONE.chargeSec) {
        t.warned = true;
        w.events.push({ type: "pulseWarn", target: t.id, time: w.time });
      }
      if (t.pulseT >= DRONE.chargeSec + DRONE.warnSec) {
        const inRange = d <= DRONE.radius + w.params.radius;
        const dodged = inRange && p.iframeT > 0;
        const hitPlayer = inRange && !dodged;
        if (dodged) p.stats.dodges++;
        w.events.push({ type: "pulse", target: t.id, hitPlayer, dodged, time: w.time });
        if (hitPlayer) startHurt(w, t.x, t.z, DRONE.damage);
        t.pulseT = 0;
        t.warned = false;
      }
    }
  }
}

const WALK_STRIDE = 1.8;
const RUN_STRIDE = 3.6;

function updateLocomotion(p: Player, input: InputSnapshot & { worldX: number; worldZ: number }, dt: number, jumped: boolean): void {
  const ch = p.ch;
  const inMag = Math.hypot(input.worldX, input.worldZ);
  const moving = inMag > 0.1;
  const speed = Math.hypot(ch.vx, ch.vz);
  p.landT += dt;
  p.moveT += dt;
  p.stopT += dt;
  p.turnT = Math.max(0, p.turnT - dt);
  p.airT = ch.grounded ? 0 : p.airT + dt;
  if (jumped) p.airT = 0;
  if (moving && !p.wasMoving) p.moveT = 0;
  if (!moving && p.wasMoving) {
    p.stopT = 0;
    p.stopFromSpeed = speed;
  }
  if (moving && speed > 2 && p.action === "none") {
    const want = Math.atan2(input.worldX, input.worldZ);
    if (Math.abs(wrap(want - ch.yaw)) > (120 * Math.PI) / 180 && p.turnT <= 0) p.turnT = 0.18;
  }
  p.wasMoving = moving;
  const stride = speed < 3.5 ? WALK_STRIDE : RUN_STRIDE;
  p.loco.phase = (p.loco.phase + (speed * dt) / stride) % 1;
}

function locomotionClip(p: Player): string {
  const ch = p.ch;
  if (!ch.grounded) return ch.vy > 0 ? "Jump" : "Fall";
  if (p.landT < 0.15) return "Land";
  if (p.turnT > 0) return "Turn";
  const speed = Math.hypot(ch.vx, ch.vz);
  if (p.wasMoving && p.moveT < 0.15 && speed < 4) return "Start";
  if (!p.wasMoving && p.stopT < 0.2 && p.stopFromSpeed > 2) return "Stop";
  if (speed < 0.3) return "Idle";
  return speed < 3.5 ? "Walk" : "Run";
}

const CLIP_DURATION: Record<string, number> = { Idle: 2, Walk: 1, Run: 0.6, Fall: 0.6 };

/** Clip + clip-local time. Attack clips use the action time directly (hitbox sync by construction). */
export function animationFor(p: Player): { clip: string; t: number } {
  switch (p.action) {
    case "light":
    case "heavy":
    case "storm":
      return { clip: MOVES[p.move!].clip, t: p.t };
    case "heavyCharge":
      return { clip: "HeavyCharge", t: Math.min(p.chargeT, HEAVY.minCharge) };
    case "dash":
      return { clip: "Dash", t: p.t };
    case "hurt":
      return { clip: "Hurt", t: p.t };
    default:
      break;
  }
  const clip = locomotionClip(p);
  if (clip !== p.loco.state) {
    p.loco.state = clip;
    p.loco.t = 0;
  }
  let t: number;
  switch (clip) {
    case "Walk":
    case "Run":
      t = p.loco.phase * CLIP_DURATION[clip]!;
      break;
    case "Jump":
      t = p.airT;
      break;
    case "Land":
      t = p.landT;
      break;
    case "Turn":
      t = 0.18 - p.turnT;
      break;
    case "Start":
      t = p.moveT;
      break;
    case "Stop":
      t = p.stopT;
      break;
    default:
      t = p.loco.t;
  }
  return { clip, t };
}

/** Advance looping locomotion clocks that are not distance driven (render-independent, called per step). */
export function tickAnimClock(p: Player, dt: number): void {
  p.loco.t += dt;
  const d = CLIP_DURATION[p.loco.state];
  if (d) p.loco.t %= d;
}
