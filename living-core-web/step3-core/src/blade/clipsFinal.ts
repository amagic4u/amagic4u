/**
 * STEP 2.6 — clips added for the final-candidate model. The 18 contract clips (clips.ts) are reused
 * unchanged, so every attack pose and hit-window timing stays identical to the blockout (hit box sync).
 * Victory and Defeat are presentation clips: they never run during an attack (see render/bladePresentation.ts).
 */
import { CLIPS, GUARD, type Clip, type ClipKey, type Pose } from "./clips.ts";
import type { PartName } from "./rig.ts";

function pose(over: Pose): Pose {
  const out: Pose = {};
  for (const k of Object.keys(GUARD) as PartName[]) out[k] = { ...GUARD[k], ...over[k] };
  return out;
}
const key = (t: number, over: Pose = {}): ClipKey => ({ t: Math.round(t * 1e6) / 1e6, pose: pose(over) });

const armsUp: Pose = {
  RightArm: { r: [-165, 0, 22] },
  LeftArm: { r: [-165, 0, -22] },
  RightBlade: { r: [0, 0, 0] },
  LeftBlade: { r: [0, 0, 0] },
};

export const VICTORY: Clip = {
  name: "Victory",
  duration: 1.6,
  loop: false,
  keys: [
    key(0),
    // anticipation: crouch, blades low
    key(0.22, { Hips: { p: [0, 0.45, 0] }, Torso: { r: [14, 0, 0] }, Head: { r: [8, 0, 0] }, RightArm: { r: [-20, 0, 30] }, LeftArm: { r: [-20, 0, -30] } }),
    // hop with both blades raised
    key(0.5, { ...armsUp, Hips: { p: [0, 0.56, 0] }, Torso: { r: [-10, 0, 0] }, Head: { r: [-14, 0, 0] }, EnergyEffects: { s: 1.6 } }),
    key(0.8, { ...armsUp, Hips: { p: [0, 0.5, 0] }, Torso: { r: [-6, 0, 0] }, Head: { r: [-10, 0, 0] }, EnergyEffects: { s: 1.4 } }),
    // settle into a crossed-blade salute (held)
    key(1.2, { Torso: { r: [-3, 12, 0] }, Head: { r: [-6, -8, 4] }, RightArm: { r: [-95, -30, 10] }, LeftArm: { r: [-70, 25, -25] }, RightBlade: { r: [-80, 0, 0] }, LeftBlade: { r: [-40, 0, 0] }, EnergyEffects: { s: 1.2 } }),
    key(1.6, { Torso: { r: [-3, 12, 0] }, Head: { r: [-6, -8, 4] }, RightArm: { r: [-95, -30, 10] }, LeftArm: { r: [-70, 25, -25] }, RightBlade: { r: [-80, 0, 0] }, LeftBlade: { r: [-40, 0, 0] }, EnergyEffects: { s: 1.2 } }),
  ],
};

const sit: Pose = {
  Hips: { p: [0, 0.14, -0.05], r: [-8, 0, 0] },
  RightLeg: { r: [-84, 8, 8] },
  LeftLeg: { r: [-84, -8, -8] },
};

export const DEFEAT: Clip = {
  name: "Defeat",
  duration: 1.4,
  loop: false,
  keys: [
    key(0),
    // stagger back
    key(0.25, { Torso: { r: [-18, 0, 0] }, Head: { r: [-20, 0, 0] }, RightArm: { r: [-10, 0, 35] }, LeftArm: { r: [-10, 0, -35] }, EnergyEffects: { s: 0.9 } }),
    // drop to a sitting slump, power down
    key(0.7, { ...sit, Torso: { r: [10, 0, 0] }, Head: { r: [12, 0, 0] }, RightArm: { r: [0, 0, 18] }, LeftArm: { r: [0, 0, -18] }, RightBlade: { r: [-30, 0, 0] }, LeftBlade: { r: [-30, 0, 0] }, EnergyEffects: { s: 0.6 } }),
    key(1.4, { ...sit, Torso: { r: [26, 0, 0] }, Head: { r: [30, 0, 8] }, RightArm: { r: [6, 0, 12] }, LeftArm: { r: [6, 0, -12] }, RightBlade: { r: [-12, 0, 0] }, LeftBlade: { r: [-12, 0, 0] }, EnergyEffects: { s: 0.4 } }),
  ],
};

/** Clips written into the final-candidate GLB: the 18 contract clips (unchanged) + Victory + Defeat. */
export const FINAL_CLIPS: readonly Clip[] = [...CLIPS, VICTORY, DEFEAT];

/** STEP 2.6 request names -> contract (in-game) clip names. The contract names are kept (STEP 2/2.5 tests). */
export const CLIP_NAME_MAP: ReadonlyArray<[string, string]> = [
  ["Idle", "Idle"],
  ["Walk", "Walk"],
  ["Run", "Run"],
  ["Start", "Start"],
  ["Stop", "Stop"],
  ["Turn", "Turn"],
  ["Jump", "Jump"],
  ["Fall", "Fall"],
  ["Land", "Land"],
  ["Dash", "Dash"],
  ["Attack_1", "Attack1"],
  ["Attack_2", "Attack2"],
  ["Attack_3", "Attack3"],
  ["Attack_4", "Attack4"],
  ["HeavyAttack", "HeavyCharge + HeavySlash"],
  ["StormBreaker", "StormBreaker"],
  ["Hit", "Hurt"],
  ["Victory", "Victory"],
  ["Defeat", "Defeat"],
];
