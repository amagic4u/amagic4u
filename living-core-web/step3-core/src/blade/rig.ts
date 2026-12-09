/**
 * BLADE temporary blockout rig (character space: +Z forward, +X character's right, +Y up, metres).
 * Rigid node hierarchy, no skinning. Shared by the GLB generator and the forward-kinematics
 * sampler used in tests, so the hitbox-sync checks use exactly the geometry that is exported.
 *
 * No imports except other data files (also loaded by node --experimental-strip-types).
 */

export type PartName =
  | "BLADE"
  | "Hips"
  | "Torso"
  | "Head"
  | "Eyes"
  | "LeftArm"
  | "RightArm"
  | "LeftLeg"
  | "RightLeg"
  | "LeftBlade"
  | "RightBlade"
  | "EnergyEffects";

export interface RigNode {
  name: PartName;
  parent: PartName | null;
  /** Rest translation relative to the parent. */
  t: [number, number, number];
}

export const RIG: readonly RigNode[] = [
  { name: "BLADE", parent: null, t: [0, 0, 0] },
  { name: "Hips", parent: "BLADE", t: [0, 0.5, 0] },
  { name: "Torso", parent: "Hips", t: [0, 0.06, 0] },
  { name: "Head", parent: "Torso", t: [0, 0.44, 0] },
  { name: "Eyes", parent: "Head", t: [0, 0.22, 0.27] },
  { name: "EnergyEffects", parent: "Torso", t: [0, 0.22, 0.2] },
  { name: "RightArm", parent: "Torso", t: [0.31, 0.33, 0] },
  { name: "LeftArm", parent: "Torso", t: [-0.31, 0.33, 0] },
  { name: "RightBlade", parent: "RightArm", t: [0, -0.36, 0] },
  { name: "LeftBlade", parent: "LeftArm", t: [0, -0.36, 0] },
  { name: "RightLeg", parent: "Hips", t: [0.13, -0.02, 0] },
  { name: "LeftLeg", parent: "Hips", t: [-0.13, -0.02, 0] },
];

/** Arms and blades point along local -Y at rest. */
export const ARM_LENGTH = 0.36;
export const BLADE_LENGTH = 0.68;
/** Blade tip in blade-node local space. */
export const BLADE_TIP: [number, number, number] = [0, -BLADE_LENGTH, 0];
export const LEG_LENGTH = 0.48;

/** Parts that carry animation channels. */
export const ANIMATED_PARTS: readonly PartName[] = [
  "Hips",
  "Torso",
  "Head",
  "LeftArm",
  "RightArm",
  "LeftBlade",
  "RightBlade",
  "LeftLeg",
  "RightLeg",
  "EnergyEffects",
];
