/**
 * STEP 2.6 procedural mesh kit for the BLADE final-candidate model (character space: +Z forward, +X right,
 * +Y up, metres). Every builder returns positions with analytic (or numerically exact) outward normals;
 * triangle winding is fixed later against those normals, so builders do not need to care about winding.
 * Pure TypeScript, no third-party art or libraries.
 */
export type V3 = [number, number, number];

export interface Geo {
  pos: number[];
  nrm: number[];
  idx: number[];
}

export const empty = (): Geo => ({ pos: [], nrm: [], idx: [] });

export function merge(...gs: Geo[]): Geo {
  const out = empty();
  for (const g of gs) {
    const base = out.pos.length / 3;
    out.pos.push(...g.pos);
    out.nrm.push(...g.nrm);
    for (const i of g.idx) out.idx.push(base + i);
  }
  return out;
}

const norm = (v: V3): V3 => {
  const l = Math.hypot(v[0], v[1], v[2]) || 1;
  return [v[0] / l, v[1] / l, v[2] / l];
};
const sub = (a: V3, b: V3): V3 => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const add = (a: V3, b: V3): V3 => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
const scale = (a: V3, k: number): V3 => [a[0] * k, a[1] * k, a[2] * k];
const cross = (a: V3, b: V3): V3 => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const dot = (a: V3, b: V3) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];

/** Grid of (nu+1) x (nv+1) vertices from a parametric function; u wraps if `wrapU`. */
function grid(nu: number, nv: number, f: (u: number, v: number) => { p: V3; n: V3 }): Geo {
  const g = empty();
  for (let j = 0; j <= nv; j++)
    for (let i = 0; i <= nu; i++) {
      const { p, n } = f(i / nu, j / nv);
      g.pos.push(...p);
      g.nrm.push(...norm(n));
    }
  const row = nu + 1;
  for (let j = 0; j < nv; j++)
    for (let i = 0; i < nu; i++) {
      const a = j * row + i;
      const b = a + 1;
      const c = a + row;
      const d = c + 1;
      g.idx.push(a, c, b, b, c, d);
    }
  return dropDegenerate(g);
}

function dropDegenerate(g: Geo): Geo {
  const idx: number[] = [];
  const P = (i: number): V3 => [g.pos[i * 3]!, g.pos[i * 3 + 1]!, g.pos[i * 3 + 2]!];
  for (let t = 0; t < g.idx.length; t += 3) {
    const [a, b, c] = [g.idx[t]!, g.idx[t + 1]!, g.idx[t + 2]!];
    const cr = cross(sub(P(b), P(a)), sub(P(c), P(a)));
    if (Math.hypot(...cr) > 1e-12) idx.push(a, b, c);
  }
  return { ...g, idx };
}

const spow = (x: number, e: number) => Math.sign(x) * Math.pow(Math.abs(x), e);

/**
 * Superellipsoid centred at c with radii r. e1 shapes the vertical profile, e2 the horizontal one
 * (1 = ellipsoid, < 1 = boxier). Normal = gradient of the implicit function (numerical, exact enough).
 */
export function superEllipsoid(c: V3, r: V3, e1: number, e2: number, nu: number, nv: number): Geo {
  const F = (p: V3) => {
    const x = Math.abs(p[0] / r[0]);
    const y = Math.abs(p[1] / r[1]);
    const z = Math.abs(p[2] / r[2]);
    return Math.pow(Math.pow(x, 2 / e2) + Math.pow(z, 2 / e2), e2 / e1) + Math.pow(y, 2 / e1);
  };
  return grid(nu, nv, (u, v) => {
    const th = u * 2 * Math.PI;
    const ph = -Math.PI / 2 + v * Math.PI;
    const p: V3 = [r[0] * spow(Math.cos(ph), e1) * spow(Math.cos(th), e2), r[1] * spow(Math.sin(ph), e1), r[2] * spow(Math.cos(ph), e1) * spow(Math.sin(th), e2)];
    const h = 1e-4;
    let n: V3 = [F([p[0] + h, p[1], p[2]]) - F([p[0] - h, p[1], p[2]]), F([p[0], p[1] + h, p[2]]) - F([p[0], p[1] - h, p[2]]), F([p[0], p[1], p[2] + h]) - F([p[0], p[1], p[2] - h])];
    if (!Number.isFinite(n[0] + n[1] + n[2]) || Math.hypot(...n) < 1e-9) n = p;
    // Poles / flat regions: fall back to the radial direction blended in.
    if (Math.abs(Math.sin(ph)) > 0.999) n = [0, Math.sign(p[1]) || 1, 0];
    return { p: add(c, p), n };
  });
}

