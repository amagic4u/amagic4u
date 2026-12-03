/**
 * STEP 2.5 — BLADE model contract (single source for docs/step2.5/03-blade-model-contract.md).
 *
 * Any BLADE model (temporary blockout or final art) must satisfy this contract so that movement, attacks,
 * hit boxes, weapon trails and every existing test keep working when the GLB file is swapped.
 * `validateBladeGltf` checks a parsed glTF JSON against it (pure, no Babylon). It is run on the current
 * blockout in tests/unit/blade-contract.test.ts and must be run on the final model before it replaces it.
 *
 * Coordinate note: character space is +Z forward, +X the character's right, +Y up, metres. glTF files store
 * the same rig with X mirrored (the Babylon glTF loader's handedness conversion), so a node at character
 * x = +0.31 (right arm) has glTF translation x = -0.31.
 */
import { RIG, ANIMATED_PARTS, BLADE_TIP, type PartName } from "./rig";
import { CLIPS } from "./clips";

export const CONTRACT_VERSION = "blade-contract/1";

/** Scene root node. The simulation moves and yaws its parent; the root itself carries no transform. */
export const MODEL_ROOT: PartName = "BLADE";

/** Runtime-created tip markers (children of LeftBlade/RightBlade at BLADE_TIP). Used for trails and checks. */
export const TIP_NODES = { right: "RightBladeTip", left: "LeftBladeTip", localTip: BLADE_TIP } as const;

/** Material slots looked up by name at runtime or reserved for the art pass. */
export const MATERIAL_SLOTS = {
  BLADE_White: "외장 흰색 장갑 (주 색)",
  BLADE_Joint: "관절·프레임 (어두운 회색)",
  BLADE_Visor: "얼굴 바이저",
  BLADE_Energy: "시안 에너지 (블레이드·코어·눈). setEnergy()가 이 이름으로 발광을 올림 (필수)",
  BLADE_Leaf: "식물 포인트 (Living Core 테마)",
} as const;
export const REQUIRED_RUNTIME_MATERIALS = ["BLADE_Energy"] as const;

/** Clip names and durations the simulation requests (seconds). */
export const CLIP_CONTRACT: ReadonlyArray<{ name: string; duration: number }> = CLIPS.map((c) => ({ name: c.name, duration: c.duration }));

/** Rest translation tolerance (m) against rig.ts; hit-box/FK sync tests use rig.ts values. */
export const REST_TOL_M = 1e-3;
/** Clip duration tolerance (s): clip length = move frame data. */
export const CLIP_TOL_S = 1e-4;

/** Nodes excluded from the body height (weapons). For skinned meshes: vertices bound to these joints. */
const BLADE_NODES = ["LeftBlade", "RightBlade"];
/** STEP 2.6: extra weapon joints of the final model (energy blade, retracted by the runtime). */
const BLADE_ENERGY_JOINTS = ["LeftBladeEnergy", "RightBladeEnergy"];
/** Allowed asset states. FINAL_CANDIDATE (STEP 2.6) = final design candidate, not approved final art (finalArt false). */
export const ASSET_STATUSES = ["TEMPORARY_BLOCKOUT", "FINAL_CANDIDATE", "FINAL"] as const;
/** Body height in rest pose, blades excluded (m). */
export const HEIGHT_RANGE_M: [number, number] = [1.3, 1.7];

/** Mobile budget for the player character (final model must stay inside). */
export const BUDGET = {
  maxTriangles: 15000,
  maxPrimitives: 24,
  maxMaterials: 8,
  maxSkinJoints: 64,
  maxTextureSidePx: 2048,
} as const;

export interface ContractReport {
  ok: boolean;
  violations: string[];
  measured: { heightM: number; triangles: number; primitives: number; materials: number; clips: number; assetStatus: string };
}

/* eslint-disable @typescript-eslint/no-explicit-any */
type GltfJson = any;

const near = (a: number, b: number, tol: number) => Math.abs(a - b) <= tol;

/**
 * Read a float VEC3 / UNSIGNED_BYTE|SHORT VEC4 accessor from the GLB binary chunk (skinned-mesh height check).
 */
function readAccessor(json: GltfJson, bin: Uint8Array, ai: number): number[] {
  const a = json.accessors[ai];
  const bv = json.bufferViews[a.bufferView];
  const comps = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT4: 16 }[a.type as string] ?? 1;
  const size = { 5126: 4, 5125: 4, 5123: 2, 5121: 1 }[a.componentType as number] ?? 4;
  const stride = bv.byteStride ?? comps * size;
  const dv = new DataView(bin.buffer, bin.byteOffset, bin.byteLength);
  const base = (bv.byteOffset ?? 0) + (a.byteOffset ?? 0);
  const out: number[] = [];
  for (let i = 0; i < a.count; i++)
    for (let k = 0; k < comps; k++) {
      const o = base + i * stride + k * size;
      out.push(a.componentType === 5126 ? dv.getFloat32(o, true) : a.componentType === 5125 ? dv.getUint32(o, true) : a.componentType === 5123 ? dv.getUint16(o, true) : dv.getUint8(o));
    }
  return out;
}

