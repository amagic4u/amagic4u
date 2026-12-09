/**
 * Android manual-control checklist with automatic evidence capture.
 * The tester performs the gesture; the page decides PASS/FAIL from measured data.
 * Items never performed stay NOT TESTED. The tester can also mark an item FAIL by hand.
 */
import type { TouchEventInfo } from "../input/devices";

export type ManualStatus = "NOT TESTED" | "PASS" | "FAIL";

export interface ManualItem {
  id: string;
  name: string;
  how: string;
  criteria: string;
  status: ManualStatus;
  manualFail: boolean;
  at: string | null;
  evidence: Record<string, number | string | boolean>;
}

export interface FrameInput {
  now: number;
  steps: number;
  maxStepsPerFrame: number;
  x: number;
  z: number;
  vx: number;
  vz: number;
  grounded: boolean;
  jumps: number;
  inputPresses: number;
  inputConsumed: number;
  touchAxis: { x: number; y: number; active: boolean };
  renderW: number;
  renderH: number;
  canvasW: number;
  canvasH: number;
}

const DEFS: Omit<ManualItem, "status" | "manualFail" | "at" | "evidence">[] = [
  { id: "M1", name: "가상 조이스틱 이동", how: "화면 왼쪽 아래를 누른 채 끌어서 캐릭터를 3m 이상 이동", criteria: "조이스틱 입력 중 수평 이동 거리 ≥ 3m" },
  { id: "M2", name: "이동 중 점프", how: "왼손으로 조이스틱을 유지한 채 오른손으로 JUMP", criteria: "조이스틱 활성 상태에서 터치 점프 1회 이상 실행 (동시 포인터 ≥ 2)" },
  { id: "M3", name: "점프 중 방향 전환", how: "점프한 뒤 착지 전에 조이스틱 방향을 크게 바꿈", criteria: "체공 중 입력 방향 변화 ≥ 60° 및 이동 방향 변화 ≥ 45°" },
  { id: "M4", name: "연속 터치", how: "JUMP를 2초 안에 8회 이상 빠르게 연타", criteria: "연타 구간 입력 수 = 시뮬레이션 소비 수 (유실 0), 점프 ≥ 1" },
  { id: "M5", name: "터치 영역 이탈 및 복귀", how: "조이스틱을 누른 채 손가락을 조이스틱 영역(왼쪽 아래) 밖으로 끌었다가 다시 안으로, 그 후 손을 뗌", criteria: "영역 밖에서도 입력 유지, 영역 복귀, 손을 뗀 뒤 입력 0 (고착 없음)" },
  { id: "M6", name: "브라우저 백그라운드 전환", how: "홈 화면/다른 앱으로 1초 이상 나갔다가 복귀", criteria: "숨김 중 스텝 0, 복귀 후 첫 3프레임 각 스텝 ≤ 상한, 복귀 시 조이스틱 입력 0" },
  { id: "M7a", name: "화면 회전", how: "기기를 가로↔세로로 회전 (자동 회전 켜기)", criteria: "회전 후 렌더 해상도 비율 = 캔버스 비율 (±2%), 회전 후 30프레임 이상 계속 렌더" },
  { id: "M7b", name: "재진입", how: "검증 패널의 [재진입 테스트]를 누르거나, 페이지를 닫았다 다시 열기", criteria: "재진입 후 직전 위치가 저장 데이터에서 복원 (오차 < 0.01m)" },
];

const deg = (a: number) => (a * 180) / Math.PI;
const angDiff = (a: number, b: number) => Math.abs(Math.atan2(Math.sin(a - b), Math.cos(a - b)));

export class ManualTracker {
  readonly items: ManualItem[] = DEFS.map((d) => ({ ...d, status: "NOT TESTED", manualFail: false, at: null, evidence: {} }));
  onChange: (() => void) | null = null;

  // M1
  private touchDist = 0;
  private lastX = NaN;
  private lastZ = NaN;
  // M2
  private lastJumps = 0;
  private lastTapAt = -1e9;
  private lastTapPointers = 0;
  // M3
  private air: { axisHeading: number; velHeading: number; maxAxisTurn: number; maxVelTurn: number } | null = null;
  private wasGrounded = true;
  // M4
  private burst: { start: number; lastTap: number; taps: number; presses0: number; consumed0: number; jumps0: number } | null = null;
  // M5
  private drag: { outsideMoves: number; returned: boolean; wasOutside: boolean; movesOutsideWithInput: number } | null = null;
  private pendingReleaseCheck: { at: number; drag: NonNullable<ManualTracker["drag"]> } | null = null;
  // M6
  private hiddenAt: { t: number; steps: number } | null = null;
  private resumeCheck: { frames: number; maxSteps: number; stepsWhileHidden: number; hiddenMs: number; axisAtResume: number } | null = null;
  private totalSteps = 0;
  // M7a
  private rotation: { at: number; frames: number; from: string; to: string } | null = null;
  private lastOrientation = "";

