/**
 * On-device verification panel: automatic scenario suite, live 60/30Hz switch measurement,
 * Android manual checklist, Save/Load/Storage test log and report delivery.
 *
 * Report delivery: the Artifact viewer's `db` capability (collection "reports") when available,
 * otherwise a JSON text box the tester can copy. Nothing is sent anywhere else.
 */
import { runAllScenarios, summarize, type VerifyResult } from "./scenarios";
import { ManualTracker, type ManualItem } from "./manual";
import { BladeTracker } from "./bladeManual";
import { runCombatScenarios } from "./combatScenarios";
import { kvGet, kvSet } from "./kv";
import { SOAK_MS, type DeviceChecks } from "./deviceChecks";
import type { FrameStats, FrameWindowStats } from "../perf/frameStats";

export interface StorageLogEntry {
  at: string;
  action: "Save" | "Load" | "Storage test" | "Reentry save";
  ok: boolean;
  detail: string;
}

export interface LiveRateResult {
  id: "R01";
  status: "PASS" | "FAIL";
  criteria: string;
  measured: Record<string, number | string | boolean>;
  windows: { label: string; hz: number; stats: FrameWindowStats }[];
}

export interface VerifyApp {
  build: string;
  env: () => Record<string, unknown>;
  getHz: () => 30 | 60;
  setHz: (hz: 30 | 60) => void;
  maxStepsPerFrame: () => number;
  frameStats: FrameStats;
  /** Start/stop a scripted circular walk used while measuring (null = stop). */
  setAutoWalk: (on: boolean) => void;
  teleport: { resetWindow(): void; window(): { maxFrameMoveM: number; maxStepMoveM: number; teleportSteps: number; thresholdFrameM: number; thresholdStepM: number } };
  save: () => Promise<{ ok: boolean; detail: string }>;
  load: () => Promise<{ ok: boolean; detail: string }>;
  selfTest: () => Promise<{ name: string; pass: boolean; detail: string }[]>;
  reentrySave: () => Promise<{ ok: boolean; detail: string }>;
  snapshot: () => Record<string, unknown>;
}

const wait = (ms: number) => new Promise((r) => setTimeout(r, ms));
const esc = (v: unknown) => String(v).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!);

export async function runLiveRateTest(app: VerifyApp, onProgress: (msg: string) => void): Promise<LiveRateResult> {
  const h0 = app.getHz();
  const h1: 30 | 60 = h0 === 60 ? 30 : 60;
  const windows: LiveRateResult["windows"] = [];
  app.setAutoWalk(true);
  app.teleport.resetWindow();
  try {
    onProgress(`측정 1/3: ${h0}Hz 3초`);
    await wait(3000);
    windows.push({ label: "before", hz: h0, stats: app.frameStats.window(3000) });
    app.setHz(h1);
    onProgress(`측정 2/3: ${h1}Hz 3초 (실행 중 전환)`);
    await wait(500); // settle
    await wait(3000);
    windows.push({ label: "switched", hz: h1, stats: app.frameStats.window(3000) });
    app.setHz(h0);
    onProgress(`측정 3/3: ${h0}Hz 복귀 3초`);
    await wait(500);
    await wait(3000);
    windows.push({ label: "restored", hz: h0, stats: app.frameStats.window(3000) });
  } finally {
    app.setAutoWalk(false);
    if (app.getHz() !== h0) app.setHz(h0);
  }
  const tp = app.teleport.window();
  const rateOk = windows.every((w) => {
    // Real-time is only guaranteed while render fps stays above hz / maxStepsPerFrame.
    const cap = w.hz === 60 ? 5 : 3;
    const realtime = w.stats.fps >= w.hz / cap + 1;
    return !realtime || Math.abs(w.stats.simStepsPerSec - w.hz) / w.hz <= 0.03;
  });
  const fps60 = windows.find((w) => w.hz === 60)!.stats.fps;
  const fps30 = windows.find((w) => w.hz === 30)!.stats.fps;
  // Separation: lowering the sim rate must not lower the render rate to the sim rate.
  const separated = fps60 < 35 ? true : fps30 >= 0.85 * fps60 && fps30 > 32;
  const noTp = tp.teleportSteps === 0 && tp.maxFrameMoveM <= tp.thresholdFrameM;
  const measured: LiveRateResult["measured"] = {
    startHz: h0,
    ...Object.fromEntries(windows.flatMap((w) => [[`${w.label}_hz`, w.hz], [`${w.label}_renderFps`, w.stats.fps], [`${w.label}_simStepsPerSec`, w.stats.simStepsPerSec], [`${w.label}_maxStepsInFrame`, w.stats.maxStepsInFrame]])),
    maxFrameMoveM: tp.maxFrameMoveM,
    maxStepMoveM: tp.maxStepMoveM,
    teleportSteps: tp.teleportSteps,
    separationCheckApplied: fps60 >= 35,
  };
  return {
    id: "R01",
    status: rateOk && separated && noTp ? "PASS" : "FAIL",
    criteria: "실행 중 전환 후 실측 sim step/s = 목표 Hz ±3% (실시간 구간), 30Hz에서도 렌더 FPS ≥ 60Hz 구간의 85% (렌더 ≥35fps 기기), 이동 중 전환 순간이동 0",
    measured,
    windows,
  };
}

