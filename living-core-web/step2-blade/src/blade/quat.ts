/**
 * Minimal quaternion math (x, y, z, w) for the clip authoring and the forward-kinematics sampler.
 * Euler convention matches Babylon.js Quaternion.RotationYawPitchRoll: q = qY * qX * qZ
 * (roll about Z applied first, then pitch about X, then yaw about Y).
 */

export type Quat = [number, number, number, number];
export type Vec3 = [number, number, number];

const D2R = Math.PI / 180;

export function quatFromEulerDeg(xDeg: number, yDeg: number, zDeg: number): Quat {
  const hx = (xDeg * D2R) / 2;
  const hy = (yDeg * D2R) / 2;
  const hz = (zDeg * D2R) / 2;
  const qx: Quat = [Math.sin(hx), 0, 0, Math.cos(hx)];
  const qy: Quat = [0, Math.sin(hy), 0, Math.cos(hy)];
  const qz: Quat = [0, 0, Math.sin(hz), Math.cos(hz)];
  return quatMul(quatMul(qy, qx), qz);
}

export function quatMul(a: Quat, b: Quat): Quat {
  const [ax, ay, az, aw] = a;
  const [bx, by, bz, bw] = b;
  return [
    aw * bx + ax * bw + ay * bz - az * by,
    aw * by - ax * bz + ay * bw + az * bx,
    aw * bz + ax * by - ay * bx + az * bw,
    aw * bw - ax * bx - ay * by - az * bz,
  ];
}

export function quatRotate(q: Quat, v: Vec3): Vec3 {
  const [qx, qy, qz, qw] = q;
  const [vx, vy, vz] = v;
  // t = 2 * cross(q.xyz, v); v' = v + w*t + cross(q.xyz, t)
  const tx = 2 * (qy * vz - qz * vy);
  const ty = 2 * (qz * vx - qx * vz);
  const tz = 2 * (qx * vy - qy * vx);
  return [vx + qw * tx + (qy * tz - qz * ty), vy + qw * ty + (qz * tx - qx * tz), vz + qw * tz + (qx * ty - qy * tx)];
}

export function quatSlerp(a: Quat, b: Quat, t: number): Quat {
  let [bx, by, bz, bw] = b;
  let dot = a[0] * bx + a[1] * by + a[2] * bz + a[3] * bw;
  if (dot < 0) {
    dot = -dot;
    bx = -bx;
    by = -by;
    bz = -bz;
    bw = -bw;
  }
  let k0: number;
  let k1: number;
  if (dot > 0.9999) {
    k0 = 1 - t;
    k1 = t;
  } else {
    const th = Math.acos(dot);
    const s = Math.sin(th);
    k0 = Math.sin((1 - t) * th) / s;
    k1 = Math.sin(t * th) / s;
  }
  const r: Quat = [a[0] * k0 + bx * k1, a[1] * k0 + by * k1, a[2] * k0 + bz * k1, a[3] * k0 + bw * k1];
  const n = Math.hypot(r[0], r[1], r[2], r[3]);
  return [r[0] / n, r[1] / n, r[2] / n, r[3] / n];
}

/** Keep consecutive keys in the same hemisphere so linear/slerp playback never takes the long way. */
export function quatAlign(prev: Quat, q: Quat): Quat {
  const dot = prev[0] * q[0] + prev[1] * q[1] + prev[2] * q[2] + prev[3] * q[3];
  return dot < 0 ? [-q[0], -q[1], -q[2], -q[3]] : q;
}

/** Character space (+X right, left-handed like Babylon) -> glTF space (right-handed): mirror X. */
export function quatToGltf(q: Quat): Quat {
  return [q[0], -q[1], -q[2], q[3]];
}

export function vecToGltf(v: Vec3): Vec3 {
  return [-v[0], v[1], v[2]];
}
