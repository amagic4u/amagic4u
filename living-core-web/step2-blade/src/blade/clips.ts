/**
 * BLADE animation clips (temporary blockout animation, authored as data).
 * Attack key times are taken from src/game/moves.ts, so swing start/end coincide with the hit window.
 * Exported into the GLB as glTF animations by tools/make-blade-glb.ts and sampled in tests by fk.ts.
 */
import { MOVES, HEAVY, DASH, HURT } from "../game/moves.ts";
import type { PartName } from "./rig.ts";

/** Euler degrees (x pitch, y yaw, z roll) in character space. */
export type Rot = [number, number, number];

export interface PartPose {
  r?: Rot;
  /** Translation override (Hips only). */
  p?: [number, number, number];
  /** Uniform scale (EnergyEffects only). */
  s?: number;
}

export type Pose = Partial<Record<PartName, PartPose>>;

export interface ClipKey {
  t: number;
  pose: Pose;
}

export interface Clip {
  name: string;
  duration: number;
  loop: boolean;
  keys: ClipKey[];
}

/** Ready stance: arms forward and slightly out, blades pointing forward. */
export const GUARD: Pose = {
  Hips: { r: [0, 0, 0], p: [0, 0.5, 0] },
  Torso: { r: [4, 0, 0] },
  Head: { r: [0, 0, 0] },
  RightArm: { r: [-40, 0, 14] },
  LeftArm: { r: [-40, 0, -14] },
  RightBlade: { r: [-60, 0, 0] },
  LeftBlade: { r: [-60, 0, 0] },
  RightLeg: { r: [0, 0, 3] },
  LeftLeg: { r: [0, 0, -3] },
  EnergyEffects: { s: 1 },
};

function pose(over: Pose): Pose {
  const out: Pose = {};
  for (const k of Object.keys(GUARD) as PartName[]) out[k] = { ...GUARD[k], ...over[k] };
  return out;
}

const key = (t: number, over: Pose = {}): ClipKey => ({ t: Math.round(t * 1e6) / 1e6, pose: pose(over) });

/** Arm horizontally extended toward yaw y (deg, + = character's right), blade straight. */
const reach = (y: number, x = -90): PartPose => ({ r: [x, y, 0] });
const straight: PartPose = { r: [0, 0, 0] };

