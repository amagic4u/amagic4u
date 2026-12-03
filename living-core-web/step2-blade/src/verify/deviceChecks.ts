/**
 * STEP 2.5 device-side automatic checks (run on the device itself, recorded into the report):
 *  D1 layout     — touch buttons / HUD do not overlap and stay inside the viewport, re-measured on every resize.
 *  D2 visibility — the player's screen position stays inside the viewport and not under any UI element.
 *  D3 soak       — 10 min continuous play without errors, teleports, wall penetration or FPS / heap collapse.
 * The status is computed on whatever device runs it. The report carries `env` (platform, model), so a PC or
 * emulated PASS is never an Android PASS: only a report whose env says Android counts as a device result.
 */
import type { ManualItem } from "./manual";

export interface Rect {
  id: string;
  x: number;
  y: number;
  w: number;
  h: number;
}

export interface LayoutSample {
  viewport: string;
  orientation: string;
  at: string;
  overlaps: Array<{ a: string; b: string; areaPx: number }>;
  offscreen: string[];
  minTouchPx: number;
  rects: Rect[];
}

/** Elements checked for overlap. Interactive ones also need to be fully on screen. */
const SELECTORS: Array<[string, string, boolean]> = [
  ["attack", "[data-testid=btn-attack]", true],
  ["heavy", "[data-testid=btn-heavy]", true],
  ["skill", "[data-testid=btn-skill]", true],
  ["dash", "[data-testid=btn-dash]", true],
  ["jump", "[data-testid=jump-btn]", true],
  ["combatHud", "#combatHud", false],
  ["hudPanel", "#hud", false],
];
const JOY = "[data-testid=joy-zone]";
/** Overlaps smaller than this (anti-aliased borders) are ignored. */
const MIN_AREA_PX = 2;

function visibleRect(id: string, el: Element | null): Rect | null {
  if (!el) return null;
  const cs = getComputedStyle(el);
  if (cs.display === "none" || cs.visibility === "hidden") return null;
  const r = el.getBoundingClientRect();
  if (r.width < 1 || r.height < 1) return null;
  return { id, x: r.left, y: r.top, w: r.width, h: r.height };
}

const inter = (a: Rect, b: Rect): number => {
  const w = Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x);
  const h = Math.min(a.y + a.h, b.y + b.h) - Math.max(a.y, b.y);
  return w > 0 && h > 0 ? w * h : 0;
};

/** Measure the current layout (pure DOM read). Touch controls hidden (PC) are simply absent. */
export function measureLayout(): LayoutSample {
  const vw = window.innerWidth;
  const vh = window.innerHeight;
  const rects: Rect[] = [];
  const interactive = new Set<string>();
  for (const [id, sel, isInteractive] of SELECTORS) {
    const r = visibleRect(id, document.querySelector(sel));
    if (r) {
      rects.push(r);
      if (isInteractive) interactive.add(id);
    }
  }
  const overlaps: LayoutSample["overlaps"] = [];
  for (let i = 0; i < rects.length; i++)
    for (let j = i + 1; j < rects.length; j++) {
      const area = inter(rects[i]!, rects[j]!);
      if (area >= MIN_AREA_PX) overlaps.push({ a: rects[i]!.id, b: rects[j]!.id, areaPx: Math.round(area) });
    }
  // The joystick zone may sit under the HUD panel (the panel takes the touch), but never under a button.
  const joy = visibleRect("joyZone", document.querySelector(JOY));
  if (joy) {
    for (const r of rects) {
      if (!interactive.has(r.id)) continue;
      const area = inter(joy, r);
      if (area >= MIN_AREA_PX) overlaps.push({ a: "joyZone", b: r.id, areaPx: Math.round(area) });
    }
    rects.push(joy);
  }
  const offscreen = rects.filter((r) => interactive.has(r.id) && (r.x < -0.5 || r.y < -0.5 || r.x + r.w > vw + 0.5 || r.y + r.h > vh + 0.5)).map((r) => r.id);
  const touch = rects.filter((r) => interactive.has(r.id));
  return {
    viewport: `${vw}x${vh}`,
    orientation: vw >= vh ? "landscape" : "portrait",
    at: new Date().toISOString(),
    overlaps,
    offscreen,
    minTouchPx: touch.length ? Math.round(Math.min(...touch.map((r) => Math.min(r.w, r.h)))) : 0,
    rects: rects.map((r) => ({ ...r, x: Math.round(r.x), y: Math.round(r.y), w: Math.round(r.w), h: Math.round(r.h) })),
  };
}

export interface VisibilityProbe {
  /** Player head and feet in CSS pixels (null if behind the camera). */
  playerScreen: () => Array<{ x: number; y: number } | null>;
}

export interface SoakProbe {
  teleportSteps: () => number;
  maxPenetration: () => number;
  fps: (windowMs: number) => number;
}

export const SOAK_MS = 10 * 60 * 1000;
const MIN_TOUCH_PX = 44;

