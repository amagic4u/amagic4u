/**
 * Scripted combat runs shared by unit tests and the on-device verification panel (pure).
 */
import { DEFAULT_CHARACTER_PARAMS } from "../core/character";
import type { Obstacle } from "../core/world";
import { createPlayer, createTarget, stepCombat, type CombatEvent, type CombatWorld, type Target } from "./combat";

export const flatTerrain = (): number => 0;

export interface ScriptInput {
  /** World-space move vector. */
  move?: [number, number];
  attackAt?: number[];
  heavyHold?: [number, number][];
  skillAt?: number[];
  dashAt?: number[];
  jumpAt?: number[];
}

export function makeTestWorld(targets: Array<[string, Target["kind"], number, number]>, obstacles: readonly Obstacle[] = []): CombatWorld {
  return {
    time: 0,
    player: createPlayer(0, 0, flatTerrain),
    targets: targets.map(([id, kind, x, z]) => createTarget(id, kind, x, z, flatTerrain)),
    obstacles,
    terrain: flatTerrain,
    params: DEFAULT_CHARACTER_PARAMS,
    events: [],
  };
}

export interface RunResult {
  world: CombatWorld;
  events: CombatEvent[];
  /** Per-step snapshots of the player's animation (time, clip, clip time, action, move). */
  anim: Array<{ time: number; clip: string; t: number; action: string; move: string | null }>;
}

/** Run `seconds` of simulation at `hz` with edge presses fired on the first step at/after each time. */
export function runScript(world: CombatWorld, hz: number, seconds: number, script: ScriptInput | ((time: number) => ScriptInput)): RunResult {
  const dt = 1 / hz;
  const steps = Math.round(seconds * hz);
  const fired = new Set<string>();
  const anim: RunResult["anim"] = [];
  const events: CombatEvent[] = [];
  const edge = (key: string, times: number[] | undefined, now: number): boolean => {
    if (!times) return false;
    let hit = false;
    times.forEach((t, i) => {
      const k = `${key}${i}`;
      if (!fired.has(k) && now + 1e-9 >= t) {
        fired.add(k);
        hit = true;
      }
    });
    return hit;
  };
  for (let i = 0; i < steps; i++) {
    const now = i * dt;
    const sc = typeof script === "function" ? script(now) : script;
    const [mx, mz] = sc.move ?? [0, 0];
    const holds = sc.heavyHold ?? [];
    const heavyPress = edge("h", holds.map((h) => h[0]), now);
    const heavyHeld = holds.some(([a, b]) => now + 1e-9 >= a && now < b);
    stepCombat(
      world,
      {
        moveX: 0,
        moveY: 0,
        worldX: mx,
        worldZ: mz,
        jump: edge("j", sc.jumpAt, now),
        attack: edge("a", sc.attackAt, now),
        heavyPress,
        heavyHeld,
        skill: edge("s", sc.skillAt, now),
        dash: edge("d", sc.dashAt, now),
      },
      dt,
    );
    const p = world.player;
    anim.push({ time: world.time, clip: p.anim.clip, t: p.anim.t, action: p.action, move: p.move });
    events.push(...world.events);
    world.events.length = 0;
  }
  return { world, events, anim };
}
