/**
 * Generates public/assets/models/BLADE_blockout_v0.glb from repository data only
 * (src/blade/rig.ts, src/blade/clips.ts, src/game/moves.ts). No external art is used.
 *
 * Run: node --experimental-strip-types tools/make-blade-glb.ts
 * Output is deterministic (same inputs -> byte-identical file).
 *
 * STATUS: TEMPORARY BLOCKOUT. Not the final BLADE art asset.
 */
import { writeFileSync, mkdirSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { ANIMATED_PARTS, ARM_LENGTH, BLADE_LENGTH, LEG_LENGTH, RIG, type PartName } from "../src/blade/rig.ts";
import { CLIPS } from "../src/blade/clips.ts";
import { bakeClip } from "../src/blade/fk.ts";
import { quatToGltf, vecToGltf, type Vec3 } from "../src/blade/quat.ts";

type Mat = "white" | "dark" | "cyan" | "leaf" | "visor";

interface Geo {
  pos: number[];
  nrm: number[];
  idx: number[];
}

// ---------- primitive builders (character space) ----------

function box(cx: number, cy: number, cz: number, sx: number, sy: number, sz: number): Geo {
  const g: Geo = { pos: [], nrm: [], idx: [] };
  const hx = sx / 2;
  const hy = sy / 2;
  const hz = sz / 2;
  const faces: [Vec3, Vec3, Vec3][] = [
    [[1, 0, 0], [0, 1, 0], [0, 0, 1]],
    [[-1, 0, 0], [0, 1, 0], [0, 0, -1]],
    [[0, 1, 0], [0, 0, 1], [1, 0, 0]],
    [[0, -1, 0], [0, 0, -1], [1, 0, 0]],
    [[0, 0, 1], [-1, 0, 0], [0, 1, 0]],
    [[0, 0, -1], [1, 0, 0], [0, 1, 0]],
  ];
  for (const [n, u, v] of faces) {
    const base = g.pos.length / 3;
    for (const [a, b] of [
      [-1, -1],
      [1, -1],
      [1, 1],
      [-1, 1],
    ] as const) {
      const p: Vec3 = [
        n[0] * hx + u[0] * a * hx + v[0] * b * hx,
        n[1] * hy + u[1] * a * hy + v[1] * b * hy,
        n[2] * hz + u[2] * a * hz + v[2] * b * hz,
      ];
      g.pos.push(cx + p[0], cy + p[1], cz + p[2]);
      g.nrm.push(...n);
    }
    // Counter-clockwise when viewed from outside in a left-handed (+X right) space is handled by mirror later.
    g.idx.push(base, base + 1, base + 2, base, base + 2, base + 3);
  }
  return fixWinding(g);
}

function ellipsoid(cx: number, cy: number, cz: number, rx: number, ry: number, rz: number, seg = 12, rings = 8): Geo {
  const g: Geo = { pos: [], nrm: [], idx: [] };
  for (let i = 0; i <= rings; i++) {
    const th = (Math.PI * i) / rings;
    for (let j = 0; j <= seg; j++) {
      const ph = (2 * Math.PI * j) / seg;
      const nx = Math.sin(th) * Math.cos(ph);
      const ny = Math.cos(th);
      const nz = Math.sin(th) * Math.sin(ph);
      g.pos.push(cx + rx * nx, cy + ry * ny, cz + rz * nz);
      const l = Math.hypot(nx / rx, ny / ry, nz / rz) || 1;
      g.nrm.push(nx / rx / l, ny / ry / l, nz / rz / l);
    }
  }
  for (let i = 0; i < rings; i++) {
    for (let j = 0; j < seg; j++) {
      const a = i * (seg + 1) + j;
      const b = a + seg + 1;
      g.idx.push(a, b, a + 1, b, b + 1, a + 1);
    }
  }
  return fixWinding(g);
}

/** Cylinder along -Y from y0 down to y1 (y1 < y0), with caps. Radii may differ (taper). */
function cylinder(x: number, y0: number, y1: number, z: number, r0: number, r1: number, seg = 10): Geo {
  const g: Geo = { pos: [], nrm: [], idx: [] };
  const h = y0 - y1;
  const slope = (r0 - r1) / h;
  for (let j = 0; j <= seg; j++) {
    const ph = (2 * Math.PI * j) / seg;
    const c = Math.cos(ph);
    const s = Math.sin(ph);
    const nl = Math.hypot(1, slope);
    g.pos.push(x + r0 * c, y0, z + r0 * s);
    g.nrm.push(c / nl, slope / nl, s / nl);
    g.pos.push(x + r1 * c, y1, z + r1 * s);
    g.nrm.push(c / nl, slope / nl, s / nl);
  }
  for (let j = 0; j < seg; j++) {
    const a = j * 2;
    g.idx.push(a, a + 2, a + 1, a + 1, a + 2, a + 3);
  }
  for (const [y, r, ny] of [
    [y0, r0, 1],
    [y1, r1, -1],
  ] as const) {
    const c0 = g.pos.length / 3;
    g.pos.push(x, y, z);
    g.nrm.push(0, ny, 0);
    for (let j = 0; j <= seg; j++) {
      const ph = (2 * Math.PI * j) / seg;
      g.pos.push(x + r * Math.cos(ph), y, z + r * Math.sin(ph));
      g.nrm.push(0, ny, 0);
    }
    for (let j = 0; j < seg; j++) {
      if (ny > 0) g.idx.push(c0, c0 + j + 2, c0 + j + 1);
      else g.idx.push(c0, c0 + j + 1, c0 + j + 2);
    }
  }
  return fixWinding(g);
}

/** Energy blade: flat tapered diamond along -Y from y0, length len (flat in the X-Y plane of the arm). */
function bladeShape(y0: number, len: number, w: number, th: number): Geo {
  const g: Geo = { pos: [], nrm: [], idx: [] };
  // Cross-section is a rhombus (edge on +-Z, flat sides +-X); tapers to a point.
  const ring = (y: number, k: number): Vec3[] => [
    [0, y, w * k],
    [th * k, y, 0],
    [0, y, -w * 0.35 * k],
    [-th * k, y, 0],
  ];
  const rings = [ring(y0, 0.6), ring(y0 - len * 0.15, 1), ring(y0 - len * 0.7, 0.75)];
  const tip: Vec3 = [0, y0 - len, w * 0.2];
  const add = (a: Vec3, b: Vec3, c: Vec3) => {
    const u: Vec3 = [b[0] - a[0], b[1] - a[1], b[2] - a[2]];
    const v: Vec3 = [c[0] - a[0], c[1] - a[1], c[2] - a[2]];
    let n: Vec3 = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]];
    const l = Math.hypot(...n) || 1;
    n = [n[0] / l, n[1] / l, n[2] / l];
    const base = g.pos.length / 3;
    g.pos.push(...a, ...b, ...c);
    g.nrm.push(...n, ...n, ...n);
    g.idx.push(base, base + 1, base + 2);
  };
  for (let r = 0; r < rings.length - 1; r++) {
    const A = rings[r]!;
    const B = rings[r + 1]!;
    for (let i = 0; i < 4; i++) {
      const j = (i + 1) % 4;
      add(A[i]!, A[j]!, B[j]!);
      add(A[i]!, B[j]!, B[i]!);
    }
  }
  const L = rings[rings.length - 1]!;
  for (let i = 0; i < 4; i++) add(L[i]!, L[(i + 1) % 4]!, tip);
  const T = rings[0]!;
  add(T[0]!, T[2]!, T[1]!);
  add(T[0]!, T[3]!, T[2]!);
  return fixWinding(g);
}

