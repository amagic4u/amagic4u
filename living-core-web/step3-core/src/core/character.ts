/**
 * Kinematic character controller (engine independent).
 * Vertical: gravity, jump, coyote time, jump buffer, landing detection, ground snap.
 * Horizontal: acceleration toward input, circle-vs-AABB push-out against walls, world bounds.
 */
import type { InputSnapshot } from "./input";
import { OBSTACLES, WORLD_HALF_SIZE, terrainHeight, type Obstacle } from "./world";

/** Ground height field. Injectable so verification scenarios can use a flat test world. */
export type TerrainFn = (x: number, z: number) => number;

export interface CharacterParams {
  walkSpeed: number;
  accel: number;
  gravity: number;
  jumpSpeed: number;
  radius: number;
  /** Obstacles whose top is within this height above the feet are walkable (step up). */
  stepHeight: number;
  /** Distance below the feet that still counts as ground while walking (downhill snap). */
  groundSnap: number;
  coyoteTime: number;
  jumpBufferTime: number;
  turnRate: number;
}

export const DEFAULT_CHARACTER_PARAMS: CharacterParams = {
  walkSpeed: 6,
  accel: 40,
  gravity: -25,
  jumpSpeed: 9,
  radius: 0.45,
  stepHeight: 0.35,
  groundSnap: 0.3,
  coyoteTime: 0.1,
  jumpBufferTime: 0.12,
  turnRate: 14,
};

export interface CharacterState {
  x: number;
  y: number;
  z: number;
  vx: number;
  vy: number;
  vz: number;
  yaw: number;
  grounded: boolean;
  timeSinceGrounded: number;
  jumpBuffer: number;
  jumps: number;
  landings: number;
  respawns: number;
}

export function createCharacter(x = 0, z = 0, terrain: TerrainFn = terrainHeight): CharacterState {
  return {
    x,
    y: terrain(x, z),
    z,
    vx: 0,
    vy: 0,
    vz: 0,
    yaw: 0,
    grounded: true,
    timeSinceGrounded: 0,
    jumpBuffer: 0,
    jumps: 0,
    landings: 0,
    respawns: 0,
  };
}

/** Highest walkable support under (x,z) for feet at height y. */
export function groundHeightAt(
  x: number,
  z: number,
  y: number,
  params: CharacterParams,
  obstacles: readonly Obstacle[] = OBSTACLES,
  terrain: TerrainFn = terrainHeight,
): number {
  let g = terrain(x, z);
  const margin = params.radius * 0.5;
  for (const o of obstacles) {
    if (x >= o.minX - margin && x <= o.maxX + margin && z >= o.minZ - margin && z <= o.maxZ + margin) {
      if (y >= o.topY - params.stepHeight && o.topY > g) g = o.topY;
    }
  }
  return g;
}

function wrapAngle(a: number): number {
  while (a > Math.PI) a -= 2 * Math.PI;
  while (a < -Math.PI) a += 2 * Math.PI;
  return a;
}

/** Push the circle (x,z,r) out of every obstacle that is a wall relative to feet height y. */
export function resolveWalls(x: number, z: number, y: number, params: CharacterParams, obstacles: readonly Obstacle[] = OBSTACLES): [number, number, number] {
  let px = x;
  let pz = z;
  let hits = 0;
  const r = params.radius;
  for (let iter = 0; iter < 3; iter++) {
    let moved = false;
    for (const o of obstacles) {
      if (y >= o.topY - params.stepHeight) continue; // walkable from here, not a wall
      const cx = Math.max(o.minX, Math.min(px, o.maxX));
      const cz = Math.max(o.minZ, Math.min(pz, o.maxZ));
      const dx = px - cx;
      const dz = pz - cz;
      const d2 = dx * dx + dz * dz;
      if (d2 >= r * r) continue;
      hits++;
      moved = true;
      if (d2 > 1e-12) {
        const d = Math.sqrt(d2);
        px = cx + (dx / d) * r;
        pz = cz + (dz / d) * r;
      } else {
        // Center inside the box: exit through the nearest face.
        const dMinX = px - o.minX;
        const dMaxX = o.maxX - px;
        const dMinZ = pz - o.minZ;
        const dMaxZ = o.maxZ - pz;
        const m = Math.min(dMinX, dMaxX, dMinZ, dMaxZ);
        if (m === dMinX) px = o.minX - r;
        else if (m === dMaxX) px = o.maxX + r;
        else if (m === dMinZ) pz = o.minZ - r;
        else pz = o.maxZ + r;
      }
    }
    if (!moved) break;
  }
  return [px, pz, hits];
}

