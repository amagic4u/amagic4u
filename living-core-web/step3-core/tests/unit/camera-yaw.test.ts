import { describe, expect, it, vi } from "vitest";
import { NullEngine } from "@babylonjs/core/Engines/nullEngine";
import { createSpikeScene, CAMERA_ALPHA, CAMERA_BETA } from "../../src/render/scene";

// Node has no canvas: DynamicTexture (grid texture in scene.ts) only needs a 2D context that accepts draw calls.
const ctx = new Proxy({}, { get: (_t, k) => (k === "measureText" ? () => ({ width: 0 }) : () => undefined), set: () => true });
vi.stubGlobal("OffscreenCanvas", class { width = 1; height = 1; getContext() { return ctx; } });

function setup() {
  const engine = new NullEngine();
  const s = createSpikeScene(engine as never, { shadowMapSize: 512, modelBaseUrl: "", modelEncoding: "glb" });
  return s;
}
const DT = 1 / 60;
type Pt = [number, number, number];

function run(path: Pt[], focus?: { x: number; z: number; spread: number } | null) {
  const s = setup();
  let maxA = 0;
  let maxB = 0;
  for (const [x, y, z] of path) {
    s.followTarget(x, y, z, DT, focus ?? null, 0);
    maxA = Math.max(maxA, Math.abs(s.camera.alpha - CAMERA_ALPHA));
    maxB = Math.max(maxB, Math.abs(s.camera.beta - CAMERA_BETA));
  }
  return { maxA, maxB, s };
}
const line = (n: number, f: (i: number) => Pt) => Array.from({ length: n }, (_, i) => f(i));

describe("camera yaw lock (STEP 3-A): alpha/beta never change from their initial values", () => {
  it("still", () => expect(run(line(120, () => [0, 0, 0])).maxA).toBe(0));
  it("straight line", () => {
    const r = run(line(300, (i) => [i * 0.05, 0, i * 0.02]));
    expect([r.maxA, r.maxB]).toEqual([0, 0]);
  });
  it("diagonal", () => {
    const r = run(line(300, (i) => [i * 0.05, 0, i * 0.05]));
    expect([r.maxA, r.maxB]).toEqual([0, 0]);
  });
  it("zigzag", () => {
    const r = run(line(600, (i) => [Math.sin(i / 20) * 8, 0, i * 0.03]));
    expect([r.maxA, r.maxB]).toEqual([0, 0]);
  });
  it("long distance", () => {
    const r = run(line(2400, (i) => [i * 0.05, 0, -i * 0.04]));
    expect([r.maxA, r.maxB]).toEqual([0, 0]);
  });
  it("jump and landing", () => {
    const r = run(line(240, (i) => [i * 0.03, Math.max(0, Math.sin(i / 20) * 3), 0]));
    expect([r.maxA, r.maxB]).toEqual([0, 0]);
  });
  it("enemy-focused framing", () => {
    const r = run(line(300, (i) => [i * 0.04, 0, 0]), { x: 10, z: 6, spread: 8 });
    expect([r.maxA, r.maxB]).toEqual([0, 0]);
  });
  it("camera still follows the player (translation happens)", () => {
    const r = run(line(300, () => [20, 0, -15]));
    expect(Math.hypot(r.s.camera.target.x - 20, r.s.camera.target.z + 15)).toBeLessThan(0.5);
  });
});