export class VerifyPanel {
  readonly tracker = new ManualTracker();
  readonly blade = new BladeTracker();
  private auto: { at: string; results: VerifyResult[]; live: LiveRateResult | null; selfTest: { name: string; pass: boolean; detail: string }[] } | null = null;
  private storageLog: StorageLogEntry[] = [];
  private reentry: Record<string, unknown> | null = null;
  private readonly el: HTMLElement;
  private busy = false;
  private dbState = "확인 전";

  constructor(
    private readonly app: VerifyApp,
    host: HTMLElement,
    readonly device: DeviceChecks,
  ) {
    this.el = document.createElement("div");
    this.el.id = "verifyPanel";
    this.el.dataset.testid = "verify-panel";
    host.appendChild(this.el);
    this.tracker.onChange = () => {
      void kvSet("manual", this.tracker.items).catch(() => undefined);
      this.render();
    };
    this.blade.onChange = () => {
      void kvSet("bladeManual", this.blade.items).catch(() => undefined);
      this.render();
    };
    this.device.onChange = () => {
      void kvSet("deviceChecks", this.device.persisted()).catch(() => undefined);
      this.render();
    };
    this.el.addEventListener("click", (e) => void this.onClick(e));
    this.render();
  }

  async restore(): Promise<void> {
    try {
      this.tracker.restore(await kvGet<ManualItem[]>("manual"));
      this.blade.restore(await kvGet<ManualItem[]>("bladeManual"));
      this.device.restore(await kvGet<ReturnType<DeviceChecks["persisted"]>>("deviceChecks"));
      this.auto = (await kvGet<VerifyPanel["auto"]>("auto")) ?? null;
      this.storageLog = (await kvGet<StorageLogEntry[]>("storageLog")) ?? [];
    } catch {
      /* verification state is optional */
    }
    this.render();
  }

  setReentry(info: Record<string, unknown>): void {
    this.reentry = info;
  }

  open(on = !this.el.classList.contains("open")): void {
    this.el.classList.toggle("open", on);
    this.render();
  }

  logStorage(entry: StorageLogEntry): void {
    this.storageLog.push(entry);
    if (this.storageLog.length > 50) this.storageLog.shift();
    void kvSet("storageLog", this.storageLog).catch(() => undefined);
    this.render();
  }