export function validateBladeGltf(json: GltfJson, opts: { imageSizes?: Array<[number, number]>; bin?: Uint8Array } = {}): ContractReport {
  const v: string[] = [];
  const nodes: any[] = json.nodes ?? [];
  const names = nodes.map((n) => n.name as string);
  const idx = (n: string) => names.indexOf(n);
  const parentIdx = (i: number) => nodes.findIndex((p) => (p.children ?? []).includes(i));

  // 1. Root
  const scene = json.scenes?.[json.scene ?? 0];
  const roots: number[] = scene?.nodes ?? [];
  if (roots.length !== 1 || names[roots[0]!] !== MODEL_ROOT) v.push(`root: scene must have exactly one root node "${MODEL_ROOT}" (got ${roots.map((r) => names[r]).join(",")})`);
  const root = nodes[idx(MODEL_ROOT)];
  if (root && (root.translation || root.rotation || root.scale || root.matrix)) {
    const t = root.translation ?? [0, 0, 0];
    const r = root.rotation ?? [0, 0, 0, 1];
    const s = root.scale ?? [1, 1, 1];
    if (root.matrix || t.some((x: number) => x !== 0) || r[3] !== 1 || r.slice(0, 3).some((x: number) => x !== 0) || s.some((x: number) => x !== 1)) v.push("root: BLADE must have identity transform");
  }

  // 2-3. Hierarchy and rest translations (glTF X mirrored)
  for (const rn of RIG) {
    const i = idx(rn.name);
    if (i < 0) {
      v.push(`node missing: ${rn.name}`);
      continue;
    }
    if (rn.parent) {
      const p = parentIdx(i);
      if (p < 0 || names[p] !== rn.parent) v.push(`parent: ${rn.name} must be a child of ${rn.parent} (got ${p < 0 ? "none" : names[p]})`);
    }
    const n = nodes[i];
    if (n.matrix) v.push(`rest: ${rn.name} uses matrix; use TRS`);
    const t = n.translation ?? [0, 0, 0];
    const want = [-rn.t[0], rn.t[1], rn.t[2]];
    if (!want.every((w, k) => near(t[k], w, REST_TOL_M))) v.push(`rest: ${rn.name} translation ${JSON.stringify(t)} != ${JSON.stringify(want)} (±${REST_TOL_M} m)`);
    const r = n.rotation ?? [0, 0, 0, 1];
    if (!near(Math.abs(r[3]), 1, 1e-4)) v.push(`rest: ${rn.name} rest rotation must be identity`);
    const s = n.scale ?? [1, 1, 1];
    if (!s.every((x: number) => near(x, 1, 1e-4))) v.push(`rest: ${rn.name} rest scale must be 1`);
  }

  // 4. Materials
  const matNames: string[] = (json.materials ?? []).map((m: any) => m.name);
  for (const m of Object.keys(MATERIAL_SLOTS)) if (!matNames.includes(m)) v.push(`material slot missing: ${m}`);
  const energy = (json.materials ?? []).find((m: any) => m.name === "BLADE_Energy");
  if (energy && !(energy.emissiveFactor ?? []).some((x: number) => x > 0)) v.push("material: BLADE_Energy must be emissive");

  // 5-6. Clips
  const anims: any[] = json.animations ?? [];
  for (const c of CLIP_CONTRACT) {
    const a = anims.find((x) => x.name === c.name);
    if (!a) {
      v.push(`clip missing: ${c.name}`);
      continue;
    }
    let end = 0;
    for (const s of a.samplers) end = Math.max(end, json.accessors[s.input].max?.[0] ?? 0);
    if (!near(end, c.duration, CLIP_TOL_S)) v.push(`clip ${c.name}: duration ${end} != ${c.duration} s`);
    for (const ch of a.channels) {
      const tn = names[ch.target.node];
      if (!ANIMATED_PARTS.includes(tn as PartName)) v.push(`clip ${c.name}: channel targets non-contract node ${tn}`);
      if (!["rotation", "translation", "scale"].includes(ch.target.path)) v.push(`clip ${c.name}: unsupported path ${ch.target.path}`);
    }
  }

  // 7. Asset status
  const ex = json.asset?.extras ?? {};
  const status = String(ex.assetStatus ?? "");
  if (!(ASSET_STATUSES as readonly string[]).includes(status)) v.push(`asset.extras.assetStatus must be one of ${ASSET_STATUSES.join(", ")} (got "${status}")`);
  if ((status === "FINAL") !== (ex.finalArt === true)) v.push("asset.extras.finalArt must be true only when assetStatus is FINAL");

  // 8. Height (rest pose, translation-only chain; rest rotations are identity by rule 3)
  const world = new Map<number, number>();
  const wy = (i: number): number => {
    if (world.has(i)) return world.get(i)!;
    const p = parentIdx(i);
    const y = (nodes[i].translation?.[1] ?? 0) + (p >= 0 ? wy(p) : 0);
    world.set(i, y);
    return y;
  };
  // Body only: in the rest pose the blades hang straight down past the feet, so they are excluded.
  let minY = Infinity;
  let maxY = -Infinity;
  let tris = 0;
  let prims = 0;
  nodes.forEach((n, i) => {
    if (n.mesh === undefined) return;
    const isBlade = BLADE_NODES.includes(names[i]!);
    const skin = n.skin !== undefined ? json.skins?.[n.skin] : undefined;
    for (const p of json.meshes[n.mesh].primitives) {
      prims++;
      const pa = json.accessors[p.attributes.POSITION];
      if (skin) {
        // Skinned mesh (STEP 2.6): vertices are authored in bind (rest) pose, model space; the node transform is
        // ignored by glTF. Weapon vertices = dominant joint is a blade or blade-energy joint.
        if (!opts.bin) {
          v.push(`height: skinned mesh ${names[i]} needs the GLB binary chunk (opts.bin) to measure`);
          continue;
        }
        const pos = readAccessor(json, opts.bin, p.attributes.POSITION);
        const jn = p.attributes.JOINTS_0 !== undefined ? readAccessor(json, opts.bin, p.attributes.JOINTS_0) : [];
        const wt = p.attributes.WEIGHTS_0 !== undefined ? readAccessor(json, opts.bin, p.attributes.WEIGHTS_0) : [];
        for (let k = 0; k < pos.length / 3; k++) {
          let best = 0;
          for (let c = 1; c < 4; c++) if ((wt[k * 4 + c] ?? 0) > (wt[k * 4 + best] ?? 0)) best = c;
          const jname = names[skin.joints[jn[k * 4 + best] ?? 0]] ?? "";
          if (BLADE_NODES.includes(jname) || BLADE_ENERGY_JOINTS.includes(jname)) continue;
          minY = Math.min(minY, pos[k * 3 + 1]!);
          maxY = Math.max(maxY, pos[k * 3 + 1]!);
        }
      } else if (!isBlade) {
        minY = Math.min(minY, wy(i) + pa.min[1]);
        maxY = Math.max(maxY, wy(i) + pa.max[1]);
      }
      tris += Math.floor((p.indices !== undefined ? json.accessors[p.indices].count : pa.count) / 3);
    }
  });
  const height = maxY - minY;
  if (!(height >= HEIGHT_RANGE_M[0] && height <= HEIGHT_RANGE_M[1])) v.push(`body height ${height.toFixed(3)} m outside ${HEIGHT_RANGE_M.join("-")} m`);
  if (minY < -0.05 || minY > 0.05) v.push(`feet: lowest point ${minY.toFixed(3)} m must be at y = 0 (±0.05)`);

  // 9. Budget
  if (tris > BUDGET.maxTriangles) v.push(`budget: ${tris} triangles > ${BUDGET.maxTriangles}`);
  if (prims > BUDGET.maxPrimitives) v.push(`budget: ${prims} primitives (draw calls) > ${BUDGET.maxPrimitives}`);
  if (matNames.length > BUDGET.maxMaterials) v.push(`budget: ${matNames.length} materials > ${BUDGET.maxMaterials}`);
  for (const sk of json.skins ?? []) if (sk.joints.length > BUDGET.maxSkinJoints) v.push(`budget: skin with ${sk.joints.length} joints > ${BUDGET.maxSkinJoints}`);
  for (const [w, h] of opts.imageSizes ?? []) if (Math.max(w, h) > BUDGET.maxTextureSidePx) v.push(`budget: texture ${w}x${h} > ${BUDGET.maxTextureSidePx}px`);

  return {
    ok: v.length === 0,
    violations: v,
    measured: { heightM: Math.round(height * 1000) / 1000, triangles: tris, primitives: prims, materials: matNames.length, clips: anims.length, assetStatus: status },
  };
}
