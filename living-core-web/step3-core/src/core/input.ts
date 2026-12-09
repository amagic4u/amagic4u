/**
 * Input buffer between device events (asynchronous, any rate) and the fixed-step simulation.
 *
 * - Held axes: latest value per source, combined (clamped to unit length).
 * - Edge actions (jump): counted on press and latched until a simulation step consumes them,
 *   so a press+release that happens between two steps (or during a frame with zero steps) is not lost.
 */

export interface InputSnapshot {
  /** Camera-relative strafe axis, -1..1 (right positive). */
  moveX: number;
  /** Camera-relative forward axis, -1..1 (forward positive). */
  moveY: number;
  jump: boolean;
  /** STEP 2 action edges (latched until a step consumes them). Optional so STEP 1 callers are unchanged. */
  attack?: boolean;
  heavyPress?: boolean;
  skill?: boolean;
  dash?: boolean;
  /** STEP 2 held state: heavy attack button is down. */
  heavyHeld?: boolean;
}

export type ActionName = "attack" | "heavy" | "skill" | "dash";

export interface InputStats {
  jumpPresses: number;
  jumpConsumed: number;
  heldClears: number;
  /** Per action: presses received / presses consumed by a simulation step. */
  actionPresses: Record<ActionName, number>;
  actionConsumed: Record<ActionName, number>;
}

export class InputBuffer {
  private readonly axes = new Map<string, { x: number; y: number }>();
  private pendingJumps = 0;
  private readonly pending: Record<ActionName, number> = { attack: 0, heavy: 0, skill: 0, dash: 0 };
  private readonly heavyHolders = new Set<string>();
  readonly stats: InputStats = {
    jumpPresses: 0,
    jumpConsumed: 0,
    heldClears: 0,
    actionPresses: { attack: 0, heavy: 0, skill: 0, dash: 0 },
    actionConsumed: { attack: 0, heavy: 0, skill: 0, dash: 0 },
  };

  /** Edge press of a STEP 2 action. */
  pressAction(a: ActionName): void {
    this.pending[a]++;
    this.stats.actionPresses[a]++;
  }

  /** Heavy attack is press-and-hold; each source (key, touch pointer) tracks its own hold. */
  setHeavyHeld(source: string, down: boolean): void {
    if (down) {
      if (!this.heavyHolders.has(source)) this.pressAction("heavy");
      this.heavyHolders.add(source);
    } else this.heavyHolders.delete(source);
  }

  setAxis(source: string, x: number, y: number): void {
    const cx = Number.isFinite(x) ? Math.max(-1, Math.min(1, x)) : 0;
    const cy = Number.isFinite(y) ? Math.max(-1, Math.min(1, y)) : 0;
    if (cx === 0 && cy === 0) this.axes.delete(source);
    else this.axes.set(source, { x: cx, y: cy });
  }

  pressJump(): void {
    this.pendingJumps++;
    this.stats.jumpPresses++;
  }

  /** Release all held inputs (blur / tab hidden) to avoid stuck keys. Latched edges are dropped too. */
  clearHeld(): void {
    this.axes.clear();
    this.pendingJumps = 0;
    this.heavyHolders.clear();
    for (const k of Object.keys(this.pending) as ActionName[]) this.pending[k] = 0;
    this.stats.heldClears++;
  }

  /** Called exactly once per simulation step. Consumes latched edge actions. */
  sampleForStep(): InputSnapshot {
    let x = 0;
    let y = 0;
    for (const a of this.axes.values()) {
      x += a.x;
      y += a.y;
    }
    const len = Math.hypot(x, y);
    if (len > 1) {
      x /= len;
      y /= len;
    }
    const jump = this.pendingJumps > 0;
    if (jump) {
      this.stats.jumpConsumed += this.pendingJumps;
      this.pendingJumps = 0;
    }
    const take = (a: ActionName): boolean => {
      const n = this.pending[a];
      if (n === 0) return false;
      this.stats.actionConsumed[a] += n;
      this.pending[a] = 0;
      return true;
    };
    return {
      moveX: x,
      moveY: y,
      jump,
      attack: take("attack"),
      heavyPress: take("heavy"),
      skill: take("skill"),
      dash: take("dash"),
      heavyHeld: this.heavyHolders.size > 0,
    };
  }
}

/** Camera-relative stick axes to a world XZ vector using a fixed forward basis (STEP 3-A, pure). */
export function moveToWorld(fwd: { x: number; z: number }, moveX: number, moveY: number): { x: number; z: number } {
  const right = { x: fwd.z, z: -fwd.x };
  return { x: right.x * moveX + fwd.x * moveY, z: right.z * moveX + fwd.z * moveY };
}