  summaryLine(): string {
    const m = [...this.tracker.items, ...this.blade.items, ...this.device.items];
    const mp = m.filter((i) => i.status === "PASS").length;
    const mf = m.filter((i) => i.status === "FAIL").length;
    const a = this.auto ? summarize(this.auto.results) : null;
    return `검증: 자동 ${a ? `${a.pass}/${a.total}` : "미실행"} · Android 조작 PASS ${mp} FAIL ${mf} / ${m.length}`;
  }

  async runAuto(onProgress: (m: string) => void = () => undefined): Promise<void> {
    onProgress("시나리오 실행 중");
    const t0 = performance.now();
    const results = [...runAllScenarios(), ...runCombatScenarios()];
    const scenarioMs = performance.now() - t0;
    onProgress("저장 검증 실행 중");
    const selfTest = await this.app.selfTest();
    this.logStorage({ at: new Date().toISOString(), action: "Storage test", ok: selfTest.every((c) => c.pass), detail: `${selfTest.filter((c) => c.pass).length}/${selfTest.length} PASS (자동 테스트에서 실행)` });
    const live = await runLiveRateTest(this.app, onProgress);
    this.auto = { at: new Date().toISOString(), results, live, selfTest };
    void kvSet("auto", this.auto).catch(() => undefined);
    onProgress(`완료 (시나리오 ${Math.round(scenarioMs)}ms)`);
  }

  buildReport(): Record<string, unknown> {
    const fs = this.app.frameStats;
    const report = {
      schema: "livingcore-step2.5-verify/1",
      build: this.app.build,
      createdAt: new Date().toISOString(),
      env: this.app.env(),
      auto: this.auto
        ? {
            at: this.auto.at,
            summary: summarize(this.auto.results),
            results: this.auto.results.map((r) => ({ id: r.id, group: r.group, name: r.name, status: r.status, measured: r.measured })),
            live: this.auto.live,
            selfTest: this.auto.selfTest,
          }
        : null,
      manual: [...this.tracker.items, ...this.blade.items, ...this.device.items].map((i) => ({ id: i.id, name: i.name, status: i.status, manualFail: i.manualFail, at: i.at, evidence: i.evidence })),
      reentry: this.reentry,
      device: {
        layouts: [...this.device.layouts.values()],
        visibility: this.device.vis,
        errors: this.device.errors,
        lastError: this.device.lastError,
        soak: this.device.persisted().soak,
        soakRunning: this.device.soakRunning,
      },
      storageLog: this.storageLog,
      frames: { last5s: fs.window(5000), last30s: fs.window(30000) },
      app: this.app.snapshot(),
    };
    // Plain JSON only (NaN/Infinity -> null).
    return JSON.parse(JSON.stringify(report, (_k, v) => (typeof v === "number" && !Number.isFinite(v) ? null : v))) as Record<string, unknown>;
  }

  async sendReport(): Promise<string> {
    const report = this.buildReport();
    const w = window as unknown as { claude?: { use?: (n: string) => Promise<unknown> } };
    type ReportDb = { collection(p: string): { add(d: Record<string, unknown>): Promise<{ id: string }> } };
    let db: ReportDb | null = null;
    try {
      db = ((await w.claude?.use?.("db")) ?? null) as ReportDb | null;
    } catch {
      db = null;
    }
    if (!db) {
      this.dbState = "전송 기능 없음 (JSON 복사 사용)";
      return this.dbState;
    }
    try {
      const ref = await db.collection("reports").add(report);
      this.dbState = `전송 완료 (id ${ref.id})`;
    } catch (e) {
      const err = e as { code?: string; message?: string };
      this.dbState = `전송 실패: ${err.code ?? ""} ${err.message ?? String(e)}`;
    }
    return this.dbState;
  }

