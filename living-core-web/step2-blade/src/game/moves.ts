/**
 * BLADE combat frame data (seconds). Single source of truth for:
 *  - the simulation (phase boundaries, hit windows, damage, reactions),
 *  - the animation clips (key times are derived from these numbers in src/blade/clips.ts),
 *  - the unit tests that check animation / hitbox synchronisation.
 *
 * No imports: this file is also loaded by the GLB generator (node --experimental-strip-types).
 */

export type MoveId = "L1" | "L2" | "L3" | "L4" | "HEAVY" | "STORM";

export interface HitShape {
  /** Horizontal reach from the character centre (m). */
  range: number;
  /** Full horizontal arc in degrees, centred on facing. 360 = all around. */
  arcDeg: number;
  /** Vertical band relative to feet (m). */
  minY: number;
  maxY: number;
}

export interface HitWindow {
  /** Window start / end, seconds since the move started. A target can be hit once per window. */
  start: number;
  end: number;
  damage: number;
  /** Knockback speed given to the target (m/s). */
  knockback: number;
  /** Target stagger duration (s). */
  hitstun: number;
  /** Attacker + target freeze on hit (s). */
  hitstop: number;
}

export interface MoveData {
  id: MoveId;
  /** Display name used in UI / reports. */
  name: string;
  /** Animation clip name inside BLADE_blockout_v0.glb. */
  clip: string;
  startup: number;
  active: number;
  recovery: number;
  shape: HitShape;
  windows: HitWindow[];
  /** Forward lunge speed during startup+active (m/s). */
  lunge: number;
  /** Multiplier on walk speed while the move runs. */
  moveScale: number;
  /** Next light attack may be queued from this time; the chain transition happens at `cancelAt`. */
  cancelAt: number;
}

const total = (m: { startup: number; active: number; recovery: number }) => m.startup + m.active + m.recovery;

function light(
  id: "L1" | "L2" | "L3" | "L4",
  name: string,
  startup: number,
  active: number,
  recovery: number,
  shape: HitShape,
  damage: number,
  knockback: number,
  hitstun: number,
  hitstop: number,
): MoveData {
  return {
    id,
    name,
    clip: `Attack${id.slice(1)}`,
    startup,
    active,
    recovery,
    shape,
    windows: [{ start: startup, end: startup + active, damage, knockback, hitstun, hitstop }],
    lunge: 2.5,
    moveScale: 0.15,
    cancelAt: startup + active + 0.05,
  };
}

const BAND = { minY: -0.3, maxY: 2.2 };

export const MOVES: Record<MoveId, MoveData> = {
  L1: light("L1", "좌측 베기", 0.1, 0.08, 0.22, { range: 2.2, arcDeg: 180, ...BAND }, 10, 2.5, 0.25, 0.04),
  L2: light("L2", "우측 베기", 0.09, 0.08, 0.22, { range: 2.2, arcDeg: 180, ...BAND }, 10, 2.5, 0.25, 0.04),
  L3: light("L3", "교차 베기", 0.12, 0.1, 0.26, { range: 2.4, arcDeg: 150, ...BAND }, 14, 3.5, 0.3, 0.05),
  L4: light("L4", "회전 베기", 0.14, 0.18, 0.38, { range: 2.6, arcDeg: 360, ...BAND }, 22, 7, 0.5, 0.07),
  HEAVY: {
    id: "HEAVY",
    name: "강공격",
    clip: "HeavySlash",
    startup: 0.06,
    active: 0.12,
    recovery: 0.45,
    shape: { range: 3.0, arcDeg: 120, ...BAND },
    // Damage is scaled by charge at runtime (see heavyDamage()).
    windows: [{ start: 0.06, end: 0.18, damage: 30, knockback: 9, hitstun: 0.8, hitstop: 0.1 }],
    lunge: 4,
    moveScale: 0,
    cancelAt: Infinity,
  },
  STORM: {
    id: "STORM",
    name: "Storm Breaker",
    clip: "StormBreaker",
    startup: 0.2,
    active: 0.88,
    recovery: 0.32,
    shape: { range: 3.5, arcDeg: 360, minY: -0.5, maxY: 2.6 },
    windows: [0.2, 0.4, 0.6, 0.8, 1.0].map((t, i) => ({
      start: t,
      end: t + 0.08,
      damage: i === 4 ? 20 : 12,
      knockback: i === 4 ? 7 : 1.5,
      hitstun: i === 4 ? 0.6 : 0.3,
      hitstop: i === 4 ? 0.06 : 0.02,
    })),
    lunge: 0,
    moveScale: 0.45,
    cancelAt: Infinity,
  },
};

export const LIGHT_CHAIN: readonly MoveId[] = ["L1", "L2", "L3", "L4"];

export const HEAVY = {
  /** Charge time before the slash can release. */
  minCharge: 0.35,
  /** Charge is capped here; the slash fires automatically. */
  maxCharge: 1.2,
  minDamage: 30,
  maxDamage: 50,
} as const;

export function heavyDamage(chargeSec: number): number {
  const k = Math.max(0, Math.min(1, (chargeSec - HEAVY.minCharge) / (HEAVY.maxCharge - HEAVY.minCharge)));
  return Math.round(HEAVY.minDamage + (HEAVY.maxDamage - HEAVY.minDamage) * k);
}

export const STORM_COOLDOWN = 8;

export const DASH = {
  duration: 0.2,
  /** Recovery after the burst during which the dash clip finishes (movement allowed). */
  recovery: 0.1,
  speed: 16,
  /** Invulnerable from dash start for this long. */
  iframes: 0.18,
  cooldown: 0.45,
} as const;

export const COMBO = {
  /** After a light attack ends, the next light press within this time continues the chain. */
  linkWindow: 0.3,
  /** Input buffer: a press stays valid this long while it cannot start yet. */
  buffer: 0.2,
} as const;

export const HURT = { duration: 0.35, knockback: 6 } as const;

export const PLAYER_MAX_HP = 100;

/** Input priority when several actions are buffered on the same step (index 0 = highest). */
export const ACTION_PRIORITY = ["dash", "storm", "heavy", "light", "jump"] as const;

export function moveTotal(id: MoveId): number {
  return total(MOVES[id]);
}
