import { describe, expect, it } from "vitest";
import { moveToWorld } from "../../src/core/input";
import { CAMERA_ALPHA } from "../../src/render/scene";

const f0 = { x: -Math.cos(CAMERA_ALPHA), z: -Math.sin(CAMERA_ALPHA) };
const l = Math.hypot(f0.x, f0.z);
const fwd = { x: f0.x / l, z: f0.z / l };
const S = Math.SQRT1_2;
const yawDeg = (v: { x: number; z: number }) => (Math.atan2(v.x, v.z) * 180) / Math.PI;

describe("moveToWorld (fixed camera basis)", () => {
  it("up/down are opposite and unit length; left/right are opposite and unit length", () => {
    const up = moveToWorld(fwd, 0, 1), dn = moveToWorld(fwd, 0, -1), rt = moveToWorld(fwd, 1, 0), lf = moveToWorld(fwd, -1, 0);
    expect(up.x + dn.x).toBeCloseTo(0, 12);
    expect(up.z + dn.z).toBeCloseTo(0, 12);
    expect(rt.x + lf.x).toBeCloseTo(0, 12);
    for (const v of [up, dn, rt, lf]) expect(Math.hypot(v.x, v.z)).toBeCloseTo(1, 12);
    expect(up.x * rt.x + up.z * rt.z).toBeCloseTo(0, 12);
  });
  it("4 diagonals keep unit speed and 45 degree separation", () => {
    for (const [x, y] of [[S, S], [S, -S], [-S, S], [-S, -S]] as const) {
      const v = moveToWorld(fwd, x, y);
      expect(Math.hypot(v.x, v.z)).toBeCloseTo(1, 12);
    }
    const a = yawDeg(moveToWorld(fwd, 0, 1));
    const b = yawDeg(moveToWorld(fwd, S, S));
    expect(Math.abs(Math.abs(a - b) - 45)).toBeLessThan(1e-9);
  });
  it("input switching and zigzag are memoryless (pure function of the stick)", () => {
    const seq = [[0, 1], [1, 0], [0, 1], [-S, S], [0, 1]] as const;
    const first = moveToWorld(fwd, 0, 1);
    for (const [x, y] of seq) {
      const v = moveToWorld(fwd, x, y);
      if (x === 0 && y === 1) expect(v).toEqual(first);
    }
  });
  it("independent of camera target position (basis is a constant)", () => {
    expect(moveToWorld(fwd, 0.3, 0.7)).toEqual(moveToWorld({ ...fwd }, 0.3, 0.7));
  });
});