  private async onClick(e: Event): Promise<void> {
    const t = (e.target as HTMLElement).closest("[data-act]") as HTMLElement | null;
    if (!t || this.busy) return;
    const act = t.dataset.act!;
    const status = this.el.querySelector<HTMLElement>("[data-role=status]");
    const say = (m: string) => {
      if (status) status.textContent = m;
    };
    this.busy = true;
    try {
      if (act === "close") this.open(false);
      else if (act === "auto") {
        await this.runAuto(say);
      } else if (act === "fail") {
        const id = t.dataset.id!;
        const tr = id.startsWith("B") ? this.blade : id.startsWith("D") ? this.device : this.tracker;
        tr.markFail(id, !tr.get(id).manualFail);
      } else if (act === "reset") {
        this.tracker.reset();
        this.blade.reset();
        this.device.reset();
      } else if (act === "soak") {
        if (this.device.soakRunning) this.device.abortSoak("사용자 중단");
        else this.device.startSoak(performance.now());
      } else if (act === "layout") {
        this.device.measureLayout();
      }
      else if (act === "reentry") {
        say("저장 후 새로고침");
        await kvSet("manual", this.tracker.items);
        const r = await this.app.reentrySave();
        this.logStorage({ at: new Date().toISOString(), action: "Reentry save", ok: r.ok, detail: r.detail });
        if (r.ok) location.reload();
      } else if (act === "save" || act === "load" || act === "selftest") {
        say("실행 중");
        if (act === "selftest") {
          const res = await this.app.selfTest();
          this.logStorage({ at: new Date().toISOString(), action: "Storage test", ok: res.every((c) => c.pass), detail: `${res.filter((c) => c.pass).length}/${res.length} PASS` + res.filter((c) => !c.pass).map((c) => ` FAIL:${c.name}`).join("") });
          if (this.auto) this.auto.selfTest = res;
        } else {
          const r = act === "save" ? await this.app.save() : await this.app.load();
          this.logStorage({ at: new Date().toISOString(), action: act === "save" ? "Save" : "Load", ok: r.ok, detail: r.detail });
        }
      } else if (act === "send") {
        say("전송 중");
        say(await this.sendReport());
      } else if (act === "json") {
        const ta = this.el.querySelector<HTMLTextAreaElement>("textarea");
        if (ta) {
          ta.value = JSON.stringify(this.buildReport());
          ta.style.display = "block";
          ta.select();
          try {
            await navigator.clipboard.writeText(ta.value);
            say(`복사 완료 (${ta.value.length.toLocaleString()}자)`);
          } catch {
            say("자동 복사 불가: 상자 안 텍스트를 길게 눌러 전체 선택 후 복사");
          }
        }
        this.busy = false;
        return;
      }
    } catch (err) {
      say(`오류: ${String(err)}`);
      this.busy = false;
      return;
    }
    this.busy = false;
    this.render();
    if (status && act !== "close") status.textContent = this.dbState !== "확인 전" && act === "send" ? this.dbState : status.textContent || "";
  }

