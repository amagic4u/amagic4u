import { describe, expect, it } from "vitest";
import { createCharacter, stepCharacter, groundHeightAt, DEFAULT_CHARACTER_PARAMS as P } from "../../src/core/character";
import { OBSTACLES, terrainHeight, type Obstacle } from "../../src/core/world";

const idle = { moveX: 0, moveY: 0, jump: false, worldX: 0, worldZ: 0 };
const DT = 1 / 60;

function run(s: ReturnType<typeof createCharacter>, n: number, inp = idle) {
  for (let i = 0; i < n; i++) stepCharacter(s, inp, DT);
}

describe("character controller", () => {
  it("stands on terrain when idle", () => {
    const s = createCharacter(2, -3);
    run(s, 120);
    expect(s.grounded).toBe(true);
    expect(s.y).toBeCloseTo(terrainHeight(s.x, s.z), 5);
  });

  it("jumps, rises, falls under gravity and lands once", () => {
    const s = createCharacter(0, 0);
    run(s, 10);
    stepCharacter(s, { ...idle, jump: true }, DT);
    expect(s.jumps).toBe(1);
    expect(s.grounded).toBe(false);
    let peak = s.y;
    let landedAt = -1;
    for (let i = 0; i < 120; i++) {
      const r = stepCharacter(s, idle, DT);
      peak = Math.max(peak, s.y);
      if (r.landed) { landedAt = i; break; }
    }
    const apex = (P.jumpSpeed * P.jumpSpeed) / (2 * -P.gravity);
    expect(peak - terrainHeight(0, 0)).toBeGreaterThan(apex * 0.9);
    expect(landedAt).toBeGreaterThan(0);
    expect(s.landings).toBe(1);
    expect(s.grounded).toBe(true);
  });

  it("buffered jump pressed shortly before landing still triggers", () => {
    const s = createCharacter(0, 0);
    s.y += 0.2; s.grounded = false; s.vy = -5;
    stepCharacter(s, { ...idle, jump: true }, DT);
    run(s, 6);
    expect(s.jumps).toBe(1);
  });

  it("follows terrain while walking (grounded, no bouncing)", () => {
    const s = createCharacter(-30, -30);
    let airborneSteps = 0;
    for (let i = 0; i < 300; i++) {
      stepCharacter(s, { ...idle, worldX: 1, worldZ: 0 }, DT);
      if (!s.grounded) airborneSteps++;
      expect(s.y).toBeGreaterThanOrEqual(terrainHeight(s.x, s.z) - 1e-6);
    }
    expect(s.x).toBeGreaterThan(-30 + 6 * 4);
    expect(airborneSteps).toBe(0);
  });

  it("does not penetrate a tall wall when pushing into it", () => {
    const wall = OBSTACLES.find((o) => o.id === "wall_e")!;
    const s = createCharacter(wall.minX - 3, (wall.minZ + wall.maxZ) / 2);
    run(s, 240, { ...idle, worldX: 1, worldZ: 0 });
    expect(s.x).toBeLessThanOrEqual(wall.minX - P.radius + 1e-6);
    expect(s.x).toBeGreaterThan(wall.minX - P.radius - 0.05);
  });

  it("slides along a wall when moving diagonally", () => {
    const wall = OBSTACLES.find((o) => o.id === "wall_e")!;
    const s = createCharacter(wall.minX - 1, wall.minZ + 2);
    const z0 = s.z;
    run(s, 60, { ...idle, worldX: Math.SQRT1_2, worldZ: Math.SQRT1_2 });
    expect(s.x).toBeLessThanOrEqual(wall.minX - P.radius + 1e-6);
    expect(s.z - z0).toBeGreaterThan(2);
  });

  it("can jump onto a low platform and stands on its top", () => {
    const plat = OBSTACLES.find((o) => o.id === "platform_1")!;
    const cz = (plat.minZ + plat.maxZ) / 2;
    const s = createCharacter(plat.maxX + 1.0, cz);
    run(s, 5);
    stepCharacter(s, { ...idle, jump: true, worldX: -1 }, DT);
    run(s, 22, { ...idle, worldX: -1 }); // about 2 m of travel, stays within the 4 m platform
    run(s, 60);
    expect(s.x).toBeLessThan(plat.maxX);
    expect(s.x).toBeGreaterThan(plat.minX);
    expect(s.grounded).toBe(true);
    expect(s.y).toBeCloseTo(plat.topY, 4);
    expect(groundHeightAt(s.x, s.z, s.y, P)).toBeCloseTo(plat.topY, 4);
  });

  function stepAt(x0: number, z0: number, rise: number): Obstacle {
    const top = terrainHeight(x0, z0) + rise;
    return { id: "test_step", minX: x0, maxX: x0 + 1, minZ: z0 - 2, maxZ: z0 + 2, topY: top, bottomY: top - 3 };
  }

  it("steps up onto a 0.3 m rise without jumping", () => {
    const o = stepAt(-30, 30, 0.3);
    const s = createCharacter(-31.5, 30);
    let maxY = -Infinity;
    for (let i = 0; i < 25; i++) {
      stepCharacter(s, { ...idle, worldX: 1 }, DT, P, [o]);
      if (s.x > o.minX && s.x < o.maxX) maxY = Math.max(maxY, s.y);
    }
    expect(s.jumps).toBe(0);
    expect(maxY).toBeCloseTo(o.topY, 4);
  });

  it("is blocked by a 0.5 m rise without jumping", () => {
    const o = stepAt(-30, 30, 0.5);
    const s = createCharacter(-31.5, 30);
    for (let i = 0; i < 60; i++) stepCharacter(s, { ...idle, worldX: 1 }, DT, P, [o]);
    expect(s.x).toBeLessThanOrEqual(o.minX - P.radius + 1e-6);
  });

  it("turns toward movement direction with bounded rate", () => {
    const s = createCharacter(0, 0);
    stepCharacter(s, { ...idle, worldX: 1, worldZ: 0 }, DT);
    expect(Math.abs(s.yaw)).toBeLessThanOrEqual(P.turnRate * DT + 1e-9);
    run(s, 60, { ...idle, worldX: 1 });
    expect(s.yaw).toBeCloseTo(Math.PI / 2, 3);
  });

  it("is deterministic for identical input sequences", () => {
    const a = createCharacter(1, 1);
    const b = createCharacter(1, 1);
    for (let i = 0; i < 500; i++) {
      const inp = { ...idle, worldX: Math.sin(i * 0.05), worldZ: Math.cos(i * 0.03), jump: i % 97 === 0 };
      stepCharacter(a, inp, DT);
      stepCharacter(b, inp, DT);
    }
    expect(a).toEqual(b);
  });
});
