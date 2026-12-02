/**
 * Kinematic character controller (engine independent).
 * Vertical: gravity, jump, coyote time, jump buffer, landing detection, ground snap.
 * Horizontal: acceleration toward input, circle-vs-AABB push-out against walls, world bounds.
 */
import type { InputSnapshot } from "./input";
import { OBSTACLES, WORLD_HALF_SIZE, terrainHeight, type Obstacle } from "./world";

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

export function createCharacter(x = 0, z = 0): CharacterState {
  return {
    x,
    y: terrainHeight(x, z),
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
export function groundHeightAt(x: number, z: number, y: number, params: CharacterParams, obstacles: readonly Obstacle[] = OBSTACLES): number {
  let g = terrainHeight(x, z);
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
 * Advance one fixed step. moveX/moveZ are WORLD-space directions (caller rotates camera-relative input).
 */
export function stepCharacter(
  s: CharacterState,
  input: InputSnapshot & { worldX: number; worldZ: number },
  dt: number,
  params: CharacterParams = DEFAULT_CHARACTER_PARAMS,
  obstacles: readonly Obstacle[] = OBSTACLES,
): StepResult {
  const result: StepResult = { landed: false, jumped: false, wallHits: 0 };

  // Horizontal velocity toward target with bounded acceleration.
  const tx = input.worldX * params.walkSpeed;
  const tz = input.worldZ * params.walkSpeed;
  const ax = tx - s.vx;
  const az = tz - s.vz;
  const aLen = Math.hypot(ax, az);
  const maxDv = params.accel * dt;
  if (aLen <= maxDv) {
    s.vx = tx;
    s.vz = tz;
  } else {
    s.vx += (ax / aLen) * maxDv;
    s.vz += (az / aLen) * maxDv;
  }

  // Facing follows input direction.
  if (Math.hypot(input.worldX, input.worldZ) > 0.1) {
    const target = Math.atan2(input.worldX, input.worldZ);
    const diff = wrapAngle(target - s.yaw);
    const maxTurn = params.turnRate * dt;
    s.yaw = wrapAngle(s.yaw + Math.max(-maxTurn, Math.min(maxTurn, diff)));
  }

  // Jump (buffered + coyote time).
  if (input.jump) s.jumpBuffer = params.jumpBufferTime;
  else s.jumpBuffer = Math.max(0, s.jumpBuffer - dt);
  const canJump = s.grounded || s.timeSinceGrounded <= params.coyoteTime;
  if (s.jumpBuffer > 0 && canJump && s.vy <= 0) {
    s.vy = params.jumpSpeed;
    s.grounded = false;
    s.timeSinceGrounded = params.coyoteTime + 1; // consume coyote window
    s.jumpBuffer = 0;
    s.jumps++;
    result.jumped = true;
  }

  // Gravity.
  s.vy += params.gravity * dt;

  // Horizontal integrate + wall resolve.
  let nx = s.x + s.vx * dt;
  let nz = s.z + s.vz * dt;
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
  let ny = s.y + s.vy * dt;
  const ground = groundHeightAt(s.x, s.z, Math.max(s.y, ny), params, obstacles);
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
  s.y = ny;
  s.timeSinceGrounded = s.grounded ? 0 : s.timeSinceGrounded + dt;

  if (s.y < -50) {
    const fresh = createCharacter(0, 0);
    Object.assign(s, { ...fresh, jumps: s.jumps, landings: s.landings, respawns: s.respawns + 1 });
  }
  return result;
}