  render(): void {
    if (!this.el.classList.contains("open")) {
      this.el.innerHTML = "";
      return;
    }
    const a = this.auto;
    const sum = a ? summarize(a.results) : null;
    const fails = a ? a.results.filter((r) => r.status === "FAIL") : [];
    const groups = a ? (["SIM", "CHR", "HZ", "CBT"] as const).map((g) => {
      const rs = a.results.filter((r) => r.group === g);
      return `${g} ${rs.filter((r) => r.status === "PASS").length}/${rs.length}`;
    }).join(" · ") : "";
    const st = a?.selfTest ?? [];
    const badge = (s: string) => `<span class="vb ${s === "PASS" ? "ok" : s === "FAIL" ? "ng" : "nt"}">${esc(s)}</span>`;
    const env = this.app.env();
    this.el.innerHTML = `
<div class="vp-head"><b>STEP 2.5 BLADE 검증</b><button type="button" data-act="close">닫기</button></div>
<div class="vp-sec small">${esc(env.glRenderer)} · ${esc(env.uaModel || env.uaPlatform || "")} · DPR ${esc(env.devicePixelRatio)} · ${esc(env.viewport)}</div>
<div class="vp-sec">
  <div class="vp-row"><b>1. 자동 테스트</b><button type="button" data-act="auto">실행 (약 13초, 화면 터치 금지)</button></div>
  <div class="small">${a ? `${esc(a.at)} · 시나리오 ${sum!.pass}/${sum!.total} (${esc(groups)}) · 실행 중 Hz 전환 ${badge(a.live?.status ?? "NOT TESTED")} · 저장 ${st.filter((c) => c.pass).length}/${st.length}` : "미실행"}</div>
  ${fails.length ? `<div class="small ng">FAIL: ${fails.map((f) => esc(f.id)).join(", ")}</div>` : ""}
  ${a?.live ? `<div class="small">렌더 FPS ${a.live.windows.map((w) => `${w.hz}Hz:${w.stats.fps}`).join(" / ")} · 실측 sim ${a.live.windows.map((w) => `${w.stats.simStepsPerSec}/s`).join(" / ")}</div>` : ""}
</div>
<div class="vp-sec">
  <div class="vp-row"><b>2. Android 조작 (직접 수행, 자동 판정)</b><button type="button" data-act="reset">초기화</button></div>
  ${this.tracker.items.map((i) => `<div class="vp-item">${badge(i.status)} <b>${esc(i.id)}</b> ${esc(i.name)}<button type="button" class="mini" data-act="fail" data-id="${esc(i.id)}">${i.manualFail ? "FAIL 해제" : "FAIL 표시"}</button><div class="small">${esc(i.how)}</div></div>`).join("")}
  <div class="vp-row"><span class="small">M7b: 버튼으로 저장 후 새로고침</span><button type="button" data-act="reentry">재진입 테스트</button></div>
</div>
<div class="vp-sec">
  <div class="vp-row"><b>2-B. BLADE 터치 전투 (직접 수행, 자동 판정)</b></div>
  ${this.blade.items.map((i) => `<div class="vp-item">${badge(i.status)} <b>${esc(i.id)}</b> ${esc(i.name)}<button type="button" class="mini" data-act="fail" data-id="${esc(i.id)}">${i.manualFail ? "FAIL 해제" : "FAIL 표시"}</button><div class="small">${esc(i.how)}</div></div>`).join("")}
</div>
<div class="vp-sec">
  <div class="vp-row"><b>2-C. 기기 자동 점검</b><span><button type="button" data-act="layout">레이아웃 측정</button> <button type="button" data-act="soak">${this.device.soakRunning ? "10분 중단" : "10분 시작"}</button></span></div>
  ${this.device.items.map((i) => `<div class="vp-item">${badge(i.status)} <b>${esc(i.id)}</b> ${esc(i.name)}<button type="button" class="mini" data-act="fail" data-id="${esc(i.id)}">${i.manualFail ? "FAIL 해제" : "FAIL 표시"}</button><div class="small">${esc(i.how)}</div><div class="small">${esc(JSON.stringify(i.evidence).slice(0, 220))}</div></div>`).join("")}
  <div class="small">장시간: ${esc(this.device.soakStatus(performance.now()))} (기준 ${SOAK_MS / 60000}분)</div>
</div>
<div class="vp-sec">
  <div class="vp-row"><b>3. 저장</b><span><button type="button" data-act="save">Save</button> <button type="button" data-act="load">Load</button> <button type="button" data-act="selftest">Storage test</button></span></div>
  <div class="small">${this.storageLog.slice(-5).reverse().map((l) => `${l.ok ? "✓" : "✗"} ${esc(l.action)}: ${esc(l.detail.slice(0, 120))}`).join("<br>") || "기록 없음"}</div>
</div>
<div class="vp-sec">
  <div class="vp-row"><b>4. 결과 보고</b><span><button type="button" data-act="send">결과 전송</button> <button type="button" data-act="json">JSON 복사</button></span></div>
  <div class="small" data-role="status">${esc(this.dbState === "확인 전" ? "" : this.dbState)}</div>
  <textarea readonly style="display:none"></textarea>
</div>`;
  }
}