/** Make every triangle face along its averaged vertex normal (robust to builder orientation). */
function fixWinding(g: Geo): Geo {
  for (let i = 0; i < g.idx.length; i += 3) {
    const [a, b, c] = [g.idx[i]!, g.idx[i + 1]!, g.idx[i + 2]!];
    const P = (k: number): Vec3 => [g.pos[k * 3]!, g.pos[k * 3 + 1]!, g.pos[k * 3 + 2]!];
    const N = (k: number): Vec3 => [g.nrm[k * 3]!, g.nrm[k * 3 + 1]!, g.nrm[k * 3 + 2]!];
    const pa = P(a);
    const pb = P(b);
    const pc = P(c);
    const u: Vec3 = [pb[0] - pa[0], pb[1] - pa[1], pb[2] - pa[2]];
    const v: Vec3 = [pc[0] - pa[0], pc[1] - pa[1], pc[2] - pa[2]];
    const f: Vec3 = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]];
    const n = N(a).map((x, k) => x + N(b)[k]! + N(c)[k]!) as Vec3;
    // Right-handed CCW = front in glTF. Geometry is mirrored to glTF later (which flips winding),
    // so here we store clockwise-in-right-handed (i.e. f opposite to n).
    if (f[0] * n[0] + f[1] * n[1] + f[2] * n[2] > 0) {
      g.idx[i + 1] = c;
      g.idx[i + 2] = b;
    }
  }
  return g;
}