function locomotion(): Clip[] {
  const walk = (ph: number): Pose => {
    const s = Math.sin(ph * 2 * Math.PI);
    return {
      Hips: { p: [0, 0.5 - 0.02 * Math.abs(Math.cos(ph * 2 * Math.PI)), 0] },
      RightLeg: { r: [25 * s, 0, 3] },
      LeftLeg: { r: [-25 * s, 0, -3] },
      RightArm: { r: [-40 - 12 * s, 0, 14] },
      LeftArm: { r: [-40 + 12 * s, 0, -14] },
    };
  };
  const run = (ph: number): Pose => {
    const s = Math.sin(ph * 2 * Math.PI);
    return {
      Hips: { p: [0, 0.48 - 0.04 * Math.abs(Math.cos(ph * 2 * Math.PI)), 0] },
      Torso: { r: [14, 0, 0] },
      RightLeg: { r: [45 * s, 0, 3] },
      LeftLeg: { r: [-45 * s, 0, -3] },
      RightArm: { r: [25 - 20 * s, 0, 20] },
      LeftArm: { r: [25 + 20 * s, 0, -20] },
      RightBlade: { r: [100, 0, 0] },
      LeftBlade: { r: [100, 0, 0] },
    };
  };
  const cycle = (name: string, dur: number, f: (ph: number) => Pose): Clip => ({
    name,
    duration: dur,
    loop: true,
    keys: [0, 0.25, 0.5, 0.75, 1].map((ph) => key(ph * dur, f(ph % 1))),
  });
  return [
    {
      name: "Idle",
      duration: 2,
      loop: true,
      keys: [
        key(0),
        key(1, { Hips: { p: [0, 0.48, 0] }, Torso: { r: [7, 0, 0] }, Head: { r: [-4, 0, 0] }, EnergyEffects: { s: 1.15 } }),
        key(2),
      ],
    },
    cycle("Walk", 1.0, walk),
    cycle("Run", 0.6, run),
    { name: "Start", duration: 0.15, loop: false, keys: [key(0), key(0.15, { ...run(0.25), Torso: { r: [22, 0, 0] } })] },
    {
      name: "Stop",
      duration: 0.2,
      loop: false,
      keys: [
        key(0, { Torso: { r: [-12, 0, 0] }, RightLeg: { r: [-30, 0, 3] }, LeftLeg: { r: [10, 0, -3] } }),
        key(0.2),
      ],
    },
    {
      name: "Turn",
      duration: 0.18,
      loop: false,
      keys: [key(0, { Torso: { r: [6, -35, 0] }, Head: { r: [0, 25, 0] } }), key(0.18)],
    },
    {
      name: "Jump",
      duration: 0.3,
      loop: false,
      keys: [
        key(0, { Hips: { p: [0, 0.44, 0] } }),
        key(0.3, {
          RightLeg: { r: [-50, 0, 6] },
          LeftLeg: { r: [-20, 0, -6] },
          RightArm: { r: [-130, 0, 25] },
          LeftArm: { r: [-130, 0, -25] },
        }),
      ],
    },
    {
      name: "Fall",
      duration: 0.6,
      loop: true,
      keys: [0, 0.3, 0.6].map((t, i) =>
        key(t, {
          RightArm: { r: [-60, 0, 55 + (i === 1 ? 8 : 0)] },
          LeftArm: { r: [-60, 0, -55 - (i === 1 ? 8 : 0)] },
          RightLeg: { r: [-15, 0, 6] },
          LeftLeg: { r: [10, 0, -6] },
        }),
      ),
    },
    {
      name: "Land",
      duration: 0.15,
      loop: false,
      keys: [key(0, { Hips: { p: [0, 0.4, 0] }, Torso: { r: [18, 0, 0] } }), key(0.15)],
    },
  ];
}