  get(id: string): ManualItem {
    return this.items.find((i) => i.id === id)!;
  }

  restore(saved: ManualItem[] | undefined): void {
    if (!saved) return;
    for (const s of saved) {
      const it = this.items.find((i) => i.id === s.id);
      if (it && s.status !== "NOT TESTED") Object.assign(it, { status: s.status, manualFail: s.manualFail, at: s.at, evidence: s.evidence });
    }
  }

  /** Never downgrade a measured PASS to NOT TESTED; a measured FAIL overrides PASS. */
  set(id: string, status: Exclude<ManualStatus, "NOT TESTED">, evidence: ManualItem["evidence"]): void {
    const it = this.get(id);
    if (it.manualFail) return;
    if (it.status === "FAIL" && status === "PASS") return;
    it.status = status;
    it.at = new Date().toISOString();
    it.evidence = evidence;
    this.onChange?.();
  }

  markFail(id: string, on: boolean): void {
    const it = this.get(id);
    it.manualFail = on;
    if (on) {
      it.status = "FAIL";
      it.at = new Date().toISOString();
      it.evidence = { ...it.evidence, markedByTester: true };
    } else {
      it.status = "NOT TESTED";
      it.evidence = {};
      it.at = null;
    }
    this.onChange?.();
  }

  reset(): void {
    for (const it of this.items) Object.assign(it, { status: "NOT TESTED", manualFail: false, at: null, evidence: {} });
    this.onChange?.();
  }

  onTouch(e: TouchEventInfo, f: () => FrameInput): void {
    if (e.type === "jump-tap") {
      this.lastTapAt = e.t;
      this.lastTapPointers = e.pointers;
      // A burst = consecutive taps with gaps < 600 ms. Snapshot taken at the first tap
      // (pressJump already counted it; no simulation step can run between press and this event).
      if (!this.burst) {
        const fr = f();
        this.burst = { start: e.t, lastTap: e.t, taps: 1, presses0: fr.inputPresses - 1, consumed0: fr.inputConsumed, jumps0: fr.jumps };
      } else {
        this.burst.lastTap = e.t;
        this.burst.taps++;
      }
    } else if (e.type === "joy-start") {
      this.drag = { outsideMoves: 0, returned: false, wasOutside: false, movesOutsideWithInput: 0 };
    } else if (e.type === "joy-move" && this.drag) {
      if (e.outsideZone) {
        this.drag.outsideMoves++;
        this.drag.wasOutside = true;
        if (e.ax !== 0 || e.ay !== 0) this.drag.movesOutsideWithInput++;
      } else if (this.drag.wasOutside) {
        this.drag.returned = true;
      }
    } else if (e.type === "joy-end" && this.drag) {
      if (this.drag.outsideMoves > 0 && this.drag.returned) this.pendingReleaseCheck = { at: e.t, drag: this.drag };
      this.drag = null;
    }
  }

  onVisibility(hidden: boolean, now: number, touchAxisLen: number): void {
    if (hidden) {
      this.hiddenAt = { t: now, steps: this.totalSteps };
    } else if (this.hiddenAt) {
      this.resumeCheck = { frames: 0, maxSteps: 0, stepsWhileHidden: this.totalSteps - this.hiddenAt.steps, hiddenMs: now - this.hiddenAt.t, axisAtResume: touchAxisLen };
      this.hiddenAt = null;
    }
  }

  onResize(w: number, h: number, now: number): void {
    const o = w >= h ? "landscape" : "portrait";
    if (this.lastOrientation && o !== this.lastOrientation) this.rotation = { at: now, frames: 0, from: this.lastOrientation, to: o };
    this.lastOrientation = o;
  }

