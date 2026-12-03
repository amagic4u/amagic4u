/**
 * Clip sampler + forward kinematics (pure). Mirrors glTF LINEAR playback:
 * slerp for rotations, lerp for translation/scale, keys aligned to one quaternion hemisphere.
 */
import { CLIPS, type Clip } from "./clips.ts";
import { BLADE_TIP, RIG, type PartName } from "./rig.ts";
import { quatAlign, quatFromEulerDeg, quatMul, quatRotate, quatSlerp, type Quat, type Vec3 } from "./quat.ts";

export interface PartTrack {
  times: number[];
  rot: Quat[];
  pos: Vec3[];
  scale: number[];
}

const restT = new Map(RIG.map((n) => [n.name, n.t] as const));

/** Resolve a clip into per-part key arrays (the exact values written to the GLB). */
export function bakeClip(clip: Clip): Map<PartName, PartTrack> {
  const out = new Map<PartName, PartTrack>();
  const parts = Object.keys(clip.keys[0]!.pose) as PartName[];
  for (const part of parts) {
    const tr: PartTrack = { times: [], rot: [], pos: [], scale: [] };
    let prev: Quat | null = null;
    for (const k of clip.keys) {
      const pp = k.pose[part] ?? {};
      const r = pp.r ?? [0, 0, 0];
      let q = quatFromEulerDeg(r[0], r[1], r[2]);
      if (prev) q = quatAlign(prev, q);
      prev = q;
      tr.times.push(k.t);
      tr.rot.push(q);
      tr.pos.push((pp.p ?? restT.get(part) ?? [0, 0, 0]) as Vec3);
      tr.scale.push(pp.s ?? 1);
    }
    out.set(part, tr);
  }
  return out;
}

const baked = new Map(CLIPS.map((c) => [c.name, bakeClip(c)] as const));

function seg(times: number[], t: number): [number, number] {
  if (t <= times[0]!) return [0, 0];
  const n = times.length - 1;
  if (t >= times[n]!) return [n, 0];
  let i = 0;
  while (i < n - 1 && t > times[i + 1]!) i++;
  const a = times[i]!;
  const b = times[i + 1]!;
  return [i, b > a ? (t - a) / (b - a) : 0];
}

export interface PartSample {
  rot: Quat;
  pos: Vec3;
  scale: number;
}

export function sampleClip(name: string, t: number): Map<PartName, PartSample> {
  const tracks = baked.get(name);
  if (!tracks) throw new Error(`unknown clip ${name}`);
  const out = new Map<PartName, PartSample>();
  for (const [part, tr] of tracks) {
    const [i, f] = seg(tr.times, t);
    const j = Math.min(i + 1, tr.times.length - 1);
    const pa = tr.pos[i]!;
    const pb = tr.pos[j]!;
    out.set(part, {
      rot: quatSlerp(tr.rot[i]!, tr.rot[j]!, f),
      pos: [pa[0] + (pb[0] - pa[0]) * f, pa[1] + (pb[1] - pa[1]) * f, pa[2] + (pb[2] - pa[2]) * f],
      scale: tr.scale[i]! + (tr.scale[j]! - tr.scale[i]!) * f,
    });
  }
  return out;
}

export interface WorldXform {
  rot: Quat;
  pos: Vec3;
}

/** World transforms (character space, root at origin facing +Z) of every rig node at clip time t. */
export function poseWorld(name: string, t: number): Map<PartName, WorldXform> {
  const local = sampleClip(name, t);
  const world = new Map<PartName, WorldXform>();
  for (const n of RIG) {
    const l = local.get(n.name);
    const lr: Quat = l?.rot ?? [0, 0, 0, 1];
    const lp: Vec3 = l?.pos ?? n.t;
    if (!n.parent) {
      world.set(n.name, { rot: lr, pos: lp });
      continue;
    }
    const p = world.get(n.parent)!;
    const off = quatRotate(p.rot, lp);
    world.set(n.name, { rot: quatMul(p.rot, lr), pos: [p.pos[0] + off[0], p.pos[1] + off[1], p.pos[2] + off[2]] });
  }
  return world;
}

export function bladeTips(name: string, t: number): { right: Vec3; left: Vec3 } {
  const w = poseWorld(name, t);
  const tip = (part: PartName): Vec3 => {
    const x = w.get(part)!;
    const o = quatRotate(x.rot, BLADE_TIP);
    return [x.pos[0] + o[0], x.pos[1] + o[1], x.pos[2] + o[2]];
  };
  return { right: tip("RightBlade"), left: tip("LeftBlade") };
}

/** Horizontal angle (deg) of a character-space point relative to facing (+ = right). */
export function yawOf(p: Vec3): number {
  return (Math.atan2(p[0], p[2]) * 180) / Math.PI;
}
