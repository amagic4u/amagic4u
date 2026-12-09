/**
 * Camera occlusion test (pure): which obstacles intersect the segment camera -> player.
 */
import type { Obstacle } from "../core/world";

/** Slab test: does segment a->b intersect the axis-aligned box? */
export function segmentHitsBox(
  ax: number, ay: number, az: number,
  bx: number, by: number, bz: number,
  min: [number, number, number], max: [number, number, number],
): boolean {
  let t0 = 0;
  let t1 = 1;
  const a = [ax, ay, az];
  const d = [bx - ax, by - ay, bz - az];
  for (let i = 0; i < 3; i++) {
    const di = d[i]!;
    const ai = a[i]!;
    if (Math.abs(di) < 1e-12) {
      if (ai < min[i]! || ai > max[i]!) return false;
      continue;
    }
    let ta = (min[i]! - ai) / di;
    let tb = (max[i]! - ai) / di;
    if (ta > tb) [ta, tb] = [tb, ta];
    t0 = Math.max(t0, ta);
    t1 = Math.min(t1, tb);
    if (t0 > t1) return false;
  }
  return true;
}

export function occluders(
  cam: { x: number; y: number; z: number },
  target: { x: number; y: number; z: number },
  obstacles: readonly Obstacle[],
): string[] {
  const out: string[] = [];
  for (const o of obstacles) {
    if (segmentHitsBox(cam.x, cam.y, cam.z, target.x, target.y, target.z, [o.minX, o.bottomY, o.minZ], [o.maxX, o.topY, o.maxZ])) out.push(o.id);
  }
  return out;
}