  onFrame(f: FrameInput): void {
    this.totalSteps += f.steps;
    const axisLen = Math.hypot(f.touchAxis.x, f.touchAxis.y);

    // M1: distance travelled while the joystick drives the character.
    if (!Number.isNaN(this.lastX) && f.touchAxis.active && axisLen > 0) this.touchDist += Math.hypot(f.x - this.lastX, f.z - this.lastZ);
    this.lastX = f.x;
    this.lastZ = f.z;
    if (this.get("M1").status === "NOT TESTED" && this.touchDist >= 3) this.set("M1", "PASS", { touchDistanceM: Math.round(this.touchDist * 100) / 100 });

    // M2: a jump that happened right after a touch tap while the joystick was held.
    if (f.jumps > this.lastJumps && f.now - this.lastTapAt < 250 && f.touchAxis.active && axisLen > 0) {
      this.set("M2", "PASS", { pointersAtTap: this.lastTapPointers, joystickLen: Math.round(axisLen * 100) / 100, jumpsTotal: f.jumps });
    }
    this.lastJumps = f.jumps;

    // M3: direction change while airborne.
    const velLen = Math.hypot(f.vx, f.vz);
    if (this.wasGrounded && !f.grounded) {
      this.air = axisLen > 0 && velLen > 0.5 ? { axisHeading: Math.atan2(f.touchAxis.x, f.touchAxis.y), velHeading: Math.atan2(f.vx, f.vz), maxAxisTurn: 0, maxVelTurn: 0 } : null;
    }
    if (!f.grounded && this.air && axisLen > 0) {
      this.air.maxAxisTurn = Math.max(this.air.maxAxisTurn, angDiff(Math.atan2(f.touchAxis.x, f.touchAxis.y), this.air.axisHeading));
      if (velLen > 0.5) this.air.maxVelTurn = Math.max(this.air.maxVelTurn, angDiff(Math.atan2(f.vx, f.vz), this.air.velHeading));
    }
    if (!this.wasGrounded && f.grounded && this.air) {
      if (deg(this.air.maxAxisTurn) >= 60 && deg(this.air.maxVelTurn) >= 45) {
        this.set("M3", "PASS", { inputTurnDeg: Math.round(deg(this.air.maxAxisTurn)), velocityTurnDeg: Math.round(deg(this.air.maxVelTurn)) });
      }
      this.air = null;
    }
    this.wasGrounded = f.grounded;

    // M4: evaluate a burst 600 ms after its last tap.
    if (this.burst && f.now - this.burst.lastTap > 600) {
      const b = this.burst;
      this.burst = null;
      const presses = f.inputPresses - b.presses0;
      const consumed = f.inputConsumed - b.consumed0;
      const durationMs = b.lastTap - b.start;
      // "8 taps within 2 s" -> at least 8 taps at a mean interval of 250 ms or less.
      if (b.taps >= 8 && durationMs / (b.taps - 1) <= 250) {
        const jumps = f.jumps - b.jumps0;
        this.set("M4", presses === consumed && jumps >= 1 ? "PASS" : "FAIL", { taps: b.taps, durationMs: Math.round(durationMs), presses, consumed, lost: presses - consumed, jumpsDuringBurst: jumps });
      }
    }

    // M5: shortly after release, the joystick must not be stuck.
    if (this.pendingReleaseCheck && f.now - this.pendingReleaseCheck.at > 100) {
      const d = this.pendingReleaseCheck.drag;
      this.pendingReleaseCheck = null;
      const stuck = axisLen > 0;
      this.set("M5", !stuck && d.movesOutsideWithInput > 0 ? "PASS" : "FAIL", { outsideMoves: d.outsideMoves, outsideMovesWithInput: d.movesOutsideWithInput, returnedInside: d.returned, axisAfterRelease: Math.round(axisLen * 1000) / 1000 });
    }

    // M6: first three frames after returning from background.
    if (this.resumeCheck) {
      const r = this.resumeCheck;
      r.frames++;
      r.maxSteps = Math.max(r.maxSteps, f.steps);
      if (r.frames >= 3) {
        this.resumeCheck = null;
        if (r.hiddenMs >= 1000) {
          const ok = r.stepsWhileHidden === 0 && r.maxSteps <= f.maxStepsPerFrame && r.axisAtResume === 0;
          this.set("M6", ok ? "PASS" : "FAIL", { hiddenMs: Math.round(r.hiddenMs), stepsWhileHidden: r.stepsWhileHidden, maxStepsFirst3Frames: r.maxSteps, cap: f.maxStepsPerFrame, joystickAtResume: r.axisAtResume });
        }
      }
    }

    // M7a: rotation -> engine resized to the new aspect and still rendering.
    if (this.rotation) {
      this.rotation.frames++;
      if (this.rotation.frames >= 30 && f.now - this.rotation.at > 500) {
        const ra = f.renderW / Math.max(1, f.renderH);
        const ca = f.canvasW / Math.max(1, f.canvasH);
        const err = Math.abs(ra - ca) / ca;
        this.set("M7a", err <= 0.02 ? "PASS" : "FAIL", { from: this.rotation.from, to: this.rotation.to, render: `${f.renderW}x${f.renderH}`, canvasCss: `${f.canvasW}x${f.canvasH}`, aspectErrorPct: Math.round(err * 10000) / 100, framesAfter: this.rotation.frames });
        this.rotation = null;
      }
    }
  }
}