function merge(...gs: Geo[]): Geo {
  const out: Geo = { pos: [], nrm: [], idx: [] };
  for (const g of gs) {
    const base = out.pos.length / 3;
    out.pos.push(...g.pos);
    out.nrm.push(...g.nrm);
    out.idx.push(...g.idx.map((i) => i + base));
  }
  return out;
}

// ---------- part geometry (node-local, character space) ----------

const PARTS: Partial<Record<PartName, [Mat, Geo][]>> = {
  Hips: [["dark", box(0, 0, 0, 0.34, 0.14, 0.26)]],
  Torso: [
    ["white", merge(box(0, 0.2, 0, 0.48, 0.38, 0.32), box(0, 0.42, 0, 0.36, 0.08, 0.26))],
    ["dark", box(0, 0.03, 0, 0.42, 0.06, 0.3)],
  ],
  Head: [
    ["white", ellipsoid(0, 0.22, 0, 0.3, 0.26, 0.27, 16, 10)],
    ["visor", box(0, 0.22, 0.235, 0.42, 0.18, 0.05)],
    // Leaf-shaped sensor fins: nature motif of the world setting.
    ["leaf", merge(ellipsoid(0.2, 0.46, -0.02, 0.05, 0.13, 0.09, 8, 6), ellipsoid(-0.2, 0.46, -0.02, 0.05, 0.13, 0.09, 8, 6))],
  ],
  Eyes: [["cyan", merge(box(0.1, 0, 0, 0.08, 0.1, 0.03), box(-0.1, 0, 0, 0.08, 0.1, 0.03))]],
  EnergyEffects: [["cyan", ellipsoid(0, 0, 0, 0.075, 0.075, 0.04, 8, 6)]],
  RightArm: [
    ["dark", ellipsoid(0, 0, 0, 0.09, 0.09, 0.09, 8, 6)],
    ["white", cylinder(0, -0.04, -ARM_LENGTH + 0.04, 0, 0.075, 0.065)],
    ["cyan", cylinder(0, -ARM_LENGTH + 0.06, -ARM_LENGTH - 0.01, 0, 0.08, 0.08)],
  ],
  LeftArm: [
    ["dark", ellipsoid(0, 0, 0, 0.09, 0.09, 0.09, 8, 6)],
    ["white", cylinder(0, -0.04, -ARM_LENGTH + 0.04, 0, 0.075, 0.065)],
    ["cyan", cylinder(0, -ARM_LENGTH + 0.06, -ARM_LENGTH - 0.01, 0, 0.08, 0.08)],
  ],
  RightBlade: [
    ["dark", box(0, -0.03, 0, 0.06, 0.06, 0.1)],
    ["cyan", bladeShape(-0.05, BLADE_LENGTH - 0.05, 0.065, 0.018)],
  ],
  LeftBlade: [
    ["dark", box(0, -0.03, 0, 0.06, 0.06, 0.1)],
    ["cyan", bladeShape(-0.05, BLADE_LENGTH - 0.05, 0.065, 0.018)],
  ],
  RightLeg: [
    ["white", cylinder(0, -0.02, -LEG_LENGTH + 0.08, 0, 0.085, 0.07)],
    ["dark", box(0, -LEG_LENGTH + 0.04, 0.04, 0.14, 0.08, 0.22)],
  ],
  LeftLeg: [
    ["white", cylinder(0, -0.02, -LEG_LENGTH + 0.08, 0, 0.085, 0.07)],
    ["dark", box(0, -LEG_LENGTH + 0.04, 0.04, 0.14, 0.08, 0.22)],
  ],
};

