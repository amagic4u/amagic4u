import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { CLIPS, CLIP_NAMES, clipByName } from "../../src/blade/clips";
import { bakeClip, bladeTips, yawOf } from "../../src/blade/fk";
import { quatToGltf } from "../../src/blade/quat";
import { MOVES, moveTotal, HEAVY, DASH, HURT, type MoveId } from "../../src/game/moves";

const GLB_URL = new URL("../../public/assets/models/BLADE_blockout_v0.glb", import.meta.url);

function readGlb(): { json: any; bin: Buffer } {
  const buf = readFileSync(GLB_URL);
  expect(buf.readUInt32LE(0)).toBe(0x46546c67);
  const jsonLen = buf.readUInt32LE(12);
  const json = JSON.parse(buf.subarray(20, 20 + jsonLen).toString("utf8"));
  const binStart = 20 + jsonLen + 8;
  return { json, bin: buf.subarray(binStart, binStart + buf.readUInt32LE(20 + jsonLen)) };
}

function readAccessor(g: { json: any; bin: Buffer }, i: number): number[] {
  const a = g.json.accessors[i];
  const v = g.json.bufferViews[a.bufferView];
  const comps = { SCALAR: 1, VEC3: 3, VEC4: 4 }[a.type as "SCALAR"]!;
  const out: number[] = [];
  for (let k = 0; k < a.count * comps; k++) out.push(g.bin.readFloatLE((v.byteOffset ?? 0) + k * 4));
  return out;
}

