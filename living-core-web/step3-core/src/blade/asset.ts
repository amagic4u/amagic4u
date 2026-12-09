/**
 * BLADE model files.
 * BLADE_GLB stays the temporary blockout (STEP 2/2.5 tests import it as the blockout reference; unchanged).
 * STEP 2.6: the game picks a model with `?model=` (default: the final-design candidate).
 */
export const BLADE_GLB = "BLADE_blockout_v0.glb";

export const BLADE_MODELS = {
  final: "BLADE_final_v1.glb",
  "final-lod1": "BLADE_final_v1_lod1.glb",
  blockout: BLADE_GLB,
} as const;
export type BladeModelId = keyof typeof BLADE_MODELS;
export const DEFAULT_BLADE_MODEL: BladeModelId = "final";

/** Resolve the `?model=` query value; unknown or missing values fall back to the default. */
export function resolveBladeModel(param: string | null | undefined): { id: BladeModelId; file: string } {
  const id = (param && param in BLADE_MODELS ? param : DEFAULT_BLADE_MODEL) as BladeModelId;
  return { id, file: BLADE_MODELS[id] };
}