const MATERIALS: Record<Mat, object> = {
  white: { name: "BLADE_White", pbrMetallicRoughness: { baseColorFactor: [0.93, 0.95, 0.97, 1], metallicFactor: 0.05, roughnessFactor: 0.42 } },
  dark: { name: "BLADE_Joint", pbrMetallicRoughness: { baseColorFactor: [0.16, 0.18, 0.22, 1], metallicFactor: 0.4, roughnessFactor: 0.5 } },
  visor: { name: "BLADE_Visor", pbrMetallicRoughness: { baseColorFactor: [0.05, 0.07, 0.1, 1], metallicFactor: 0.2, roughnessFactor: 0.15 } },
  cyan: {
    name: "BLADE_Energy",
    pbrMetallicRoughness: { baseColorFactor: [0.1, 0.8, 1, 1], metallicFactor: 0, roughnessFactor: 0.3 },
    emissiveFactor: [0, 0.85, 1],
  },
  leaf: { name: "BLADE_Leaf", pbrMetallicRoughness: { baseColorFactor: [0.36, 0.8, 0.56, 1], metallicFactor: 0, roughnessFactor: 0.6 } },
};
const MAT_ORDER: Mat[] = ["white", "dark", "visor", "cyan", "leaf"];

// ---------- glTF assembly ----------

const chunks: Buffer[] = [];
let byteLen = 0;
const bufferViews: object[] = [];
const accessors: object[] = [];

function pushView(data: Buffer, target?: number): number {
  const pad = (4 - (byteLen % 4)) % 4;
  if (pad) {
    chunks.push(Buffer.alloc(pad));
    byteLen += pad;
  }
  bufferViews.push({ buffer: 0, byteOffset: byteLen, byteLength: data.length, ...(target ? { target } : {}) });
  chunks.push(data);
  byteLen += data.length;
  return bufferViews.length - 1;
}

function f32(values: number[]): Buffer {
  const b = Buffer.alloc(values.length * 4);
  values.forEach((v, i) => b.writeFloatLE(Math.fround(v), i * 4));
  return b;
}

function accessor(values: number[], type: "SCALAR" | "VEC3" | "VEC4", target?: number, withMinMax = false): number {
  const comps = type === "SCALAR" ? 1 : type === "VEC3" ? 3 : 4;
  const view = pushView(f32(values), target);
  const acc: Record<string, unknown> = { bufferView: view, componentType: 5126, count: values.length / comps, type };
  if (withMinMax) {
    const min = Array(comps).fill(Infinity);
    const max = Array(comps).fill(-Infinity);
    for (let i = 0; i < values.length; i++) {
      const k = i % comps;
      const v = Math.fround(values[i]!);
      min[k] = Math.min(min[k], v);
      max[k] = Math.max(max[k], v);
    }
    acc.min = min;
    acc.max = max;
  }
  accessors.push(acc);
  return accessors.length - 1;
}

function indexAccessor(idx: number[]): number {
  const b = Buffer.alloc(idx.length * 2);
  idx.forEach((v, i) => b.writeUInt16LE(v, i * 2));
  const view = pushView(b, 34963);
  accessors.push({ bufferView: view, componentType: 5123, count: idx.length, type: "SCALAR" });
  return accessors.length - 1;
}

/** Character space -> glTF space (mirror X). Mirroring flips winding back to CCW-front. */
function toGltfGeo(g: Geo): Geo {
  const pos: number[] = [];
  const nrm: number[] = [];
  for (let i = 0; i < g.pos.length; i += 3) {
    pos.push(-g.pos[i]!, g.pos[i + 1]!, g.pos[i + 2]!);
    nrm.push(-g.nrm[i]!, g.nrm[i + 1]!, g.nrm[i + 2]!);
  }
  return { pos, nrm, idx: g.idx };
}

