/**
 * Device adapters: keyboard and touch (Pointer Events) -> InputBuffer.
 */
import type { ActionName, InputBuffer } from "../core/input";

/** STEP 2 action keys. Heavy is press-and-hold (charge). */
const KEY_ACTIONS: Record<string, ActionName> = {
  KeyJ: "attack",
  KeyK: "heavy",
  KeyL: "skill",
  KeyE: "skill",
  ShiftLeft: "dash",
  ShiftRight: "dash",
};

/** Mouse on the canvas: left button = attack, right button (hold) = heavy. */
export function attachMouse(input: InputBuffer, canvas: HTMLElement): void {
  canvas.addEventListener("pointerdown", (e) => {
    if (e.pointerType !== "mouse") return;
    if (e.button === 0) input.pressAction("attack");
    else if (e.button === 2) input.setHeavyHeld("mouse", true);
  });
  const up = (e: PointerEvent) => {
    if (e.pointerType === "mouse" && e.button === 2) input.setHeavyHeld("mouse", false);
  };
  canvas.addEventListener("pointerup", up);
  canvas.addEventListener("pointercancel", () => input.setHeavyHeld("mouse", false));
  canvas.addEventListener("contextmenu", (e) => e.preventDefault());
}

const KEY_AXES: Record<string, [number, number]> = {
  KeyW: [0, 1],
  ArrowUp: [0, 1],
  KeyS: [0, -1],
  ArrowDown: [0, -1],
  KeyA: [-1, 0],
  ArrowLeft: [-1, 0],
  KeyD: [1, 0],
  ArrowRight: [1, 0],
};

export function attachKeyboard(input: InputBuffer, target: Window = window): () => void {
  const held = new Set<string>();
  const update = () => {
    let x = 0;
    let y = 0;
    for (const code of held) {
      const a = KEY_AXES[code];
      if (a) {
        x += a[0];
        y += a[1];
      }
    }
    input.setAxis("keyboard", x, y);
  };
  const onDown = (e: KeyboardEvent) => {
    if (e.code === "Space") {
      e.preventDefault();
      if (!e.repeat) input.pressJump();
      return;
    }
    const act = KEY_ACTIONS[e.code];
    if (act) {
      e.preventDefault();
      if (act === "heavy") input.setHeavyHeld(`key:${e.code}`, true);
      else if (!e.repeat) input.pressAction(act);
      return;
    }
    if (KEY_AXES[e.code]) {
      e.preventDefault();
      held.add(e.code);
      update();
    }
  };
  const onUp = (e: KeyboardEvent) => {
    if (KEY_ACTIONS[e.code] === "heavy") input.setHeavyHeld(`key:${e.code}`, false);
    if (held.delete(e.code)) update();
  };
  const onBlur = () => {
    held.clear();
    update();
    for (const code of Object.keys(KEY_ACTIONS)) input.setHeavyHeld(`key:${code}`, false);
  };
  target.addEventListener("keydown", onDown);
  target.addEventListener("keyup", onUp);
  target.addEventListener("blur", onBlur);
  return () => {
    target.removeEventListener("keydown", onDown);
    target.removeEventListener("keyup", onUp);
    target.removeEventListener("blur", onBlur);
  };
}

export type TouchEventInfo =
  | { type: "joy-start"; t: number }
  | { type: "joy-move"; t: number; ax: number; ay: number; outsideZone: boolean }
  | { type: "joy-end"; t: number; reason: string }
  | { type: "jump-tap"; t: number; pointers: number }
  | { type: "action-tap"; t: number; action: ActionName; pointers: number; joyActive: boolean }
  | { type: "action-release"; t: number; action: ActionName; heldMs: number };

export interface TouchControls {
  root: HTMLElement;
  /** Current joystick vector (after dead zone), 0,0 when released. */
  axis(): { x: number; y: number; active: boolean };
  /** Verification hook: every joystick / jump event. */
  onEvent: ((e: TouchEventInfo) => void) | null;
  /** Clears the held joystick vector (call on blur / visibility hidden). */
  reset(): void;
  stats: { joystickStarts: number; jumpTaps: number; maxSimultaneousPointers: number; outsideZoneMoves: number; cancels: number; actionTaps: Record<ActionName, number> };
  /** Action buttons by name (for HUD cooldown display and layout checks). */
  buttons: Record<ActionName | "jump", HTMLButtonElement>;
}

/**
 * Dynamic virtual joystick on the left half, jump button bottom-right.
 * Each pointer is owned by the control it started on until it ends (multi-touch safe).
 */