function actions(): Clip[] {
  const L1 = MOVES.L1;
  const L2 = MOVES.L2;
  const L3 = MOVES.L3;
  const L4 = MOVES.L4;
  const H = MOVES.HEAVY;
  const S = MOVES.STORM;
  const end = (m: { startup: number; active: number; recovery: number }) => m.startup + m.active + m.recovery;

  const spin = (t0: number, t1: number, turns: number, over: Pose): ClipKey[] => {
    const n = turns * 4;
    const ks: ClipKey[] = [];
    for (let i = 0; i <= n; i++) {
      ks.push(key(t0 + ((t1 - t0) * i) / n, { ...over, Hips: { r: [0, i * 90, 0], p: [0, 0.46, 0] } }));
    }
    return ks;
  };
  const armsOut: Pose = { RightArm: reach(90), LeftArm: reach(-90), RightBlade: straight, LeftBlade: straight };

  return [
    {
      name: L1.clip,
      duration: end(L1),
      loop: false,
      keys: [
        key(0),
        key(L1.startup, { Torso: { r: [4, 25, 0] }, RightArm: reach(55), RightBlade: straight }),
        key(L1.startup + L1.active, { Torso: { r: [4, -20, 0] }, RightArm: reach(-55), RightBlade: straight }),
        key(end(L1)),
      ],
    },
    {
      name: L2.clip,
      duration: end(L2),
      loop: false,
      keys: [
        key(0),
        key(L2.startup, { Torso: { r: [4, -25, 0] }, LeftArm: reach(-55), LeftBlade: straight }),
        key(L2.startup + L2.active, { Torso: { r: [4, 20, 0] }, LeftArm: reach(55), LeftBlade: straight }),
        key(end(L2)),
      ],
    },
    {
      name: L3.clip,
      duration: end(L3),
      loop: false,
      keys: [
        key(0),
        key(L3.startup, {
          Torso: { r: [-8, 0, 0] },
          RightArm: reach(60, -100),
          LeftArm: reach(-60, -100),
          RightBlade: straight,
          LeftBlade: straight,
        }),
        key(L3.startup + L3.active, {
          Torso: { r: [16, 0, 0] },
          RightArm: reach(-30, -80),
          LeftArm: reach(30, -80),
          RightBlade: straight,
          LeftBlade: straight,
        }),
        key(end(L3)),
      ],
    },
    {
      name: L4.clip,
      duration: end(L4),
      loop: false,
      keys: [
        key(0),
        key(L4.startup, { ...armsOut, Hips: { r: [0, 0, 0], p: [0, 0.46, 0] } }),
        ...spin(L4.startup, L4.startup + L4.active, 1, armsOut).slice(1),
        key(end(L4)),
      ],
    },
    {
      name: "HeavyCharge",
      duration: HEAVY.minCharge,
      loop: false,
      keys: [
        key(0),
        key(HEAVY.minCharge, {
          Torso: { r: [-15, 0, 0] },
          RightArm: { r: [-170, 12, 0] },
          LeftArm: { r: [-170, -12, 0] },
          RightBlade: straight,
          LeftBlade: straight,
          EnergyEffects: { s: 1.4 },
        }),
      ],
    },
    {
      name: H.clip,
      duration: end(H),
      loop: false,
      keys: [
        key(0, {
          Torso: { r: [-15, 0, 0] },
          RightArm: { r: [-170, 12, 0] },
          LeftArm: { r: [-170, -12, 0] },
          RightBlade: straight,
          LeftBlade: straight,
          EnergyEffects: { s: 1.4 },
        }),
        key(H.startup, {
          Torso: { r: [-6, 0, 0] },
          RightArm: { r: [-150, 8, 0] },
          LeftArm: { r: [-150, -8, 0] },
          RightBlade: straight,
          LeftBlade: straight,
          EnergyEffects: { s: 1.5 },
        }),
        key(H.startup + H.active, {
          Hips: { p: [0, 0.42, 0] },
          Torso: { r: [24, 0, 0] },
          RightArm: { r: [-68, 4, 0] },
          LeftArm: { r: [-68, -4, 0] },
          RightBlade: straight,
          LeftBlade: straight,
          EnergyEffects: { s: 1.2 },
        }),
        key(end(H)),
      ],
    },
    {
      name: S.clip,
      duration: end(S),
      loop: false,
      keys: [
        key(0),
        key(S.startup, { ...armsOut, Hips: { r: [0, 0, 0], p: [0, 0.46, 0] }, EnergyEffects: { s: 1.6 } }),
        ...spin(S.startup, S.startup + S.active, 3, { ...armsOut, EnergyEffects: { s: 1.6 } }).slice(1),
        key(end(S)),
      ],
    },
    {
      name: "Dash",
      duration: DASH.duration + DASH.recovery,
      loop: false,
      keys: [
        key(0, { Torso: { r: [30, 0, 0] }, RightArm: { r: [60, 0, 20] }, LeftArm: { r: [60, 0, -20] }, RightBlade: { r: [60, 0, 0] }, LeftBlade: { r: [60, 0, 0] } }),
        key(DASH.duration, { Torso: { r: [30, 0, 0] }, RightArm: { r: [60, 0, 20] }, LeftArm: { r: [60, 0, -20] }, RightBlade: { r: [60, 0, 0] }, LeftBlade: { r: [60, 0, 0] } }),
        key(DASH.duration + DASH.recovery),
      ],
    },
    {
      name: "Hurt",
      duration: HURT.duration,
      loop: false,
      keys: [
        key(0),
        key(0.08, { Torso: { r: [-25, 0, 0] }, Head: { r: [-20, 0, 0] }, RightArm: { r: [-20, 0, 45] }, LeftArm: { r: [-20, 0, -45] } }),
        key(HURT.duration),
      ],
    },
  ];
}

export const CLIPS: readonly Clip[] = [...locomotion(), ...actions()];

export const CLIP_NAMES: readonly string[] = CLIPS.map((c) => c.name);

export function clipByName(name: string): Clip {
  const c = CLIPS.find((x) => x.name === name);
  if (!c) throw new Error(`unknown clip ${name}`);
  return c;
}
