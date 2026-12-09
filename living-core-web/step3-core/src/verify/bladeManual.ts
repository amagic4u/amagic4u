/**
 * STEP 2 Android combat checklist (B1-B5). Evidence comes from touch button events plus the
 * simulation's combat events, so an item only passes when the touch input actually produced the action.
 * Items never performed stay NOT TESTED.
 */
import type { TouchEventInfo } from "../input/devices";
import type { CombatEvent } from "../game/combat";
import type { ManualItem, ManualStatus } from "./manual";
import { HEAVY } from "../game/moves";

const DEFS: Omit<ManualItem, "status" | "manualFail" | "at" | "evidence">[] = [
  { id: "B1", name: "터치 4연타 콤보", how: "[공격] 버튼을 리듬 있게 4번 눌러 4단 콤보를 끝까지", criteria: "터치 공격 입력으로 4단(회전 베기) 도달, 4회 모두 터치 입력" },
  { id: "B2", name: "터치 강공격 (누르고 떼기)", how: "[강공격] 버튼을 0.4초 이상 누른 뒤 뗌", criteria: "터치 홀드 후 강공격 발동, 충전 ≥ 0.35s" },
  { id: "B3", name: "터치 Storm Breaker", how: "[STORM] 버튼을 눌러 발동 (재사용 대기 8초)", criteria: "터치 입력 후 Storm Breaker 시작과 종료 기록 (적중 수 기록)" },
  { id: "B4", name: "이동 중 터치 대시", how: "조이스틱으로 이동하면서 [대시] 버튼", criteria: "조이스틱 활성 상태에서 터치 대시 발동" },
  { id: "B5", name: "이동 중 공격 (멀티터치)", how: "조이스틱을 유지한 채 [공격] 버튼", criteria: "조이스틱 활성 + 동시 포인터 ≥ 2 상태의 터치 공격이 휘두르기로 이어짐" },
  { id: "B6", name: "터치 강공격 실제 홀드 충전 (STEP 2.5)", how: "[강공격] 버튼을 0.5초 이상 누르고 있다가 뗌", criteria: "홀드 ≥ 350ms 이고 충전 > 0.35s (최소 충전 초과, 피해 > 30)" },
];

export class BladeTracker {
  readonly items: ManualItem[] = DEFS.map((d) => ({ ...d, status: "NOT TESTED", manualFail: false, at: null, evidence: {} }));
  onChange: (() => void) | null = null;
  private touchAttacks: number[] = [];
  private lastTouch: Partial<Record<string, { t: number; joy: boolean; pointers: number; heldMs?: number }>> = {};

  get(id: string): ManualItem {
    return this.items.find((i) => i.id === id)!;
  }

  restore(saved: ManualItem[] | undefined): void {
    if (!saved) return;
    for (const s of saved) {
      const it = this.items.find((i) => i.id === s.id);
      if (it) Object.assign(it, { status: s.status, manualFail: s.manualFail, at: s.at, evidence: s.evidence });
    }
  }

  set(id: string, status: Exclude<ManualStatus, "NOT TESTED">, evidence: ManualItem["evidence"]): void {
    const it = this.get(id);
    if (it.manualFail) return;
    if (it.status === "PASS" && status === "PASS") return;
    Object.assign(it, { status, evidence, at: new Date().toISOString() });
    this.onChange?.();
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
    this.touchAttacks = [];
    this.onChange?.();
  }

  onTouch(e: TouchEventInfo): void {
    if (e.type === "action-tap") {
      this.lastTouch[e.action] = { t: e.t, joy: e.joyActive, pointers: e.pointers };
      if (e.action === "attack") {
        this.touchAttacks.push(e.t);
        if (this.touchAttacks.length > 8) this.touchAttacks.shift();
      }
    } else if (e.type === "action-release" && e.action === "heavy") {
      const l = this.lastTouch.heavy;
      if (l) l.heldMs = e.heldMs;
    }
  }

  /** Feed simulation events (wall-clock `now` from performance.now()). */
  onCombat(events: CombatEvent[], now: number): void {
    for (const e of events) {
      if (e.type === "combo4") {
        const recent = this.touchAttacks.filter((t) => now - t < 3000);
        if (recent.length >= 4) this.set("B1", "PASS", { touchAttacksIn3s: recent.length });
      } else if (e.type === "heavyRelease") {
        const l = this.lastTouch.heavy;
        if (l && now - l.t < 2500) this.set("B2", "PASS", { charge: Math.round(e.charge * 1000) / 1000, damage: e.damage, heldMs: Math.round(l.heldMs ?? -1) });
        // B6: a real hold. Auto-release at max charge happens while the finger is still down (no release yet).
        const held = l ? (l.heldMs ?? now - l.t) : 0;
        if (l && now - l.t < 2500 && held >= 350 && e.charge > HEAVY.minCharge + 1e-3) {
          this.set("B6", "PASS", { charge: Math.round(e.charge * 1000) / 1000, damage: e.damage, heldMs: Math.round(held), released: l.heldMs !== undefined });
        }
      } else if (e.type === "stormEnd") {
        const l = this.lastTouch.skill;
        if (l && now - l.t < 3000) this.set("B3", "PASS", { hits: e.hits, result: e.hits > 0 ? "HIT" : "MISS" });
      } else if (e.type === "dash") {
        const l = this.lastTouch.dash;
        if (l && now - l.t < 400 && l.joy) this.set("B4", "PASS", { joystickActive: true, pointers: l.pointers });
      } else if (e.type === "swing" && e.move !== "HEAVY") {
        const l = this.lastTouch.attack;
        if (l && now - l.t < 400 && l.joy && l.pointers >= 2) this.set("B5", "PASS", { move: e.move, pointers: l.pointers });
      }
    }
  }
}