describe("BLADE GLB (temporary blockout)", () => {
  const g = readGlb();

  it("has the required part hierarchy", () => {
    const names = g.json.nodes.map((n: any) => n.name);
    for (const req of ["Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "LeftBlade", "RightBlade", "Eyes", "EnergyEffects"]) {
      expect(names).toContain(req);
    }
    const idx = (n: string) => names.indexOf(n);
    const parentOf = (n: string) => g.json.nodes.findIndex((p: any) => (p.children ?? []).includes(idx(n)));
    expect(parentOf("RightBlade")).toBe(idx("RightArm"));
    expect(parentOf("LeftBlade")).toBe(idx("LeftArm"));
    expect(parentOf("Eyes")).toBe(idx("Head"));
  });

  it("is marked as a temporary asset, not final art", () => {
    expect(g.json.asset.extras.assetStatus).toBe("TEMPORARY_BLOCKOUT");
    expect(g.json.asset.extras.finalArt).toBe(false);
  });

  it("contains every animation clip the simulation can request", () => {
    const anims = g.json.animations.map((a: any) => a.name);
    expect(anims).toEqual([...CLIP_NAMES]);
    const needed = [
      "Idle", "Walk", "Run", "Start", "Stop", "Turn", "Jump", "Fall", "Land", "Dash",
      "Attack1", "Attack2", "Attack3", "Attack4", "HeavyCharge", "HeavySlash", "StormBreaker", "Hurt",
    ];
    for (const n of needed) expect(anims).toContain(n);
    for (const m of Object.values(MOVES)) expect(anims).toContain(m.clip);
  });

  it("attack clip lengths equal the move frame data; other clips match their action timers", () => {
    for (const id of Object.keys(MOVES) as MoveId[]) expect(clipByName(MOVES[id].clip).duration).toBeCloseTo(moveTotal(id), 9);
    expect(clipByName("HeavyCharge").duration).toBeCloseTo(HEAVY.minCharge, 9);
    expect(clipByName("Dash").duration).toBeCloseTo(DASH.duration + DASH.recovery, 9);
    expect(clipByName("Hurt").duration).toBeCloseTo(HURT.duration, 9);
  });

  it("GLB key times include swing start and swing end of every hit window", () => {
    for (const id of ["L1", "L2", "L3", "L4", "HEAVY"] as MoveId[]) {
      const m = MOVES[id];
      const anim = g.json.animations.find((a: any) => a.name === m.clip);
      const times = readAccessor(g, anim.samplers[0].input);
      for (const w of m.windows) {
        expect(times.some((t) => Math.abs(t - w.start) < 1e-6)).toBe(true);
        expect(times.some((t) => Math.abs(t - w.end) < 1e-6)).toBe(true);
      }
    }
  });

  it("GLB rotation keys equal the baked clip data (mirrored to glTF space)", () => {
    for (const clip of CLIPS) {
      const baked = bakeClip(clip);
      const anim = g.json.animations.find((a: any) => a.name === clip.name);
      for (const ch of anim.channels) {
        if (ch.target.path !== "rotation") continue;
        const part = g.json.nodes[ch.target.node].name;
        const out = readAccessor(g, anim.samplers[ch.sampler].output);
        baked.get(part)!.rot.forEach((q, k) => {
          const e = quatToGltf(q);
          for (let c = 0; c < 4; c++) expect(out[k * 4 + c]).toBeCloseTo(e[c]!, 5);
        });
      }
    }
  });
});

describe("animation / hitbox synchronisation (forward kinematics of the exported rig)", () => {
  const sample = (id: MoveId, w = 0, n = 9) => {
    const m = MOVES[id];
    const win = m.windows[w]!;
    return Array.from({ length: n }, (_, i) => {
      const t = win.start + ((win.end - win.start) * i) / (n - 1);
      return { t, ...bladeTips(m.clip, t) };
    });
  };
  const inside = (id: MoveId, p: [number, number, number]) => {
    const s = MOVES[id].shape;
    const d = Math.hypot(p[0], p[2]);
    return d <= s.range && p[1] >= s.minY && p[1] <= s.maxY && (s.arcDeg >= 360 || Math.abs(yawOf(p)) <= s.arcDeg / 2);
  };

  it("L1 (left slash): right blade sweeps right -> left across the front inside the active window", () => {
    const s = sample("L1");
    for (const x of s) expect(inside("L1", x.right)).toBe(true);
    expect(yawOf(s[0]!.right)).toBeGreaterThan(60);
    expect(yawOf(s[s.length - 1]!.right)).toBeLessThan(-45);
  });

  it("L2 (right slash): left blade sweeps left -> right", () => {
    const s = sample("L2");
    for (const x of s) expect(inside("L2", x.left)).toBe(true);
    expect(yawOf(s[0]!.left)).toBeLessThan(-60);
    expect(yawOf(s[s.length - 1]!.left)).toBeGreaterThan(45);
  });

  it("L3 (cross): both blades converge and cross the centre line in the window", () => {
    const s = sample("L3");
    for (const x of s) {
      expect(inside("L3", x.right)).toBe(true);
      expect(inside("L3", x.left)).toBe(true);
    }
    expect(yawOf(s[0]!.right)).toBeGreaterThan(45);
    expect(yawOf(s[s.length - 1]!.right)).toBeLessThan(0);
    expect(yawOf(s[0]!.left)).toBeLessThan(-45);
    expect(yawOf(s[s.length - 1]!.left)).toBeGreaterThan(0);
  });

  it("L4 (spin): blades cover a full 360 degrees during the active window", () => {
    const s = sample("L4", 0, 33);
    const seen = new Set(s.map((x) => Math.floor((yawOf(x.right) + 180) / 30)));
    expect(seen.size).toBe(12);
    for (const x of s) expect(inside("L4", x.right)).toBe(true);
  });

  it("HEAVY: blades come down in front during the active window", () => {
    const s = sample("HEAVY");
    for (const x of s) {
      expect(inside("HEAVY", x.right)).toBe(true);
      expect(inside("HEAVY", x.left)).toBe(true);
      expect(x.right[2]).toBeGreaterThan(0);
    }
    expect(s[0]!.right[1]).toBeGreaterThan(s[s.length - 1]!.right[1] + 1); // top -> bottom
  });

  it("STORM BREAKER: spinning during every one of its 5 hit windows", () => {
    MOVES.STORM.windows.forEach((_, w) => {
      const s = sample("STORM", w, 5);
      for (const x of s) expect(inside("STORM", x.right)).toBe(true);
      const turned = Math.abs(yawOf(s[s.length - 1]!.right) - yawOf(s[0]!.right));
      expect(Math.min(turned, 360 - turned)).toBeGreaterThan(60);
    });
  });

  it("startup is a wind-up: no attacking blade has crossed to the far side before the window", () => {
    expect(yawOf(bladeTips("Attack1", MOVES.L1.startup * 0.99).right)).toBeGreaterThan(30);
    expect(yawOf(bladeTips("Attack2", MOVES.L2.startup * 0.99).left)).toBeLessThan(-30);
  });
});
