/**
 * STEP 2.6 — optional features of the final-candidate BLADE model, applied on top of render/blade.ts
 * (which is unchanged and still drives every contract clip):
 *  - face expression: morph targets on the BLADE_eyes mesh (Alert / Attack / Hit / Victory; Idle = base)
 *  - blink: Y scale of the eyes mesh
 *  - blade drawn/sheathed: scale of the RightBladeEnergy / LeftBladeEnergy joints
 * Every feature is skipped when the model lacks it (blockout), so the blockout renders exactly as before.
 */
import type { AssetContainer } from "@babylonjs/core/assetContainer";
import type { AbstractMesh } from "@babylonjs/core/Meshes/abstractMesh";
import type { TransformNode } from "@babylonjs/core/Meshes/transformNode";
import type { BladeVisual } from "./blade";
import { EXPRESSIONS } from "./bladePresentation";

export interface BladeExtras {
  hasExpressions: boolean;
  hasSheath: boolean;
  skinned: boolean;
  setExpression(weights: readonly number[]): void;
  setBlink(k: number): void;
  setDrawn(k: number): void;
  info(): { expressionTargets: string[]; drawn: number; skinned: boolean };
}

export function createBladeExtras(container: AssetContainer, visual: BladeVisual): BladeExtras {
  const meshes = container.meshes as AbstractMesh[];
  const eyes = meshes.find((m) => m.morphTargetManager && m.morphTargetManager.numTargets > 0) ?? null;
  const mtm = eyes?.morphTargetManager ?? null;
  const targetIdx = EXPRESSIONS.map((name) => {
    if (!mtm) return -1;
    for (let i = 0; i < mtm.numTargets; i++) if (mtm.getTarget(i).name === name) return i;
    return -1;
  });
  const energy = (["RightBladeEnergy", "LeftBladeEnergy"] as const).map((n) => visual.nodes.get(n)).filter((n): n is TransformNode => !!n);
  const skinned = meshes.some((m) => !!m.skeleton);
  // Skinned bounds are the bind pose; swings move vertices outside them -> never frustum-cull the player.
  for (const m of meshes) if (m.skeleton) m.alwaysSelectAsActiveMesh = true;
  let drawn = 1;

  return {
    hasExpressions: targetIdx.some((i) => i >= 0),
    hasSheath: energy.length === 2,
    skinned,
    setExpression(weights) {
      if (!mtm) return;
      targetIdx.forEach((ti, i) => {
        if (ti >= 0) mtm.getTarget(ti).influence = Math.max(0, Math.min(1, weights[i] ?? 0));
      });
    },
    setBlink(k) {
      if (eyes) eyes.scaling.y = 1 - 0.9 * Math.max(0, Math.min(1, k));
    },
    setDrawn(k) {
      drawn = Math.max(0, Math.min(1, k));
      const sy = Math.max(0.001, drawn);
      const sxz = 0.4 + 0.6 * drawn;
      for (const n of energy) n.scaling.set(sxz, sy, sxz);
    },
    info() {
      const names: string[] = [];
      if (mtm) for (let i = 0; i < mtm.numTargets; i++) names.push(mtm.getTarget(i).name);
      return { expressionTargets: names, drawn: Math.round(drawn * 100) / 100, skinned };
    },
  };
}