const nodeIndex = new Map<PartName, number>(RIG.map((n, i) => [n.name, i] as const));
const meshes: object[] = [];
let triangles = 0;
const nodes = RIG.map((n) => {
  const node: Record<string, unknown> = { name: n.name };
  const t = vecToGltf(n.t);
  if (t.some((v) => v !== 0)) node.translation = t;
  const children = RIG.filter((c) => c.parent === n.name).map((c) => nodeIndex.get(c.name)!);
  if (children.length) node.children = children;
  const parts = PARTS[n.name];
  if (parts) {
    const primitives = parts.map(([mat, geo]) => {
      const g = toGltfGeo(geo);
      triangles += g.idx.length / 3;
      return {
        attributes: { POSITION: accessor(g.pos, "VEC3", 34962, true), NORMAL: accessor(g.nrm, "VEC3", 34962) },
        indices: indexAccessor(g.idx),
        material: MAT_ORDER.indexOf(mat),
      };
    });
    meshes.push({ name: `${n.name}_mesh`, primitives });
    node.mesh = meshes.length - 1;
  }
  return node;
});

const animations = CLIPS.map((clip) => {
  const tracks = bakeClip(clip);
  const samplers: object[] = [];
  const channels: object[] = [];
  const times = clip.keys.map((k) => k.t);
  const input = accessor(times, "SCALAR", undefined, true);
  for (const part of ANIMATED_PARTS) {
    const tr = tracks.get(part);
    if (!tr) continue;
    const node = nodeIndex.get(part)!;
    samplers.push({ input, output: accessor(tr.rot.flatMap((q) => quatToGltf(q)), "VEC4"), interpolation: "LINEAR" });
    channels.push({ sampler: samplers.length - 1, target: { node, path: "rotation" } });
    if (part === "Hips") {
      samplers.push({ input, output: accessor(tr.pos.flatMap((p) => vecToGltf(p)), "VEC3"), interpolation: "LINEAR" });
      channels.push({ sampler: samplers.length - 1, target: { node, path: "translation" } });
    }
    if (part === "EnergyEffects") {
      samplers.push({ input, output: accessor(tr.scale.flatMap((s) => [s, s, s]), "VEC3"), interpolation: "LINEAR" });
      channels.push({ sampler: samplers.length - 1, target: { node, path: "scale" } });
    }
  }
  return { name: clip.name, samplers, channels };
});

const bin = Buffer.concat(chunks);
const gltf = {
  asset: {
    version: "2.0",
    generator: "living-core-web step2-blade tools/make-blade-glb.ts",
    copyright: "Generated from repository data. No third-party art.",
    extras: {
      assetId: "BLADE_blockout_v0",
      assetStatus: "TEMPORARY_BLOCKOUT",
      finalArt: false,
      note: "Verification blockout. Must be replaced by the final BLADE model before release.",
    },
  },
  scene: 0,
  scenes: [{ name: "BLADE_blockout_v0", nodes: [0] }],
  nodes,
  meshes,
  materials: MAT_ORDER.map((m) => MATERIALS[m]),
  animations,
  accessors,
  bufferViews,
  buffers: [{ byteLength: bin.length }],
};

function glb(json: object, binary: Buffer): Buffer {
  let j = Buffer.from(JSON.stringify(json), "utf8");
  const jp = (4 - (j.length % 4)) % 4;
  j = Buffer.concat([j, Buffer.alloc(jp, 0x20)]);
  const bp = (4 - (binary.length % 4)) % 4;
  const b = Buffer.concat([binary, Buffer.alloc(bp)]);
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

const here = dirname(fileURLToPath(import.meta.url));
const out = resolve(here, "../public/assets/models/BLADE_blockout_v0.glb");
mkdirSync(dirname(out), { recursive: true });
const file = glb(gltf, bin);
writeFileSync(out, file);
console.log(`wrote ${out} ${file.length} bytes, nodes=${nodes.length}, triangles=${triangles}, animations=${animations.length}`);