const DEFS: Array<Omit<ManualItem, "status" | "manualFail" | "at" | "evidence">> = [
  { id: "D1", name: "버튼·HUD 비중첩 (기기 화면 자동 측정)", how: "자동: 화면 크기/회전이 바뀔 때마다 측정. 세로·가로 모두 한 번씩 돌려 볼 것", criteria: "측정한 모든 화면 크기에서 겹침 0, 화면 밖 0, 터치 버튼 최소 44px" },
  { id: "D2", name: "카메라·캐릭터 가시성 (자동 측정)", how: "자동: 0.5초마다 캐릭터 머리·발 화면 위치 측정. 1분 이상 이동·전투", criteria: "표본 ≥ 120, 화면 밖 0, UI 아래 0" },
  { id: "D3", name: "장시간 안정성 10분 (자동 측정)", how: "[10분 시작] 후 화면을 켠 채로 10분 플레이 (백그라운드 전환 시 중단)", criteria: "10분 연속: 오류 0, 순간이동 0, 벽 관통 ≤ 0.01m, 마지막 30초 FPS ≥ 30, 힙 증가 ≤ 64MB(측정 가능 시)" },
];

interface SoakState {
  startedAt: number;
  startIso: string;
  baseTeleport: number;
  basePen: number;
  baseErrors: number;
  baseHeapMB: number | null;
  minFps30: number;
}

const heapMB = (): number | null => {
  const m = (performance as unknown as { memory?: { usedJSHeapSize: number } }).memory;
  return m ? Math.round((m.usedJSHeapSize / 1048576) * 10) / 10 : null;
};

export class DeviceChecks {
  readonly items: ManualItem[] = DEFS.map((d) => ({ ...d, status: "NOT TESTED", manualFail: false, at: null, evidence: {} }));
  readonly layouts = new Map<string, LayoutSample>();
  readonly vis = { samples: 0, offscreen: 0, underUi: 0, behindCamera: 0, worst: null as null | Record<string, number | string> };
  errors = 0;
  lastError = "";
  private soak: SoakState | null = null;
  private soakResult: Record<string, number | string | boolean> | null = null;
  onChange: (() => void) | null = null;

  constructor(
    private readonly visProbe: VisibilityProbe,
    private readonly soakProbe: SoakProbe,
  ) {
    window.addEventListener("error", (e) => this.noteError(e.message));
    window.addEventListener("unhandledrejection", (e) => this.noteError(String((e as PromiseRejectionEvent).reason)));
  }

  noteError(msg: string): void {
    this.errors++;
    this.lastError = String(msg).slice(0, 160);
  }

  get(id: string): ManualItem {
    return this.items.find((i) => i.id === id)!;
  }

  private set(id: string, status: ManualItem["status"], evidence: ManualItem["evidence"]): void {
    const it = this.get(id);
    if (it.manualFail) return;
    Object.assign(it, { status, evidence, at: new Date().toISOString() });
    this.onChange?.();
  }

  restore(saved: { items?: ManualItem[]; layouts?: LayoutSample[]; soak?: Record<string, number | string | boolean> | null } | undefined): void {
    if (!saved) return;
    for (const s of saved.items ?? []) {
      const it = this.items.find((i) => i.id === s.id);
      if (it) Object.assign(it, { status: s.status, manualFail: s.manualFail, at: s.at, evidence: s.evidence });
    }
    for (const l of saved.layouts ?? []) this.layouts.set(l.viewport, l);
    this.soakResult = saved.soak ?? null;
  }

  persisted(): { items: ManualItem[]; layouts: LayoutSample[]; soak: Record<string, number | string | boolean> | null } {
    return { items: this.items, layouts: [...this.layouts.values()], soak: this.soakResult };
  }

  markFail(id: string, on: boolean): void {
    const it = this.get(id);
    it.manualFail = on;
    it.status = on ? "FAIL" : "NOT TESTED";
    it.at = on ? new Date().toISOString() : null;
    if (on) it.evidence = { ...it.evidence, markedByTester: true };
    this.onChange?.();
  }

  reset(): void {
    for (const it of this.items) Object.assign(it, { status: "NOT TESTED", manualFail: false, at: null, evidence: {} });
    this.layouts.clear();
    Object.assign(this.vis, { samples: 0, offscreen: 0, underUi: 0, behindCamera: 0, worst: null });
    this.soak = null;
    this.soakResult = null;
    this.onChange?.();
  }

  /** D1: measure now (call after a resize has settled). */
  measureLayout(): LayoutSample {
    const s = measureLayout();
    this.layouts.set(s.viewport, s);
    const all = [...this.layouts.values()];
    const bad = all.filter((l) => l.overlaps.length || l.offscreen.length || (l.minTouchPx > 0 && l.minTouchPx < MIN_TOUCH_PX));
    const withTouch = all.filter((l) => l.minTouchPx > 0);
    const ev = {
      viewports: all.map((l) => l.viewport).join(","),
      orientations: [...new Set(all.map((l) => l.orientation))].join(","),
      touchControlsShown: withTouch.length > 0,
      overlapCount: all.reduce((n, l) => n + l.overlaps.length, 0),
      offscreenCount: all.reduce((n, l) => n + l.offscreen.length, 0),
      minTouchPx: withTouch.length ? Math.min(...withTouch.map((l) => l.minTouchPx)) : 0,
      firstProblem: bad.length ? `${bad[0]!.viewport}: ${JSON.stringify(bad[0]!.overlaps[0] ?? bad[0]!.offscreen)}` : "",
    };
    // Without touch controls on screen (PC) there is nothing to judge for touch layout.
    if (!withTouch.length) this.set("D1", "NOT TESTED", ev);
    else this.set("D1", bad.length ? "FAIL" : "PASS", ev);
    return s;
  }

