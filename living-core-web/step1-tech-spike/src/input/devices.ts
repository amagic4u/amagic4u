/**
 * Device adapters: keyboard and touch (Pointer Events) -> InputBuffer.
 */
import type { InputBuffer } from "../core/input";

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
    if (KEY_AXES[e.code]) {
      e.preventDefault();
      held.add(e.code);
      update();
    }
  };
  const onUp = (e: KeyboardEvent) => {
    if (held.delete(e.code)) update();
  };
  const onBlur = () => {
    held.clear();
    update();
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

export interface TouchControls {
  root: HTMLElement;
  /** Clears the held joystick vector (call on blur / visibility hidden). */
  reset(): void;
  stats: { joystickStarts: number; jumpTaps: number; maxSimultaneousPointers: number };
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
  root.append(zone, jump);
  host.appendChild(root);

  const RADIUS = 60;
  const active = new Set<number>();
  let owner: number | null = null;
  let ox = 0;
  let oy = 0;
  const stats = { joystickStarts: 0, jumpTaps: 0, maxSimultaneousPointers: 0 };
  const track = (id: number, on: boolean) => {
    if (on) active.add(id);
    else active.delete(id);
    stats.maxSimultaneousPointers = Math.max(stats.maxSimultaneousPointers, active.size);
  };

  const release = () => {
    owner = null;
    base.style.display = "none";
    knob.style.transform = "translate(-50%, -50%)";
    input.setAxis("touch", 0, 0);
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
    e.preventDefault();
  });
  const end = (e: PointerEvent) => {
    track(e.pointerId, false);
    if (e.pointerId === owner) release();
  };
  zone.addEventListener("pointerup", end);
  zone.addEventListener("pointercancel", end);
  zone.addEventListener("lostpointercapture", end);

  jump.addEventListener("pointerdown", (e) => {
    track(e.pointerId, true);
    stats.jumpTaps++;
    input.pressJump();
    e.preventDefault();
  });
  jump.addEventListener("pointerup", (e) => track(e.pointerId, false));
  jump.addEventListener("pointercancel", (e) => track(e.pointerId, false));
  root.addEventListener("contextmenu", (e) => e.preventDefault());

  release();
  return { root, reset: release, stats };
}
