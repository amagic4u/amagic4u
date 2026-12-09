/**
 * Fixed-timestep simulation driver with variable-rate rendering.
 * Engine independent: no Babylon.js import allowed in src/core.
 */

export interface LoopConfig {
  /** Simulation frequency in Hz (60 default, 30 alternative). */
  hz: number;
  /** Frame delta larger than this is clamped (the excess is discarded, not simulated). */
  maxFrameDeltaMs: number;
  /** Upper bound of simulation steps executed in one rendered frame (spiral-of-death guard). */
  maxStepsPerFrame: number;
}

export interface LoopStats {
  frames: number;
  steps: number;
  /** Frames whose raw delta exceeded maxFrameDeltaMs. */
  clampedFrames: number;
  /** Frames where maxStepsPerFrame was reached and backlog was discarded. */
  stepCapFrames: number;
  /** Total wall time intentionally not simulated (clamp + step cap), in ms. */
  droppedMs: number;
  /** Accumulated CPU time spent inside the step callback, in ms. */
  stepCostMs: number;
  /** Largest single step cost observed, in ms. */
  maxStepCostMs: number;
  pauses: number;
  /** Number of runtime simulation-rate changes (reconfigure). */
  rateChanges: number;
}

export type StepFn = (dtSec: number, stepIndex: number) => void;
export type Clock = () => number;

export function defaultLoopConfig(hz: number): LoopConfig {
  const safeHz = hz === 30 ? 30 : 60;
  return {
    hz: safeHz,
    maxFrameDeltaMs: 250,
    // 60Hz: up to 5 steps (83.3ms) per frame -> real-time down to 12 fps.
    // 30Hz: up to 3 steps (100ms) per frame -> real-time down to 10 fps.
    maxStepsPerFrame: safeHz === 60 ? 5 : 3,
  };
}

export class FixedStepLoop {
  private cfg: LoopConfig;
  private dt: number;
  readonly stats: LoopStats = {
    frames: 0,
    steps: 0,
    clampedFrames: 0,
    stepCapFrames: 0,
    droppedMs: 0,
    stepCostMs: 0,
    maxStepCostMs: 0,
    pauses: 0,
    rateChanges: 0,
  };
  private accumulatorMs = 0;
  private paused = false;
  private totalSteps = 0;

  constructor(config: LoopConfig, private readonly step: StepFn, private readonly clock: Clock = () => performance.now()) {
    if (!(config.hz > 0) || !(config.maxFrameDeltaMs > 0) || !(config.maxStepsPerFrame >= 1)) {
      throw new RangeError("Invalid loop configuration");
    }
    this.cfg = { ...config };
    this.dt = 1000 / config.hz;
  }

  get config(): Readonly<LoopConfig> {
    return this.cfg;
  }

  get dtMs(): number {
    return this.dt;
  }

  /**
   * Change the simulation rate at runtime without reloading. The pending fractional
   * accumulator is discarded (at most one old step of wall time), so no burst of catch-up
   * steps can happen across the switch. Simulation state is untouched by design.
   */
  reconfigure(config: LoopConfig): void {
    if (!(config.hz > 0) || !(config.maxFrameDeltaMs > 0) || !(config.maxStepsPerFrame >= 1)) {
      throw new RangeError("Invalid loop configuration");
    }
    this.cfg = { ...config };
    this.dt = 1000 / config.hz;
    this.accumulatorMs = 0;
    this.stats.rateChanges++;
  }

  get isPaused(): boolean {
    return this.paused;
  }

  /** Interpolation factor in [0,1) between previous and current simulation state. */
  get alpha(): number {
    return this.accumulatorMs / this.dt;
  }

  /**
   * Feed the elapsed wall time of one rendered frame. Returns the number of steps executed.
   */
  advance(frameDeltaMs: number): number {
    if (this.paused) return 0;
    this.stats.frames++;

    let delta = Number.isFinite(frameDeltaMs) && frameDeltaMs > 0 ? frameDeltaMs : 0;
    if (delta > this.cfg.maxFrameDeltaMs) {
      this.stats.clampedFrames++;
      this.stats.droppedMs += delta - this.cfg.maxFrameDeltaMs;
      delta = this.cfg.maxFrameDeltaMs;
    }
    this.accumulatorMs += delta;

    let executed = 0;
    while (this.accumulatorMs >= this.dt && executed < this.cfg.maxStepsPerFrame) {
      const t0 = this.clock();
      this.step(this.dt / 1000, this.totalSteps);
      const cost = this.clock() - t0;
      this.stats.stepCostMs += cost;
      if (cost > this.stats.maxStepCostMs) this.stats.maxStepCostMs = cost;
      this.accumulatorMs -= this.dt;
      executed++;
      this.totalSteps++;
    }

    if (this.accumulatorMs >= this.dt) {
      // Backlog remains after hitting the step cap: discard whole steps, keep the fractional remainder.
      const remainder = this.accumulatorMs % this.dt;
      this.stats.stepCapFrames++;
      this.stats.droppedMs += this.accumulatorMs - remainder;
      this.accumulatorMs = remainder;
    }

    this.stats.steps += executed;
    return executed;
  }

  /** Stop simulating (tab hidden). Accumulated time is discarded. */
  pause(): void {
    if (!this.paused) this.stats.pauses++;
    this.paused = true;
    this.accumulatorMs = 0;
  }

  /** Resume after pause. The caller must also reset its own frame timestamp. */
  resume(): void {
    this.paused = false;
    this.accumulatorMs = 0;
  }
}