/**
 * Surface of revolution around the local Y axis. `profile` = [radius, y] from bottom to top (start and
 * end at radius 0 to close it). Normals from the profile tangent.
 */
export function lathe(profile: Array<[number, number]>, seg: number, rx = 1, rz = 1): Geo {
  const tang = profile.map((_, i) => {
    const a = profile[Math.max(0, i - 1)]!;
    const b = profile[Math.min(profile.length - 1, i + 1)]!;
    return [b[0] - a[0], b[1] - a[1]] as [number, number];
  });
  return grid(seg, profile.length - 1, (u, v) => {
    const k = Math.round(v * (profile.length - 1));
    const [r, y] = profile[k]!;
    const [dr, dy] = tang[k]!;
    const th = u * 2 * Math.PI;
    const c = Math.cos(th);
    const s = Math.sin(th);
    // outward normal in the (r, y) plane: (dy, -dr); scale x/z normal for an elliptic section.
    const nr = dy;
    const ny = -dr;
    return { p: [r * c * rx, y, r * s * rz], n: [(nr * c) / rx, ny, (nr * s) / rz] };
  });
}

/** Rounded capsule-like profile: cylinder of radius r from y0 to y1 with hemispherical ends. */
export function capsuleProfile(r0: number, r1: number, y0: number, y1: number, capSeg = 4): Array<[number, number]> {
  const out: Array<[number, number]> = [];
  for (let i = 0; i <= capSeg; i++) {
    const a = -Math.PI / 2 + (i / capSeg) * (Math.PI / 2);
    out.push([r0 * Math.cos(a), y0 + r0 * Math.sin(a)]);
  }
  for (let i = 0; i <= capSeg; i++) {
    const a = (i / capSeg) * (Math.PI / 2);
    out.push([r1 * Math.cos(a), y1 + r1 * Math.sin(a)]);
  }
  return out;
}

/** Torus in the local XZ plane (axis Y). */
export function torus(R: number, r: number, nu: number, nv: number, rz = 1): Geo {
  return grid(nu, nv, (u, v) => {
    const th = u * 2 * Math.PI;
    const ph = v * 2 * Math.PI;
    const ring: V3 = [Math.cos(th) * R, 0, Math.sin(th) * R * rz];
    const dir: V3 = norm([Math.cos(th) * Math.cos(ph), Math.sin(ph), Math.sin(th) * Math.cos(ph)]);
    return { p: add(ring, scale(dir, r)), n: dir };
  });
}

/** Tube along a polyline (closed ends with small caps omitted: tubes are embedded in other surfaces). */
export function tube(path: V3[], radius: number | ((t: number) => number), seg: number): Geo {
  const rad = typeof radius === "number" ? () => radius : radius;
  const n = path.length;
  const tangents = path.map((_, i) => norm(sub(path[Math.min(n - 1, i + 1)]!, path[Math.max(0, i - 1)]!)));
  // parallel-transport frames
  let ref: V3 = Math.abs(tangents[0]![1]) < 0.9 ? [0, 1, 0] : [1, 0, 0];
  const frames: Array<[V3, V3]> = [];
  for (const t of tangents) {
    const b = norm(cross(t, ref));
    const nn = norm(cross(b, t));
    frames.push([nn, b]);
    ref = nn;
  }
  return grid(seg, n - 1, (u, v) => {
    const k = Math.round(v * (n - 1));
    const [nn, b] = frames[k]!;
    const th = u * 2 * Math.PI;
    const dir = add(scale(nn, Math.cos(th)), scale(b, Math.sin(th)));
    return { p: add(path[k]!, scale(dir, rad(k / (n - 1)))), n: dir };
  });
}

/**
 * Energy blade along local -Y from y0 to y1 (y1 < y0): lens cross-section (width along Z, thickness along X),
 * tapering to a point. A flat-ish double-edged blade.
 */
