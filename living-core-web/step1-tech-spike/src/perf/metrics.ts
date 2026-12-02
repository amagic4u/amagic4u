/**
 * Performance metrics: 1-second samples kept in a bounded ring, load-phase marks and environment info.
 */

export interface PerfSample {
  t: number;
  fps: number;
  frameTimeMs: number;
  frameTimeMaxMs: number;
  drawCalls: number;
  activeTriangles: number;
  activeMeshes: number;
  jsHeapMB: number | null;
  simSteps: number;
  simStepCostMsAvg: number;
  droppedMs: number;
}

export interface PerfEvent {
  t: number;
  type: string;
  detail?: string;
}

export class Metrics {
  readonly samples: PerfSample[] = [];
  readonly events: PerfEvent[] = [];
  readonly marks: Record<string, number> = {};
  private readonly cap: number;

  constructor(cap = 7200) {
    this.cap = cap;
  }

  mark(name: string): void {
    if (this.marks[name] === undefined) this.marks[name] = Math.round(performance.now());
  }

  event(type: string, detail?: string): void {
    this.events.push(detail === undefined ? { t: Math.round(performance.now()), type } : { t: Math.round(performance.now()), type, detail });
    if (this.events.length > 500) this.events.shift();
  }

  push(s: PerfSample): void {
    this.samples.push(s);
    if (this.samples.length > this.cap) this.samples.shift();
  }

  /** Mean of a field over samples whose t is within [fromMs, toMs]. */
  mean(field: keyof PerfSample, fromMs = 0, toMs = Infinity): number | null {
    let sum = 0;
    let n = 0;
    for (const s of this.samples) {
      const v = s[field];
      if (s.t >= fromMs && s.t <= toMs && typeof v === "number") {
        sum += v;
        n++;
      }
    }
    return n ? sum / n : null;
  }
}

export function jsHeapMB(): number | null {
  const mem = (performance as Performance & { memory?: { usedJSHeapSize: number } }).memory;
  return mem ? Math.round((mem.usedJSHeapSize / 1048576) * 10) / 10 : null;
}

export function collectEnvironment(gl: { vendor: string; renderer: string; version: string }, webGLVersion: number, extra: Record<string, unknown>): Record<string, unknown> {
  const nav = navigator as Navigator & { deviceMemory?: number; userAgentData?: { brands?: { brand: string; version: string }[]; mobile?: boolean; platform?: string } };
  return {
    collectedAt: new Date().toISOString(),
    userAgent: nav.userAgent,
    uaBrands: nav.userAgentData?.brands ?? null,
    uaMobile: nav.userAgentData?.mobile ?? null,
    uaPlatform: nav.userAgentData?.platform ?? null,
    hardwareConcurrency: nav.hardwareConcurrency ?? null,
    deviceMemoryGB: nav.deviceMemory ?? null,
    devicePixelRatio: window.devicePixelRatio,
    viewport: `${window.innerWidth}x${window.innerHeight}`,
    screen: `${screen.width}x${screen.height}`,
    pointerCoarse: matchMedia("(pointer: coarse)").matches,
    secureContext: globalThis.isSecureContext,
    webGLVersion,
    glVendor: gl.vendor,
    glRenderer: gl.renderer,
    glVersion: gl.version,
    ...extra,
  };
}
