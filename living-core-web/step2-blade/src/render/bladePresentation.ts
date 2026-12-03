/**
 * STEP 2.6 — BLADE presentation state (pure, no Babylon): face expression, blade drawn/sheathed, blink,
 * and the render-only Victory / Defeat clips.
 *
 * Rules (docs/step2.6/04-animation.md):
 *  - Never changes the simulation. Overrides (Victory/Defeat) apply only while the player has no attack,
 *    dash or charge in progress, so the attack clips that the hit windows are checked against are never replaced.
 *  - An override is used only if the loaded GLB has that clip (the blockout has neither -> no change there).
 */
import type { ActionKind, CombatEvent } from "../game/combat";

export const EXPRESSIONS = ["Alert", "Attack", "Hit", "Victory"] as const;
export type Expression = "Idle" | (typeof EXPRESSIONS)[number];

export interface PresentationInput {
  dt: number;
  events: readonly CombatEvent[];
  action: ActionKind;
  /** Horizontal speed (m/s). */
  speed: number;
  grounded: boolean;
  /** Distance (m) to the nearest living target, Infinity if none. */
  nearestTarget: number;
  /** Clip and clip time the simulation requests. */
  simClip: string;
  simT: number;
}

export interface PresentationOutput {
  clip: string;
  t: number;
  override: "Victory" | "Defeat" | null;
  expression: Expression;
  /** Morph weights in EXPRESSIONS order (smoothed). */
  weights: number[];
  /** 0 = blades retracted, 1 = drawn. */
  drawn: number;
  /** 0 = eyes open, 1 = closed. */
  blink: number;
}

export const PRESENTATION = {
  victoryLen: 1.6,
  victoryHold: 0.8,
  victoryWindow: 2.5,
  defeatLen: 1.4,
  defeatHold: 1.0,
  alertRange: 6,
  combatMemory: 2.5,
  sheatheAfter: 4,
  drawRate: 1 / 0.25,
  weightRate: 14,
  blinkEvery: 3.2,
  blinkLen: 0.12,
  stillSpeed: 0.3,
} as const;

const ATTACKING: ReadonlySet<ActionKind> = new Set(["light", "heavyCharge", "heavy", "storm", "dash"]);

export function createPresentation(clipNames: readonly string[]) {
  const has = new Set(clipNames);
  let override: "Victory" | "Defeat" | null = null;
  let overrideT = 0;
  let victoryPendingT = -1;
  let defeatPending = false;
  let combatT = Infinity;
  let calmT = Infinity;
  let drawn = 0;
  let blinkClock = 0;
  const weights = EXPRESSIONS.map(() => 0);

  function update(inp: PresentationInput): PresentationOutput {
    const P = PRESENTATION;
    const dt = Math.max(0, Math.min(0.25, inp.dt));
    for (const e of inp.events) {
      if (e.type === "kill" && has.has("Victory")) victoryPendingT = P.victoryWindow;
      if (e.type === "playerReset" && has.has("Defeat")) defeatPending = true;
      if (e.type === "hit" || e.type === "playerHurt" || e.type === "swing" || e.type === "stormStart" || e.type === "dash") combatT = 0;
    }
    const attacking = ATTACKING.has(inp.action);
    if (attacking) combatT = 0;
    else combatT += dt;

    // ---- overrides (render-only)
    const still = inp.speed < P.stillSpeed && inp.grounded;
    if (override && (attacking || !still)) override = null; // player input always wins
    if (defeatPending) {
      defeatPending = false;
      if (!attacking) {
        override = "Defeat";
        overrideT = 0;
        victoryPendingT = -1;
      }
    }
    if (victoryPendingT > 0) victoryPendingT -= dt;
    if (!override && victoryPendingT > 0 && inp.action === "none" && still) {
      override = "Victory";
      overrideT = 0;
      victoryPendingT = -1;
    }
    if (override) {
      overrideT += dt;
      const end = override === "Victory" ? P.victoryLen + P.victoryHold : P.defeatLen + P.defeatHold;
      if (overrideT >= end) override = null;
    }

    // ---- expression
    let expression: Expression = "Idle";
    if (override === "Defeat" || inp.action === "hurt") expression = "Hit";
    else if (override === "Victory") expression = "Victory";
    else if (attacking) expression = "Attack";
    else if (inp.nearestTarget <= P.alertRange || combatT < P.combatMemory) expression = "Alert";
    const k = 1 - Math.exp(-P.weightRate * dt);
    EXPRESSIONS.forEach((name, i) => {
      weights[i]! += ((name === expression ? 1 : 0) - weights[i]!) * k;
    });

    // ---- blades: drawn instantly when an attack starts, retract after calm time
    const inCombat = attacking || inp.action === "hurt" || combatT < P.combatMemory || inp.nearestTarget <= P.alertRange || override === "Victory";
    calmT = inCombat ? 0 : calmT + dt;
    if (attacking) drawn = 1;
    else if (calmT < P.sheatheAfter) drawn = Math.min(1, drawn + P.drawRate * dt);
    else drawn = Math.max(0, drawn - P.drawRate * dt);
    if (override === "Defeat") drawn = Math.max(0, drawn - P.drawRate * dt);

    // ---- blink (not while hit / victory)
    blinkClock += dt;
    if (blinkClock > P.blinkEvery) blinkClock -= P.blinkEvery;
    const blink = expression === "Idle" || expression === "Alert" ? (blinkClock < P.blinkLen ? Math.sin((Math.PI * blinkClock) / P.blinkLen) : 0) : 0;

    const clip = override ?? inp.simClip;
    const t = override ? overrideT : inp.simT;
    return { clip, t, override, expression, weights: weights.slice(), drawn, blink };
  }

  return { update };
}