export function bladeLoft(y0: number, y1: number, width: number, thick: number, rings: number, seg: number): Geo {
  return grid(seg, rings, (u, v) => {
    const y = y0 + (y1 - y0) * v;
    // taper: full width for 70% of the length, then a curved point
    const taper = v < 0.7 ? 1 - 0.15 * v : Math.max(0, (1 - v) / 0.3) * 0.9;
    const th = u * 2 * Math.PI;
    const w = (width / 2) * taper;
    const t = (thick / 2) * Math.max(taper, 0.25 * (1 - v));
    const z = w * spow(Math.cos(th), 0.6);
    const x = t * spow(Math.sin(th), 0.6);
    return { p: [x, y, z], n: [Math.sin(th) / Math.max(t, 1e-4), 0, Math.cos(th) / Math.max(w, 1e-4)] };
  });
}

/** Flat leaf (lens shape) in the local XY plane with a slight curl along Z; normals ±Z (double-sided by two layers). */
export function leaf(len: number, width: number, curl: number, nu: number): Geo {
  const layer = (side: 1 | -1) =>
    grid(nu, 4, (u, v) => {
      const y = u * len;
      const w = width * Math.sin(Math.PI * u) * (v - 0.5) * 2;
      const z = curl * u * u + side * 0.002;
      return { p: [w, y, z], n: [0, -curl * 2 * u * 0.2, side] };
    });
  return merge(layer(1), layer(-1));
}

// ---------- transforms ----------

export function rotate(g: Geo, euler: V3): Geo {
  const [ax, ay, az] = euler.map((d) => (d * Math.PI) / 180) as V3;
  const rx = (v: V3): V3 => [v[0], v[1] * Math.cos(ax) - v[2] * Math.sin(ax), v[1] * Math.sin(ax) + v[2] * Math.cos(ax)];
  const ry = (v: V3): V3 => [v[0] * Math.cos(ay) + v[2] * Math.sin(ay), v[1], -v[0] * Math.sin(ay) + v[2] * Math.cos(ay)];
  const rz = (v: V3): V3 => [v[0] * Math.cos(az) - v[1] * Math.sin(az), v[0] * Math.sin(az) + v[1] * Math.cos(az), v[2]];
  const f = (v: V3) => rz(ry(rx(v)));
  return mapGeo(g, f, f);
}

export function translate(g: Geo, t: V3): Geo {
  return mapGeo(g, (p) => add(p, t), (n) => n);
}

export function scaleGeo(g: Geo, s: V3): Geo {
  return mapGeo(g, (p) => [p[0] * s[0], p[1] * s[1], p[2] * s[2]], (n) => norm([n[0] / s[0], n[1] / s[1], n[2] / s[2]]));
}

export function mirrorX(g: Geo): Geo {
  return mapGeo(g, (p) => [-p[0], p[1], p[2]], (n) => [-n[0], n[1], n[2]]);
}

function mapGeo(g: Geo, fp: (p: V3) => V3, fn: (n: V3) => V3): Geo {
  const out = empty();
  for (let i = 0; i < g.pos.length; i += 3) {
    out.pos.push(...fp([g.pos[i]!, g.pos[i + 1]!, g.pos[i + 2]!]));
    out.nrm.push(...norm(fn([g.nrm[i]!, g.nrm[i + 1]!, g.nrm[i + 2]!])));
  }
  out.idx = g.idx.slice();
  return out;
}

/** Make every triangle front-facing (CCW) with respect to its vertex normals. */
export function fixWinding(g: Geo): Geo {
  const idx = g.idx.slice();
  const P = (i: number): V3 => [g.pos[i * 3]!, g.pos[i * 3 + 1]!, g.pos[i * 3 + 2]!];
  const N = (i: number): V3 => [g.nrm[i * 3]!, g.nrm[i * 3 + 1]!, g.nrm[i * 3 + 2]!];
  for (let t = 0; t < idx.length; t += 3) {
    const [a, b, c] = [idx[t]!, idx[t + 1]!, idx[t + 2]!];
    const fn = cross(sub(P(b), P(a)), sub(P(c), P(a)));
    const vn = add(add(N(a), N(b)), N(c));
    if (dot(fn, vn) < 0) {
      idx[t + 1] = c;
      idx[t + 2] = b;
    }
  }
  return { ...g, idx };
}

export function bounds(g: Geo): { min: V3; max: V3 } {
  const min: V3 = [Infinity, Infinity, Infinity];
  const max: V3 = [-Infinity, -Infinity, -Infinity];
  for (let i = 0; i < g.pos.length; i += 3)
    for (let k = 0; k < 3; k++) {
      min[k] = Math.min(min[k]!, g.pos[i + k]!);
      max[k] = Math.max(max[k]!, g.pos[i + k]!);
    }
  return { min, max };
}

export { norm, sub, add, scale, cross, dot };
