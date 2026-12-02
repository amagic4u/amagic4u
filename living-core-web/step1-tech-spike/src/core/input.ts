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
}

export interface InputStats {
  jumpPresses: number;
  jumpConsumed: number;
  heldClears: number;
}

export class InputBuffer {
  private readonly axes = new Map<string, { x: number; y: number }>();
  private pendingJumps = 0;
  readonly stats: InputStats = { jumpPresses: 0, jumpConsumed: 0, heldClears: 0 };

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
    return { moveX: x, moveY: y, jump };
  }
}
