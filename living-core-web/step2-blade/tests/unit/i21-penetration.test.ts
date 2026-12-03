import { describe, expect, it } from "vitest";
import { createCharacter, stepCharacter, DEFAULT_CHARACTER_PARAMS as P } from "../../src/core/character";
import { stepCharacter as stepCharacterStep1 } from "../../../step1-tech-spike/src/core/character";
import type { Obstacle } from "../../src/core/world";

// Box top at y=1.0. Character starts beside the +X face, slightly inside the radius,
// at a height that is "walkable" (>= top - stepHeight) and falling.
const flat = () => 0;
const BOX: Obstacle[] = [{ id: "box", minX: -2, maxX: 0, minZ: -2, maxZ: 2, topY: 1.0, bottomY: -1 }];

function penetration(x: number, z: number, y: number): number {
  let worst = 0;
  for (const o of BOX) {
    if (y >= o.topY - P.stepHeight) continue;
    const cx = Math.max(o.minX, Math.min(x, o.maxX));
    const cz = Math.max(o.minZ, Math.min(z, o.maxZ));
    worst = Math.max(worst, P.radius - Math.hypot(x - cx, z - cz));
  }
  return worst;
}

function run(step: typeof stepCharacter): number {
  const s = createCharacter(0.35, 0, flat);
  s.y = 0.7; // inside walkable band (top 1.0 - step 0.35 = 0.65), centre outside ground margin
  s.grounded = false;
  s.vy = -6;
  let worst = 0;
  for (let i = 0; i < 30; i++) {
    step(s, { moveX: 0, moveY: 0, jump: false, worldX: -1, worldZ: 0 }, 1 / 60, P, BOX, flat);
    worst = Math.max(worst, penetration(s.x, s.z, s.y));
  }
  return worst;
}

describe("I21 wall penetration while descending past a top edge", () => {
  it("STEP 1 controller reproduces a one-step overlap (documents the defect)", () => {
    expect(run(stepCharacterStep1 as typeof stepCharacter)).toBeGreaterThan(0.01);
  });
  it("STEP 2 controller never ends a step overlapping a wall", () => {
    expect(run(stepCharacter)).toBeLessThanOrEqual(1e-9);
  });
});