export function createTouchControls(input: InputBuffer, host: HTMLElement): TouchControls {
  const root = document.createElement("div");
  root.className = "touch-root";
  const zone = document.createElement("div");
  zone.className = "joy-zone";
  zone.dataset.testid = "joy-zone";
  const base = document.createElement("div");
  base.className = "joy-base";
  const knob = document.createElement("div");
  knob.className = "joy-knob";
  base.appendChild(knob);
  zone.appendChild(base);
  const jump = document.createElement("button");
  jump.className = "jump-btn";
  jump.type = "button";
  jump.textContent = "JUMP";
  jump.dataset.testid = "jump-btn";
  const mk = (action: ActionName, label: string, cls: string): HTMLButtonElement => {
    const b = document.createElement("button");
    b.type = "button";
    b.className = `act-btn ${cls}`;
    b.textContent = label;
    b.dataset.testid = `btn-${action}`;
    return b;
  };
  const buttons = {
    attack: mk("attack", "공격", "act-attack"),
    heavy: mk("heavy", "강공격", "act-heavy"),
    skill: mk("skill", "STORM", "act-skill"),
    dash: mk("dash", "대시", "act-dash"),
    jump,
  };
  root.append(zone, jump, buttons.attack, buttons.heavy, buttons.skill, buttons.dash);
  host.appendChild(root);

  const RADIUS = 60;
  const active = new Set<number>();
  let owner: number | null = null;
  let ox = 0;
  let oy = 0;
  const stats = {
    joystickStarts: 0,
    jumpTaps: 0,
    maxSimultaneousPointers: 0,
    outsideZoneMoves: 0,
    cancels: 0,
    actionTaps: { attack: 0, heavy: 0, skill: 0, dash: 0 } as Record<ActionName, number>,
  };
  let curX = 0;
  let curY = 0;
  const api: TouchControls = {
    root,
    axis: () => ({ x: curX, y: curY, active: owner !== null }),
    onEvent: null,
    reset: () => {
      release("reset");
      input.setHeavyHeld("touch-heavy", false);
    },
    stats,
    buttons,
  };
  const emit = (e: TouchEventInfo) => api.onEvent?.(e);
  const track = (id: number, on: boolean) => {
    if (on) active.add(id);
    else active.delete(id);
    stats.maxSimultaneousPointers = Math.max(stats.maxSimultaneousPointers, active.size);
  };

  const release = (reason = "release") => {
    const wasOwned = owner !== null;
    owner = null;
    curX = 0;
    curY = 0;
    base.style.display = "none";
    knob.style.transform = "translate(-50%, -50%)";
    input.setAxis("touch", 0, 0);
    if (wasOwned) emit({ type: "joy-end", t: performance.now(), reason });
  };

  zone.addEventListener("pointerdown", (e) => {
    track(e.pointerId, true);
    if (owner !== null) return;
    owner = e.pointerId;
    stats.joystickStarts++;
    try {
      zone.setPointerCapture(e.pointerId);
    } catch {
      /* synthetic pointers may not be capturable */
    }
    const r = zone.getBoundingClientRect();
    ox = e.clientX;
    oy = e.clientY;
    base.style.left = `${ox - r.left}px`;
    base.style.top = `${oy - r.top}px`;
    base.style.display = "block";
    emit({ type: "joy-start", t: performance.now() });
    e.preventDefault();
  });
  zone.addEventListener("pointermove", (e) => {
    if (e.pointerId !== owner) return;
    let dx = e.clientX - ox;
    let dy = e.clientY - oy;
    const len = Math.hypot(dx, dy);
    if (len > RADIUS) {
      dx = (dx / len) * RADIUS;
      dy = (dy / len) * RADIUS;
    }
    knob.style.transform = `translate(calc(-50% + ${dx}px), calc(-50% + ${dy}px))`;
    const dead = 0.12;
    let ax = dx / RADIUS;
    let ay = -dy / RADIUS;
    if (Math.hypot(ax, ay) < dead) {
      ax = 0;
      ay = 0;
    }
    input.setAxis("touch", ax, ay);
    curX = ax;
    curY = ay;
    // With pointer capture, moves keep arriving here after the finger leaves the zone.
    const zr = zone.getBoundingClientRect();
    const outsideZone = e.clientX < zr.left || e.clientX > zr.right || e.clientY < zr.top || e.clientY > zr.bottom;
    if (outsideZone) stats.outsideZoneMoves++;
    emit({ type: "joy-move", t: performance.now(), ax, ay, outsideZone });
    e.preventDefault();
  });
  const end = (e: PointerEvent) => {
    track(e.pointerId, false);
    if (e.type === "pointercancel") stats.cancels++;
    if (e.pointerId === owner) release(e.type);
  };
  zone.addEventListener("pointerup", end);
  zone.addEventListener("pointercancel", end);
  zone.addEventListener("lostpointercapture", end);

  jump.addEventListener("pointerdown", (e) => {
    track(e.pointerId, true);
    stats.jumpTaps++;
    input.pressJump();
    try {
      jump.setPointerCapture(e.pointerId); // so the matching pointerup is seen even if the finger slides off
    } catch {
      /* synthetic pointers may not be capturable */
    }
    emit({ type: "jump-tap", t: performance.now(), pointers: active.size });
    e.preventDefault();
  });
  jump.addEventListener("pointerup", (e) => track(e.pointerId, false));
  jump.addEventListener("pointercancel", (e) => track(e.pointerId, false));
  jump.addEventListener("lostpointercapture", (e) => track(e.pointerId, false));
  root.addEventListener("contextmenu", (e) => e.preventDefault());

  for (const action of ["attack", "heavy", "skill", "dash"] as ActionName[]) {
    const b = buttons[action];
    let downAt = 0;
    let downId: number | null = null;
    b.addEventListener("pointerdown", (e) => {
      track(e.pointerId, true);
      stats.actionTaps[action]++;
      if (action === "heavy") {
        input.setHeavyHeld("touch-heavy", true);
        downAt = performance.now();
        downId = e.pointerId;
      } else input.pressAction(action);
      b.classList.add("down");
      try {
        b.setPointerCapture(e.pointerId);
      } catch {
        /* synthetic pointers may not be capturable */
      }
      emit({ type: "action-tap", t: performance.now(), action, pointers: active.size, joyActive: owner !== null });
      e.preventDefault();
    });
    const up = (e: PointerEvent) => {
      track(e.pointerId, false);
      b.classList.remove("down");
      if (action === "heavy" && e.pointerId === downId) {
        downId = null;
        input.setHeavyHeld("touch-heavy", false);
        emit({ type: "action-release", t: performance.now(), action, heldMs: performance.now() - downAt });
      }
    };
    b.addEventListener("pointerup", up);
    b.addEventListener("pointercancel", up);
    b.addEventListener("lostpointercapture", up);
  }

  release();
  return api;
}
