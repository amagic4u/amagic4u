/**
 * Per-frame timing ring buffer. Definitions (also in docs/step1/07-metric-definitions.md):
 *
 *   intervalMs   wall time between the starts of two consecutive render-loop callbacks
 *                (requestAnimationFrame cadence; includes GPU wait, compositor, vsync, other tabs).
 *   cpuFrameMs   wall time from the start to the end of OUR render-loop callback on the main thread:
 *                input handling + fixed simulation steps + interpolation + scene.render() command
 *                submission. Excludes GPU execution, buffer swap/present and idle time until vsync.
 *   steps        fixed simulation steps executed in that frame.
 */
export interface FrameRecord {
  t: number;
  intervalMs: number;
  cpuFrameMs: number;
  steps: number;
}

export interface FrameWindowStats {
  windowMs: number;
  frames: number;
  fps: number;
  intervalP50: number;
  intervalP95: number;
  intervalP99: number;
  intervalMax: number;
  /** Frames whose interval exceeded 2x the window median (visible hitches). */
  longFrames: number;
  cpuAvg: number;
  cpuP95: number;
  cpuMax: number;
  simSteps: number;
  simStepsPerSec: number;
  maxStepsInFrame: number;
}

const round = (v: number, d = 2) => {
  const k = 10 ** d;
  return Math.round(v * k) / k;
};

function pct(sorted: number[], p: number): number {
  if (!sorted.length) return 0;
  const i = Math.min(sorted.length - 1, Math.max(0, Math.ceil((p / 100) * sorted.length) - 1));
  return sorted[i]!;
}

export class FrameStats {
  private readonly buf: FrameRecord[] = [];
  constructor(private readonly cap = 4000) {}

  push(r: FrameRecord): void {
    this.buf.push(r);
    if (this.buf.length > this.cap) this.buf.shift();
  }

  window(windowMs: number, now = performance.now()): FrameWindowStats {
    const from = now - windowMs;
    const rs = this.buf.filter((r) => r.t >= from);
    const iv = rs.map((r) => r.intervalMs).sort((a, b) => a - b);
    const cpu = rs.map((r) => r.cpuFrameMs).sort((a, b) => a - b);
    const span = rs.length ? Math.max(1, rs.reduce((s, r) => s + r.intervalMs, 0)) : windowMs;
    const steps = rs.reduce((s, r) => s + r.steps, 0);
    const med = pct(iv, 50);
    return {
      windowMs,
      frames: rs.length,
      fps: round((rs.length * 1000) / span, 1),
      intervalP50: round(med),
      intervalP95: round(pct(iv, 95)),
      intervalP99: round(pct(iv, 99)),
      intervalMax: round(iv.at(-1) ?? 0),
      longFrames: iv.filter((v) => v > 2 * med).length,
      cpuAvg: round(cpu.reduce((s, v) => s + v, 0) / Math.max(1, cpu.length), 3),
      cpuP95: round(pct(cpu, 95), 3),
      cpuMax: round(cpu.at(-1) ?? 0, 3),
      simSteps: steps,
      simStepsPerSec: round((steps * 1000) / span, 1),
      maxStepsInFrame: rs.reduce((m, r) => Math.max(m, r.steps), 0),
    };
  }
}
