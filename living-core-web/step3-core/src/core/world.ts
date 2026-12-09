/**
 * Verification-only test terrain: analytic height field + axis-aligned box obstacles.
 * Shared by simulation (collision) and rendering (mesh generation) so both agree exactly.
 */

export const WORLD_HALF_SIZE = 40;

export function terrainHeight(x: number, z: number): number {
  return 1.2 * Math.sin(x * 0.15) * Math.cos(z * 0.12) + 0.6 * Math.sin(x * 0.31 + z * 0.27);
}

export interface Obstacle {
  id: string;
  minX: number;
  maxX: number;
  minZ: number;
  maxZ: number;
  /** Absolute Y of the top face. */
  topY: number;
  /** Absolute Y of the bottom face (below terrain, so no gaps). */
  bottomY: number;
}

function footprintHeightRange(minX: number, maxX: number, minZ: number, maxZ: number): [number, number] {
  let lo = Infinity;
  let hi = -Infinity;
  const n = 8;
  for (let i = 0; i <= n; i++) {
    for (let j = 0; j <= n; j++) {
      const h = terrainHeight(minX + ((maxX - minX) * i) / n, minZ + ((maxZ - minZ) * j) / n);
      if (h < lo) lo = h;
      if (h > hi) hi = h;
    }
  }
  return [lo, hi];
}

function makeObstacle(id: string, cx: number, cz: number, sx: number, sz: number, height: number): Obstacle {
  const minX = cx - sx / 2;
  const maxX = cx + sx / 2;
  const minZ = cz - sz / 2;
  const maxZ = cz + sz / 2;
  const [lo, hi] = footprintHeightRange(minX, maxX, minZ, maxZ);
  return { id, minX, maxX, minZ, maxZ, topY: hi + height, bottomY: lo - 1 };
}

/** Fixed layout. Mix of walls (tall) and platforms (low enough to jump onto). */
export const OBSTACLES: readonly Obstacle[] = [
  makeObstacle("wall_n", 0, 12, 14, 1.5, 3.0),
  makeObstacle("wall_e", 14, 0, 1.5, 12, 3.0),
  makeObstacle("pillar_1", -8, -6, 2, 2, 4.0),
  makeObstacle("pillar_2", 8, -10, 2, 2, 4.0),
  makeObstacle("platform_1", -6, 6, 4, 4, 1.0),
  makeObstacle("platform_2", -12, 0, 3, 3, 1.6),
  makeObstacle("step_low", 4, 4, 3, 3, 0.3),
  makeObstacle("crate_1", 20, 15, 2.5, 2.5, 1.2),
  makeObstacle("crate_2", -20, -15, 2.5, 2.5, 1.2),
  makeObstacle("block_far", -25, 20, 6, 3, 2.2),
];
