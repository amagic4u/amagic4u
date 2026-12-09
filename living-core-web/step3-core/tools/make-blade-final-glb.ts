/**
 * STEP 2.6 — generates the BLADE final-candidate model (separate files; the blockout is not touched):
 *   public/assets/models/BLADE_final_v1.glb       (LOD0)
 *   public/assets/models/BLADE_final_v1_lod1.glb  (LOD1, about half the triangles)
 *
 * Source of truth = this file + tools/meshkit.ts + src/blade/rig.ts + src/blade/clipsFinal.ts.
 * No third-party art, no external tools. Deterministic output.
 *
 * Structure (see docs/step2.6/03-rig-and-materials.md):
 *  - same rig nodes / rest translations as the blockout (model contract blade-contract/1)
 *  - one rigid-skinned body mesh (every vertex weight 1.0 on one joint) -> one draw call per material
 *  - extra joints RightBladeEnergy / LeftBladeEnergy (energy blade, scaled by the runtime to sheathe it)
 *  - BLADE_eyes mesh on the Eyes node with morph targets Alert / Attack / Hit / Victory (Idle = base)
 *  - 18 contract clips (unchanged keys) + Victory + Defeat
 *
 * Run: node --experimental-strip-types tools/make-blade-final-glb.ts
 */
import { writeFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { ANIMATED_PARTS, RIG, type PartName } from "../src/blade/rig.ts";
import { FINAL_CLIPS } from "../src/blade/clipsFinal.ts";
import { bakeClip } from "../src/blade/fk.ts";
import { quatToGltf, vecToGltf } from "../src/blade/quat.ts";
import { bladeLoft, capsuleProfile, empty, fixWinding, lathe, leaf, merge, mirrorX, rotate, superEllipsoid, torus, translate, tube, scaleGeo, type Geo, type V3 } from "./meshkit.ts";

type Mat = "white" | "joint" | "visor" | "energy" | "leaf" | "frame";
type Joint = Exclude<PartName, "BLADE"> | "RightBladeEnergy" | "LeftBladeEnergy";

const MAT_ORDER: Mat[] = ["white", "joint", "visor", "energy", "leaf", "frame"];
const MATERIALS: Record<Mat, object> = {
  white: {
    name: "BLADE_White",
    pbrMetallicRoughness: { baseColorFactor: [0.86, 0.885, 0.92, 1], metallicFactor: 0, roughnessFactor: 0.34 },
    extensions: { KHR_materials_clearcoat: { clearcoatFactor: 0.7, clearcoatRoughnessFactor: 0.14 } },
  },
  joint: { name: "BLADE_Joint", pbrMetallicRoughness: { baseColorFactor: [0.6, 0.63, 0.68, 1], metallicFactor: 0.55, roughnessFactor: 0.3 } },
  visor: {
    name: "BLADE_Visor",
    pbrMetallicRoughness: { baseColorFactor: [0.012, 0.02, 0.035, 1], metallicFactor: 0.1, roughnessFactor: 0.1 },
    extensions: { KHR_materials_clearcoat: { clearcoatFactor: 1, clearcoatRoughnessFactor: 0.05 } },
  },
  energy: { name: "BLADE_Energy", pbrMetallicRoughness: { baseColorFactor: [0.2, 0.85, 1, 1], metallicFactor: 0, roughnessFactor: 0.4 }, emissiveFactor: [0, 0.85, 1] },
  leaf: { name: "BLADE_Leaf", pbrMetallicRoughness: { baseColorFactor: [0.22, 0.6, 0.33, 1], metallicFactor: 0, roughnessFactor: 0.55 } },
  frame: { name: "BLADE_Frame", pbrMetallicRoughness: { baseColorFactor: [0.05, 0.06, 0.08, 1], metallicFactor: 0.3, roughnessFactor: 0.5 } },
};

// ---------- rest world positions (character space) ----------
const restWorld = new Map<string, V3>();
for (const n of RIG) {
  const p = n.parent ? restWorld.get(n.parent)! : ([0, 0, 0] as V3);
  restWorld.set(n.name, [p[0] + n.t[0], p[1] + n.t[1], p[2] + n.t[2]]);
}
const ENERGY_OFFSET: V3 = [0, -0.1, 0];
for (const side of ["Right", "Left"] as const) {
  const b = restWorld.get(`${side}Blade`)!;
  restWorld.set(`${side}BladeEnergy`, [b[0] + ENERGY_OFFSET[0], b[1] + ENERGY_OFFSET[1], b[2] + ENERGY_OFFSET[2]]);
}

// ---------- design (character space, rest pose) ----------
interface Part {
  joint: Joint;
  mat: Mat;
  geo: Geo;
}

const spow = (x: number, e: number) => Math.sign(x) * Math.pow(Math.abs(x), e);
/** Point on a superellipsoid surface (th around Y from +X toward +Z, ph latitude), pushed out by `off`. */
function sePoint(c: V3, r: V3, e1: number, e2: number, th: number, ph: number, off = 0): V3 {
  const p: V3 = [r[0] * spow(Math.cos(ph), e1) * spow(Math.cos(th), e2), r[1] * spow(Math.sin(ph), e1), r[2] * spow(Math.cos(ph), e1) * spow(Math.sin(th), e2)];
  const l = Math.hypot(p[0] / r[0], p[1] / r[1], p[2] / r[2]) || 1;
  const n: V3 = [p[0] / r[0] / r[0] / l, p[1] / r[1] / r[1] / l, p[2] / r[2] / r[2] / l];
  const nl = Math.hypot(...n) || 1;
  return [c[0] + p[0] + (n[0] / nl) * off, c[1] + p[1] + (n[1] / nl) * off, c[2] + p[2] + (n[2] / nl) * off];
}
const range = (n: number, f: (t: number) => V3): V3[] => Array.from({ length: n + 1 }, (_, i) => f(i / n));
const deg = (d: number) => (d * Math.PI) / 180;

function design(q: number): Part[] {
  const S = (n: number) => Math.max(6, Math.round(n * q));
  const parts: Part[] = [];
  const P = (joint: Joint, mat: Mat, geo: Geo) => parts.push({ joint, mat, geo });
  const at = (g: Geo, t: V3) => translate(g, t);

  // ---- Head: big rounded helmet + glossy face visor, ear pods, leaf sprout
  const HEAD_C: V3 = [0, 1.21, 0];
  const HEAD_R: V3 = [0.27, 0.235, 0.25];
  P("Head", "white", superEllipsoid(HEAD_C, HEAD_R, 0.8, 0.85, S(44), S(30)));
  P("Head", "visor", superEllipsoid(VISOR_C, VISOR_R, VISOR_E1, VISOR_E2, S(40), S(24)));
  // visor rim (silver) following the visor outline on the shell
  P("Head", "joint", tube(range(S(40), (t) => visorRim(t)), 0.009, S(8)));
  for (const sx of [1, -1]) {
    const pod = rotate(lathe(capsuleProfile(0.07, 0.07, -0.025, 0.025, S(4)), S(24)), [0, 0, 90]);
    P("Head", "joint", at(pod, [sx * 0.262, 1.19, -0.01]));
    P("Head", "energy", at(rotate(torus(0.048, 0.008, S(24), S(6)), [0, 0, 90]), [sx * 0.322, 1.19, -0.01]));
    P("Head", "frame", at(rotate(lathe(capsuleProfile(0.03, 0.03, -0.01, 0.01, S(3)), S(16)), [0, 0, 90]), [sx * 0.328, 1.19, -0.01]));
  }
  // leaf sprout (Living Core: nature on technology)
  const stem: V3[] = range(S(8), (t) => [0.012 * Math.sin(t * 2), 1.425 + 0.1 * t, -0.03 - 0.03 * t * t]);
  P("Head", "leaf", tube(stem, (t) => 0.013 - 0.005 * t, S(8)));
  const tip = stem[stem.length - 1]!;
  P("Head", "leaf", at(rotate(leaf(0.13, 0.038, 0.035, S(10)), [-25, 20, -50]), tip));
  P("Head", "leaf", at(rotate(leaf(0.1, 0.032, 0.03, S(10)), [-35, -30, 55]), tip));
  // neck
  P("Head", "frame", at(lathe([[0, 0.93], [0.055, 0.93], [0.05, 1.0], [0.045, 1.04], [0, 1.04]], S(16)), [0, 0, 0]));

  // ---- Torso: chest shell, waist frame, abdomen plate, collar, backpack, energy lines
  const CH_C: V3 = [0, 0.775, 0];
  const CH_R: V3 = [0.215, 0.19, 0.165];
  P("Torso", "white", superEllipsoid(CH_C, CH_R, 0.75, 0.9, S(40), S(26)));
  P("Torso", "frame", lathe([[0, 0.54], [0.1, 0.54], [0.115, 0.58], [0.095, 0.62], [0.11, 0.66], [0, 0.66]], S(24)));
  P("Torso", "white", superEllipsoid([0, 0.605, 0.055], [0.12, 0.05, 0.075], 0.6, 0.8, S(24), S(12)));
  P("Torso", "joint", at(torus(0.078, 0.022, S(28), S(8)), [0, 0.945, 0]));
  P("Torso", "joint", at(rotate(torus(0.064, 0.013, S(24), S(6)), [90, 0, 0]), [0, 0.78, 0.172]));
  for (const sx of [1, -1]) P("Torso", "joint", superEllipsoid([sx * 0.27, 0.885, 0], [0.058, 0.058, 0.058], 1, 1, S(16), S(12)));
  // V energy lines from the core to the collar
  for (const sx of [1, -1]) {
    const line = range(S(14), (t) => sePoint(CH_C, CH_R, 0.75, 0.9, deg(90 - sx * (12 + 48 * t)), deg(8 + 50 * t), 0.002));
    P("Torso", "energy", tube(line, 0.0075, S(6)));
    const side = range(S(10), (t) => sePoint(CH_C, CH_R, 0.75, 0.9, deg(90 - sx * (70 + 40 * t)), deg(-35 + 10 * t), 0.002));
    P("Torso", "energy", tube(side, 0.006, S(6)));
  }
  // backpack with vents and twin thrusters
  P("Torso", "white", superEllipsoid([0, 0.8, -0.165], [0.15, 0.145, 0.075], 0.5, 0.6, S(28), S(16)));
  for (const sx of [1, -1]) {
    P("Torso", "energy", tube(range(S(6), (t) => [sx * 0.065, 0.74 + 0.14 * t, -0.238]), 0.011, S(6)));
    P("Torso", "frame", at(lathe([[0, 0.0], [0.03, 0.0], [0.042, -0.05], [0.036, -0.05], [0.024, -0.01], [0, -0.01]], S(16)), [sx * 0.07, 0.675, -0.18]));
  }

  // ---- EnergyEffects: chest core (pulses with the clips' scale channel)
  P("EnergyEffects", "energy", superEllipsoid(restWorld.get("EnergyEffects")!, [0.05, 0.05, 0.032], 1, 1, S(16), S(12)));

  // ---- Hips: pelvis, hip joints, belt line
  const PV_C: V3 = [0, 0.5, 0];
  const PV_R: V3 = [0.17, 0.08, 0.13];
  P("Hips", "white", superEllipsoid(PV_C, PV_R, 0.6, 0.8, S(32), S(14)));
  P("Hips", "energy", tube(range(S(40), (t) => sePoint(PV_C, PV_R, 0.6, 0.8, t * 2 * Math.PI, deg(4), 0.003)), 0.006, S(6)));
  for (const sx of [1, -1]) P("Hips", "joint", superEllipsoid([sx * 0.13, 0.465, 0], [0.055, 0.055, 0.055], 1, 1, S(16), S(12)));

  // ---- one side (right, +X); the left is mirrored
  const side = (sx: 1 | -1) => {
    const R = sx === 1 ? "Right" : "Left";
    const m = (g: Geo) => (sx === 1 ? g : mirrorX(g));
    const arm = `${R}Arm` as Joint;
    const blade = `${R}Blade` as Joint;
    const energy = `${R}BladeEnergy` as Joint;
    const leg = `${R}Leg` as Joint;
    // shoulder pad + stripe
    const SP_C: V3 = [0.335, 0.915, 0];
    const SP_R: V3 = [0.1, 0.085, 0.1];
    P(arm, "white", m(superEllipsoid(SP_C, SP_R, 0.7, 0.9, S(28), S(16))));
    P(arm, "energy", m(tube(range(S(16), (t) => sePoint(SP_C, SP_R, 0.7, 0.9, deg(-70 + 140 * t), deg(-12), 0.002)), 0.0065, S(6))));
    // upper arm frame, elbow, forearm armour with ring, wrist cuff
    P(arm, "frame", m(at(lathe(capsuleProfile(0.034, 0.036, 0.72, 0.87, S(3)), S(14)), [0.31, 0, 0])));
    P(arm, "joint", m(superEllipsoid([0.31, 0.71, 0], [0.043, 0.043, 0.043], 1, 1, S(14), S(10))));
    P(arm, "white", m(at(lathe(capsuleProfile(0.064, 0.05, 0.585, 0.69, S(4)), S(22)), [0.31, 0, 0])));
    P(arm, "energy", m(at(torus(0.064, 0.007, S(22), S(6)), [0.31, 0.635, 0])));
    P(arm, "joint", m(at(torus(0.052, 0.013, S(20), S(6)), [0.31, 0.575, 0])));
    // hand + hilt (on the blade joint: hand and grip move together)
    P(blade, "frame", m(superEllipsoid([0.31, 0.535, 0.004], [0.046, 0.044, 0.05], 0.8, 0.8, S(14), S(10))));
    P(blade, "joint", m(superEllipsoid([0.31, 0.585, 0], [0.018, 0.018, 0.018], 1, 1, S(10), S(8))));
    P(blade, "frame", m(at(lathe([[0, 0.43], [0.018, 0.43], [0.018, 0.58], [0, 0.58]], S(10)), [0.31, 0, 0])));
    P(blade, "joint", m(at(lathe([[0, 0.425], [0.03, 0.425], [0.042, 0.44], [0.04, 0.462], [0.022, 0.475], [0, 0.475]], S(18), 1, 1.35), [0.31, 0, 0])));
    P(blade, "energy", m(at(torus(0.03, 0.006, S(16), S(5)), [0.31, 0.428, 0])));
    // energy blade (own joint so the runtime can retract it)
    const eb = restWorld.get(energy)!;
    P(energy, "energy", m(at(bladeLoft(0, -0.58, 0.078, 0.02, S(16), S(12)), [0.31, eb[1], 0])));
    // leg: thigh frame, knee, knee guard, shin armour + stripe, foot, sole
    P(leg, "frame", m(at(lathe(capsuleProfile(0.04, 0.042, 0.3, 0.45, S(3)), S(14)), [0.13, 0, 0])));
    P(leg, "joint", m(superEllipsoid([0.13, 0.285, 0], [0.048, 0.048, 0.048], 1, 1, S(14), S(10))));
    P(leg, "white", m(superEllipsoid([0.13, 0.3, 0.04], [0.048, 0.045, 0.03], 0.7, 0.8, S(16), S(10))));
    P(leg, "white", m(at(lathe(capsuleProfile(0.07, 0.056, 0.095, 0.255, S(4)), S(22)), [0.13, 0, 0])));
    P(leg, "energy", m(tube(range(S(8), (t) => { const y = 0.12 + 0.12 * t; const r = 0.07 - (0.014 * (y - 0.095)) / 0.16; return [0.13, y, r + 0.002]; }), 0.006, S(6))));
    P(leg, "white", m(superEllipsoid([0.13, 0.05, 0.035], [0.072, 0.045, 0.118], 0.5, 0.8, S(24), S(12))));
    P(leg, "frame", m(superEllipsoid([0.13, 0.014, 0.035], [0.076, 0.014, 0.122], 0.3, 0.8, S(24), S(8))));
  };
  side(1);
  side(-1);
  return parts;
}

// Visor shape (shared with the eyes, which sit on its surface)
const VISOR_C: V3 = [0, 1.19, 0.07];
const VISOR_R: V3 = [0.215, 0.15, 0.205];
const VISOR_E1 = 0.7;
const VISOR_E2 = 0.8;
/** Visor front surface z (character space) at (x, y), or null outside the visor. */
function visorZ(x: number, y: number): number | null {
  const xa = Math.abs(x - VISOR_C[0]) / VISOR_R[0];
  const ya = Math.abs(y - VISOR_C[1]) / VISOR_R[1];
  const A = 1 - Math.pow(ya, 2 / VISOR_E1);
  if (A <= 0) return null;
  const B = Math.pow(A, VISOR_E1 / VISOR_E2) - Math.pow(xa, 2 / VISOR_E2);
  if (B <= 0) return null;
  return VISOR_C[2] + VISOR_R[2] * Math.pow(B, VISOR_E2 / 2);
}
function visorRim(t: number): V3 {
  // outline of the visor where it emerges from the shell: a superellipse in the face plane
  const th = t * 2 * Math.PI;
  const x = 0.2 * spow(Math.cos(th), 0.8);
  const y = 1.19 + 0.138 * spow(Math.sin(th), 0.7);
  const z = (visorZ(x * 0.995, y) ?? 0.2) - 0.012;
  return [x, y, z];
}

// ---------- eyes: base (Idle) + morph targets ----------
type EyeShape = { center: (u: number) => [number, number]; half: number };
const EXPRESSIONS = ["Alert", "Attack", "Hit", "Victory"] as const;
function eyeShapes(x0: number, inner: number): Record<"Idle" | (typeof EXPRESSIONS)[number], EyeShape> {
  // `inner` = direction toward the nose (-1 for the right eye at +x)
  return {
    Idle: { center: (u) => [x0, -0.046 + 0.092 * u], half: 0.035 },
    Alert: { center: (u) => [x0, -0.056 + 0.112 * u], half: 0.04 },
    Attack: { center: (u) => [x0 + inner * (0.042 - 0.084 * u), -0.014 + 0.03 * u], half: 0.015 },
    Hit: {
      center: (u) => {
        const a = u < 0.5 ? u * 2 : (1 - u) * 2; // 0 at the ends, 1 at the corner
        return [x0 - inner * 0.028 + inner * 0.056 * a, 0.032 - 0.064 * u];
      },
      half: 0.011,
    },
    Victory: { center: (u) => [x0 + 0.046 * (2 * u - 1), -0.012 + 0.034 * Math.sin(Math.PI * u)], half: 0.012 },
  };
}
function eyeStrip(sh: EyeShape, nu: number, nv: number, eyesOrigin: V3): number[] {
  const pos: number[] = [];
  for (let j = 0; j <= nv; j++)
    for (let i = 0; i <= nu; i++) {
      const u = i / nu;
      const v = (j / nv) * 2 - 1;
      const [cx, cy] = sh.center(u);
      const [ax, ay] = sh.center(Math.max(0, u - 0.01));
      const [bx, by] = sh.center(Math.min(1, u + 0.01));
      let tx = bx - ax;
      let ty = by - ay;
      const tl = Math.hypot(tx, ty) || 1;
      tx /= tl;
      ty /= tl;
      const w = sh.half * Math.pow(Math.sin(Math.PI * u), 0.55);
      const x = cx + -ty * w * v;
      const y = cy + tx * w * v;
      const wx = eyesOrigin[0] + x;
      const wy = eyesOrigin[1] + y;
      const z = (visorZ(wx, wy) ?? eyesOrigin[2]) + 0.004;
      pos.push(x, y, z - eyesOrigin[2]);
    }
  return pos;
}
function buildEyes(q: number) {
  const nu = Math.max(8, Math.round(20 * q));
  const nv = 3;
  const origin = restWorld.get("Eyes")!;
  const sides: Array<[number, number]> = [
    [0.085, -1],
    [-0.085, 1],
  ];
  const shapeSets = sides.map(([x0, inner]) => eyeShapes(x0, inner));
  const strip = (name: keyof ReturnType<typeof eyeShapes>) => shapeSets.flatMap((s) => eyeStrip(s[name], nu, nv, origin));
  const base = strip("Idle");
  const idx: number[] = [];
  const row = nu + 1;
  const per = row * (nv + 1);
  for (let e = 0; e < 2; e++)
    for (let j = 0; j < nv; j++)
      for (let i = 0; i < nu; i++) {
        const a = e * per + j * row + i;
        // eyes face +Z (character space); fixed below via normals
        idx.push(a, a + 1, a + row, a + 1, a + row + 1, a + row);
      }
  const nrm: number[] = [];
  for (let i = 0; i < base.length; i += 3) nrm.push(0, 0, 1);
  const geo = fixWinding({ pos: base, nrm, idx });
  const targets = EXPRESSIONS.map((name) => {
    const p = strip(name);
    return p.map((v, i) => v - base[i]!);
  });
  return { geo, targets };
}

// ---------- glTF writer ----------
class GlbWriter {
  chunks: Buffer[] = [];
  byteLen = 0;
  bufferViews: object[] = [];
  accessors: object[] = [];
  view(data: Buffer, target?: number): number {
    const pad = (4 - (this.byteLen % 4)) % 4;
    if (pad) {
      this.chunks.push(Buffer.alloc(pad));
      this.byteLen += pad;
    }
    this.bufferViews.push({ buffer: 0, byteOffset: this.byteLen, byteLength: data.length, ...(target ? { target } : {}) });
    this.chunks.push(data);
    this.byteLen += data.length;
    return this.bufferViews.length - 1;
  }
  float(values: number[], type: "SCALAR" | "VEC3" | "VEC4" | "MAT4", target?: number, minmax = false): number {
    const comps = { SCALAR: 1, VEC3: 3, VEC4: 4, MAT4: 16 }[type];
    const b = Buffer.alloc(values.length * 4);
    values.forEach((v, i) => b.writeFloatLE(Math.fround(v), i * 4));
    const acc: Record<string, unknown> = { bufferView: this.view(b, target), componentType: 5126, count: values.length / comps, type };
    if (minmax) {
      const min = Array(comps).fill(Infinity);
      const max = Array(comps).fill(-Infinity);
      values.forEach((v, i) => {
        const k = i % comps;
        min[k] = Math.min(min[k], Math.fround(v));
        max[k] = Math.max(max[k], Math.fround(v));
      });
      Object.assign(acc, { min, max });
    }
    this.accessors.push(acc);
    return this.accessors.length - 1;
  }
  u8vec4(values: number[]): number {
    const b = Buffer.from(values);
    this.accessors.push({ bufferView: this.view(b, 34962), componentType: 5121, count: values.length / 4, type: "VEC4" });
    return this.accessors.length - 1;
  }
  indices(idx: number[], vertexCount: number): number {
    const big = vertexCount > 65535;
    const b = Buffer.alloc(idx.length * (big ? 4 : 2));
    idx.forEach((v, i) => (big ? b.writeUInt32LE(v, i * 4) : b.writeUInt16LE(v, i * 2)));
    this.accessors.push({ bufferView: this.view(b, 34963), componentType: big ? 5125 : 5123, count: idx.length, type: "SCALAR" });
    return this.accessors.length - 1;
  }
  bin(): Buffer {
    return Buffer.concat(this.chunks);
  }
}

function glb(json: object, binary: Buffer): Buffer {
  let j = Buffer.from(JSON.stringify(json), "utf8");
  j = Buffer.concat([j, Buffer.alloc((4 - (j.length % 4)) % 4, 0x20)]);
  const b = Buffer.concat([binary, Buffer.alloc((4 - (binary.length % 4)) % 4)]);
  const header = Buffer.alloc(12);
  header.writeUInt32LE(0x46546c67, 0);
  header.writeUInt32LE(2, 4);
  header.writeUInt32LE(12 + 8 + j.length + 8 + b.length, 8);
  const jh = Buffer.alloc(8);
  jh.writeUInt32LE(j.length, 0);
  jh.writeUInt32LE(0x4e4f534a, 4);
  const bh = Buffer.alloc(8);
  bh.writeUInt32LE(b.length, 0);
  bh.writeUInt32LE(0x004e4942, 4);
  return Buffer.concat([header, jh, j, bh, b]);
}

const toGltf = (p: V3): V3 => [-p[0], p[1], p[2]];

export function buildFinal(q: number, assetId: string, lod: number): { file: Buffer; stats: Record<string, number> } {
  const w = new GlbWriter();
  const JOINTS: Joint[] = [...RIG.filter((n) => n.name !== "BLADE").map((n) => n.name as Joint), "RightBladeEnergy", "LeftBladeEnergy"];

  // nodes: 0..11 RIG (same order as the blockout), 12/13 blade energy joints, 14 body mesh, 15 eyes mesh
  const nodeIndex = new Map<string, number>(RIG.map((n, i) => [n.name, i] as const));
  nodeIndex.set("RightBladeEnergy", 12);
  nodeIndex.set("LeftBladeEnergy", 13);
  const nodes: Record<string, unknown>[] = RIG.map((n) => {
    const node: Record<string, unknown> = { name: n.name };
    const t = vecToGltf(n.t);
    if (t.some((v) => v !== 0)) node.translation = t;
    const children = RIG.filter((c) => c.parent === n.name).map((c) => nodeIndex.get(c.name)!);
    if (children.length) node.children = children;
    return node;
  });
  nodes.push({ name: "RightBladeEnergy", translation: vecToGltf(ENERGY_OFFSET) }, { name: "LeftBladeEnergy", translation: vecToGltf(ENERGY_OFFSET) });
  (nodes[nodeIndex.get("RightBlade")!]!.children = [12]);
  (nodes[nodeIndex.get("LeftBlade")!]!.children = [13]);
  nodes.push({ name: "BLADE_body", mesh: 0, skin: 0 });
  nodes.push({ name: "BLADE_eyes", mesh: 1 });
  (nodes[0]!.children as number[]).push(14);
  const eyesNode = nodes[nodeIndex.get("Eyes")!]!;
  eyesNode.children = [15];

  // body: one primitive per material, rigid skin
  const parts = design(q);
  let triangles = 0;
  let vertices = 0;
  const primitives = MAT_ORDER.flatMap((mat) => {
    const ps = parts.filter((p) => p.mat === mat);
    if (!ps.length) return [];
    const pos: number[] = [];
    const nrm: number[] = [];
    const idx: number[] = [];
    const joints: number[] = [];
    for (const p of ps) {
      const g = fixWinding(mirrorAll(p.geo));
      const base = pos.length / 3;
      pos.push(...g.pos);
      nrm.push(...g.nrm);
      for (const i of g.idx) idx.push(base + i);
      const ji = JOINTS.indexOf(p.joint);
      for (let i = 0; i < g.pos.length / 3; i++) joints.push(ji, 0, 0, 0);
    }
    triangles += idx.length / 3;
    vertices += pos.length / 3;
    const weights: number[] = [];
    for (let i = 0; i < pos.length / 3; i++) weights.push(1, 0, 0, 0);
    return [
      {
        attributes: { POSITION: w.float(pos, "VEC3", 34962, true), NORMAL: w.float(nrm, "VEC3", 34962), JOINTS_0: w.u8vec4(joints), WEIGHTS_0: w.float(weights, "VEC4", 34962) },
        indices: w.indices(idx, pos.length / 3),
        material: MAT_ORDER.indexOf(mat),
      },
    ];
  });
  // inverse bind matrices: joints only translate at rest (identity rest rotation, contract rule)
  const ibm: number[] = [];
  for (const j of JOINTS) {
    const t = toGltf(restWorld.get(j)!);
    ibm.push(1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -t[0], -t[1], -t[2], 1);
  }
  const skin = { name: "BLADE_rig", skeleton: 0, joints: JOINTS.map((j) => nodeIndex.get(j)!), inverseBindMatrices: w.float(ibm, "MAT4") };

  // eyes
  const eyes = buildEyes(q);
  const eg = mirrorAll(eyes.geo);
  const eyeFixed = fixWinding(eg);
  triangles += eyeFixed.idx.length / 3;
  vertices += eyeFixed.pos.length / 3;
  const eyePrim = {
    attributes: { POSITION: w.float(eyeFixed.pos, "VEC3", 34962, true), NORMAL: w.float(eyeFixed.nrm, "VEC3", 34962) },
    indices: w.indices(eyeFixed.idx, eyeFixed.pos.length / 3),
    material: MAT_ORDER.indexOf("energy"),
    targets: eyes.targets.map((d) => {
      const m: number[] = [];
      for (let i = 0; i < d.length; i += 3) m.push(-d[i]!, d[i + 1]!, d[i + 2]!);
      return { POSITION: w.float(m, "VEC3", 34962, true) };
    }),
  };

  // animations: 18 contract clips (identical keys to the blockout) + Victory + Defeat
  const animations = FINAL_CLIPS.map((clip) => {
    const tracks = bakeClip(clip);
    const samplers: object[] = [];
    const channels: object[] = [];
    const input = w.float(clip.keys.map((k) => k.t), "SCALAR", undefined, true);
    for (const part of ANIMATED_PARTS) {
      const tr = tracks.get(part);
      if (!tr) continue;
      const node = nodeIndex.get(part)!;
      samplers.push({ input, output: w.float(tr.rot.flatMap((qq) => quatToGltf(qq)), "VEC4"), interpolation: "LINEAR" });
      channels.push({ sampler: samplers.length - 1, target: { node, path: "rotation" } });
      if (part === "Hips") {
        samplers.push({ input, output: w.float(tr.pos.flatMap((p) => vecToGltf(p)), "VEC3"), interpolation: "LINEAR" });
        channels.push({ sampler: samplers.length - 1, target: { node, path: "translation" } });
      }
      if (part === "EnergyEffects") {
        samplers.push({ input, output: w.float(tr.scale.flatMap((s) => [s, s, s]), "VEC3"), interpolation: "LINEAR" });
        channels.push({ sampler: samplers.length - 1, target: { node, path: "scale" } });
      }
    }
    return { name: clip.name, samplers, channels };
  });

  const bin = w.bin();
  const json = {
    asset: {
      version: "2.0",
      generator: "living-core-web step2-blade tools/make-blade-final-glb.ts",
      copyright: "Generated from repository data. No third-party art.",
      extras: {
        assetId,
        assetStatus: "FINAL_CANDIDATE",
        finalArt: false,
        lod,
        contract: "blade-contract/1",
        note: "STEP 2.6 final-design candidate (procedural). Art review and Android performance measurement pending.",
      },
    },
    extensionsUsed: ["KHR_materials_clearcoat"],
    scene: 0,
    scenes: [{ name: assetId, nodes: [0] }],
    nodes,
    meshes: [
      { name: "BLADE_body", primitives },
      { name: "BLADE_eyes", primitives: [eyePrim], weights: EXPRESSIONS.map(() => 0), extras: { targetNames: [...EXPRESSIONS] } },
    ],
    skins: [skin],
    materials: MAT_ORDER.map((m) => MATERIALS[m]),
    animations,
    accessors: w.accessors,
    bufferViews: w.bufferViews,
    buffers: [{ byteLength: bin.length }],
  };
  const file = glb(json, bin);
  return { file, stats: { triangles, vertices, primitives: primitives.length + 1, bytes: file.length } };
}

function mirrorAll(g: Geo): Geo {
  // character space -> glTF space (mirror X); normals mirrored too.
  const out = empty();
  for (let i = 0; i < g.pos.length; i += 3) {
    out.pos.push(-g.pos[i]!, g.pos[i + 1]!, g.pos[i + 2]!);
    out.nrm.push(-g.nrm[i]!, g.nrm[i + 1]!, g.nrm[i + 2]!);
  }
  out.idx = g.idx.slice();
  return out;
}

// keep tree-shaken helpers referenced (merge / scaleGeo are part of the kit's public surface)
void merge;
void scaleGeo;

const isMain = process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isMain) {
  const here = dirname(fileURLToPath(import.meta.url));
  for (const [q, id, lod, name] of [
    [0.65, "BLADE_final_v1", 0, "BLADE_final_v1.glb"],
    [0.42, "BLADE_final_v1_lod1", 1, "BLADE_final_v1_lod1.glb"],
  ] as const) {
    const { file, stats } = buildFinal(q, id, lod);
    const out = resolve(here, "../public/assets/models", name);
    writeFileSync(out, file);
    console.log(`wrote ${name}`, JSON.stringify(stats));
  }
}