  /** D2: one visibility sample (call every 0.5 s while visible). */
  sampleVisibility(): void {
    const pts = this.visProbe.playerScreen();
    const vw = window.innerWidth;
    const vh = window.innerHeight;
    const ui = [...this.layouts.get(`${vw}x${vh}`)?.rects ?? measureLayout().rects].filter((r) => r.id !== "joyZone");
    let off = false;
    let under = "";
    let behind = false;
    for (const p of pts) {
      if (!p) {
        behind = true;
        continue;
      }
      if (p.x < 0 || p.y < 0 || p.x > vw || p.y > vh) off = true;
      const r = ui.find((u) => p.x >= u.x && p.x <= u.x + u.w && p.y >= u.y && p.y <= u.y + u.h);
      if (r) under = r.id;
    }
    this.vis.samples++;
    if (off) this.vis.offscreen++;
    if (under) this.vis.underUi++;
    if (behind) this.vis.behindCamera++;
    if ((off || under || behind) && !this.vis.worst) {
      this.vis.worst = { viewport: `${vw}x${vh}`, under, offscreen: String(off), behind: String(behind), points: JSON.stringify(pts.map((p) => (p ? [Math.round(p.x), Math.round(p.y)] : null))) };
    }
    const ev = { samples: this.vis.samples, offscreen: this.vis.offscreen, underUi: this.vis.underUi, behindCamera: this.vis.behindCamera, ...(this.vis.worst ? { firstProblem: JSON.stringify(this.vis.worst) } : {}) };
    const bad = this.vis.offscreen + this.vis.underUi + this.vis.behindCamera > 0;
    const it = this.get("D2");
    if (bad) {
      if (it.status !== "FAIL") this.set("D2", "FAIL", ev);
      else it.evidence = ev;
    } else if (this.vis.samples >= 120) {
      if (it.status !== "PASS") this.set("D2", "PASS", ev);
      else it.evidence = ev;
    } else it.evidence = ev;
  }

  get soakRunning(): boolean {
    return this.soak !== null;
  }

  soakStatus(now: number): string {
    if (this.soak) return `진행 ${Math.floor((now - this.soak.startedAt) / 1000)}s / ${SOAK_MS / 1000}s`;
    return this.soakResult ? `완료: ${JSON.stringify(this.soakResult).slice(0, 160)}` : "미실행";
  }

  startSoak(now: number): void {
    this.soak = {
      startedAt: now,
      startIso: new Date().toISOString(),
      baseTeleport: this.soakProbe.teleportSteps(),
      basePen: this.soakProbe.maxPenetration(),
      baseErrors: this.errors,
      baseHeapMB: heapMB(),
      minFps30: Infinity,
    };
    this.set("D3", "NOT TESTED", { running: true, startedAt: this.soak.startIso });
  }

  /** Background/hidden aborts the soak (it must be continuous). */
  abortSoak(reason: string): void {
    if (!this.soak) return;
    const ran = Math.round((performance.now() - this.soak.startedAt) / 1000);
    this.soak = null;
    this.soakResult = { aborted: true, reason, ranSec: ran };
    this.set("D3", "NOT TESTED", this.soakResult);
  }

  /** Call about once per second. */
  tickSoak(now: number): void {
    const s = this.soak;
    if (!s) return;
    const elapsed = now - s.startedAt;
    if (elapsed >= 30000) s.minFps30 = Math.min(s.minFps30, this.soakProbe.fps(30000));
    if (elapsed < SOAK_MS) return;
    const h = heapMB();
    const res = {
      durationSec: Math.round(elapsed / 1000),
      errors: this.errors - s.baseErrors,
      lastError: this.lastError,
      teleportSteps: this.soakProbe.teleportSteps() - s.baseTeleport,
      maxPenetrationM: Math.round(this.soakProbe.maxPenetration() * 1e4) / 1e4,
      fpsLast30s: this.soakProbe.fps(30000),
      minFps30sWindow: Number.isFinite(s.minFps30) ? s.minFps30 : -1,
      heapStartMB: s.baseHeapMB ?? -1,
      heapEndMB: h ?? -1,
      heapMeasured: s.baseHeapMB !== null && h !== null,
    };
    const heapOk = !res.heapMeasured || (h as number) - (s.baseHeapMB as number) <= 64;
    const pass = res.errors === 0 && res.teleportSteps === 0 && res.maxPenetrationM <= 0.01 && res.fpsLast30s >= 30 && heapOk;
    this.soak = null;
    this.soakResult = res;
    this.set("D3", pass ? "PASS" : "FAIL", res);
  }
}