export interface StepResult {
  landed: boolean;
  jumped: boolean;
  wallHits: number;
}

/**
 * Optional per-step modifiers used by the STEP 2 action layer (attacks, dash).
 * All default to "no change", so STEP 1 behaviour (and its regression tests) is preserved exactly.
 */
export interface StepModifiers {
  /** Multiplies the target horizontal speed (attack movement lock). Default 1. */
  speedScale?: number;
  /** When set, horizontal velocity is forced to this world vector for the step (dash, lunge). */
  velocityOverride?: { x: number; z: number } | null;
  /** When true, input does not rotate the character (facing is driven by the action layer). */
  lockFacing?: boolean;
  /** When false, jump input is ignored this step (buffer still decays). Default true. */
  allowJump?: boolean;
  /** Multiplies gravity this step (0 during dash keeps height). Default 1. */
  gravityScale?: number;
}

/**
 * Advance one fixed step. moveX/moveZ are WORLD-space directions (caller rotates camera-relative input).
 */
export function stepCharacter(
  s: CharacterState,
  input: InputSnapshot & { worldX: number; worldZ: number },
  dt: number,
  params: CharacterParams = DEFAULT_CHARACTER_PARAMS,
  obstacles: readonly Obstacle[] = OBSTACLES,
  terrain: TerrainFn = terrainHeight,
  mods: StepModifiers = {},
): StepResult {
  const result: StepResult = { landed: false, jumped: false, wallHits: 0 };
  const speedScale = mods.speedScale ?? 1;
  const gravity = params.gravity * (mods.gravityScale ?? 1);

  // Horizontal velocity toward target with bounded acceleration.
  // Position uses the step-average velocity (trapezoid), which is exact for constant acceleration,
  // so distance travelled does not depend on the simulation rate (30Hz vs 60Hz).
  let vx0 = s.vx;
  let vz0 = s.vz;
  if (mods.velocityOverride) {
    // Forced velocity is constant over the step (dash / lunge): integrate it exactly, no ramp.
    s.vx = mods.velocityOverride.x;
    s.vz = mods.velocityOverride.z;
    vx0 = s.vx;
    vz0 = s.vz;
  } else {
    const tx = input.worldX * params.walkSpeed * speedScale;
    const tz = input.worldZ * params.walkSpeed * speedScale;
    const ax = tx - s.vx;
    const az = tz - s.vz;
    const aLen = Math.hypot(ax, az);
    const maxDv = params.accel * dt;
    if (aLen <= maxDv) {
      // Target speed is reached part-way through the step (at tau). Integrate the ramp and the
      // constant tail exactly so stop / start distances do not depend on the step size.
      const tau = params.accel > 0 ? aLen / params.accel : 0;
      if (dt > 0 && tau < dt) {
        vx0 = ((s.vx + tx) * 0.5 * tau + tx * (dt - tau)) * 2 / dt - tx;
        vz0 = ((s.vz + tz) * 0.5 * tau + tz * (dt - tau)) * 2 / dt - tz;
      }
      s.vx = tx;
      s.vz = tz;
    } else {
      s.vx += (ax / aLen) * maxDv;
      s.vz += (az / aLen) * maxDv;
    }
  }

  // Facing follows input direction.
  if (!mods.lockFacing && Math.hypot(input.worldX, input.worldZ) > 0.1) {
    const target = Math.atan2(input.worldX, input.worldZ);
    const diff = wrapAngle(target - s.yaw);
    const maxTurn = params.turnRate * dt;
    s.yaw = wrapAngle(s.yaw + Math.max(-maxTurn, Math.min(maxTurn, diff)));
  }

  // Jump (buffered + coyote time).
  if (input.jump) s.jumpBuffer = params.jumpBufferTime;
  else s.jumpBuffer = Math.max(0, s.jumpBuffer - dt);
  const canJump = s.grounded || s.timeSinceGrounded <= params.coyoteTime;
  if (s.jumpBuffer > 0 && canJump && s.vy <= 0 && mods.allowJump !== false) {
    s.vy = params.jumpSpeed;
    s.grounded = false;
    s.timeSinceGrounded = params.coyoteTime + 1; // consume coyote window
    s.jumpBuffer = 0;
    s.jumps++;
    result.jumped = true;
  }

  // Gravity: exact constant-acceleration kinematics (y += v*dt + g*dt^2/2), so jump apex,
  // air time and landing height are independent of the simulation rate.
  const vy0 = s.vy;
  s.vy += gravity * dt;

  // Horizontal integrate + wall resolve.
  let nx = s.x + 0.5 * (vx0 + s.vx) * dt;
  let nz = s.z + 0.5 * (vz0 + s.vz) * dt;
  const [rx, rz, hits] = resolveWalls(nx, nz, s.y, params, obstacles);
  if (hits > 0) {
    // Remove velocity into the wall (approximate: project onto displacement correction).
    const cx = rx - nx;
    const cz = rz - nz;
    const cl = Math.hypot(cx, cz);
    if (cl > 1e-9) {
      const nxn = cx / cl;
      const nzn = cz / cl;
      const vn = s.vx * nxn + s.vz * nzn;
      if (vn < 0) {
        s.vx -= vn * nxn;
        s.vz -= vn * nzn;
      }
    }
  }
  nx = Math.max(-WORLD_HALF_SIZE + params.radius, Math.min(WORLD_HALF_SIZE - params.radius, rx));
  nz = Math.max(-WORLD_HALF_SIZE + params.radius, Math.min(WORLD_HALF_SIZE - params.radius, rz));
  result.wallHits = hits;
  s.x = nx;
  s.z = nz;

  // Vertical integrate + ground.
  const wasGrounded = s.grounded;
  let ny = s.y + vy0 * dt + 0.5 * gravity * dt * dt;
  const ground = groundHeightAt(s.x, s.z, Math.max(s.y, ny), params, obstacles, terrain);
  if (ny <= ground) {
    ny = ground;
    if (!wasGrounded) {
      s.landings++;
      result.landed = true;
    }
    s.vy = 0;
    s.grounded = true;
  } else if (wasGrounded && s.vy <= 0 && ny - ground <= params.groundSnap) {
    ny = ground; // follow downhill slopes / step down without becoming airborne
    s.vy = 0;
    s.grounded = true;
  } else {
    s.grounded = false;
  }
  // I21: the wall pass above used the pre-step height. If this step moved the feet below an
  // obstacle's walkable threshold (descending past a top edge), resolve walls again at the new
  // height so the step never ends overlapping a wall.
  if (ny < s.y) {
    const [qx, qz, hits2] = resolveWalls(s.x, s.z, ny, params, obstacles);
    if (hits2 > 0) {
      s.x = qx;
      s.z = qz;
      result.wallHits += hits2;
    }
  }
  s.y = ny;
  s.timeSinceGrounded = s.grounded ? 0 : s.timeSinceGrounded + dt;

  if (s.y < -50) {
    const fresh = createCharacter(0, 0, terrain);
    Object.assign(s, { ...fresh, jumps: s.jumps, landings: s.landings, respawns: s.respawns + 1 });
  }
  return result;
}
