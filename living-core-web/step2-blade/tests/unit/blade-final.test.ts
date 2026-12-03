/**
 * STEP 2.6 — final-design candidate model (BLADE_final_v1*.glb) and its presentation layer.
 *  - contract holds (skin-aware), status FINAL_CANDIDATE (not FINAL art)
 *  - files are reproducible from the generator
 *  - the 18 contract clips are byte-identical to the blockout's (hit box / FK sync unchanged)
 *  - rigid skin, energy-blade tip = BLADE_TIP, eye morph targets
 *  - presentation overrides never replace attack clips
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { validateBladeGltf } from "../../src/blade/contract";
import { CLIP_NAMES } from "../../src/blade/clips";
import { RIG, BLADE_TIP } from "../../src/blade/rig";
import { BLADE_GLB, BLADE_MODELS, resolveBladeModel } from "../../src/blade/asset";
import { buildFinal } from "../../tools/make-blade-final-glb";
import { createPresentation, PRESENTATION, type PresentationInput } from "../../src/render/bladePresentation";
import type { CombatEvent } from "../../src/game/combat";

const MODELS = new URL("../../public/assets/models/", import.meta.url);
function parse(file: string) {
  const buf = readFileSync(new URL(file, MODELS));
  const jl = buf.readUInt32LE(12);
  const json = JSON.parse(buf.subarray(20, 20 + jl).toString("utf8"));
  const bo = 20 + jl;
  const bin = new Uint8Array(buf.subarray(bo + 8, bo + 8 + buf.readUInt32LE(bo)));
  return { buf, json, bin };
}
function acc(g: { json: any; bin: Uint8Array }, i: number): Uint8Array {
  const a = g.json.accessors[i];
  const bv = g.json.bufferViews[a.bufferView];
  const size = { 5126: 4, 5125: 4, 5123: 2, 5121: 1 }[a.componentType as number]!;
  const comps = { SCALAR: 1, VEC3: 3, VEC4: 4, MAT4: 16 }[a.type as string]!;
  const off = (bv.byteOffset ?? 0) + (a.byteOffset ?? 0);
  return g.bin.subarray(off, off + a.count * comps * size);
}
const floats = (u: Uint8Array) => new Float32Array(u.slice().buffer);

const final = parse(BLADE_MODELS.final);
const lod1 = parse(BLADE_MODELS["final-lod1"]);
const blockout = parse(BLADE_GLB);

describe("BLADE final candidate model", () => {
  it("LOD0 and LOD1 satisfy the model contract (skin-aware height), status FINAL_CANDIDATE", () => {
    for (const g of [final, lod1]) {
      const r = validateBladeGltf(g.json, { bin: g.bin });
      expect(r.violations).toEqual([]);
      expect(r.measured.assetStatus).toBe("FINAL_CANDIDATE");
      expect(g.json.asset.extras.finalArt).toBe(false);
    }
    expect(lod1.json.asset.extras.lod).toBe(1);
  });

  it("files are reproducible from tools/make-blade-final-glb.ts", () => {
    expect(Buffer.compare(buildFinal(0.65, "BLADE_final_v1", 0).file, final.buf)).toBe(0);
    expect(Buffer.compare(buildFinal(0.42, "BLADE_final_v1_lod1", 1).file, lod1.buf)).toBe(0);
  });

  it("18 contract clips: keys and values byte-identical to the blockout", () => {
    const nodeName = (g: any, i: number) => g.json.nodes[i].name;
    for (const name of CLIP_NAMES) {
      const a = final.json.animations.find((x: any) => x.name === name);
      const b = blockout.json.animations.find((x: any) => x.name === name);
      const key = (g: any, an: any) =>
        an.channels
          .map((c: any) => {
            const s = an.samplers[c.sampler];
            return `${nodeName(g, c.target.node)}.${c.target.path}:${Buffer.from(acc(g, s.input)).toString("hex")}:${Buffer.from(acc(g, s.output)).toString("hex")}`;
          })
          .sort();
      expect(key(final, a)).toEqual(key(blockout, b));
    }
    expect(final.json.animations.map((x: any) => x.name)).toEqual([...CLIP_NAMES, "Victory", "Defeat"]);
  });

  it("rigid skin: one joint per vertex, weight 1; rig joints + 2 blade-energy joints", () => {
    const skin = final.json.skins[0];
    const names = skin.joints.map((j: number) => final.json.nodes[j].name);
    for (const n of RIG.filter((r) => r.name !== "BLADE")) expect(names).toContain(n.name);
    expect(names).toContain("RightBladeEnergy");
    expect(names).toContain("LeftBladeEnergy");
    for (const p of final.json.meshes[0].primitives) {
      const w = floats(acc(final, p.attributes.WEIGHTS_0));
      for (let i = 0; i < w.length; i += 4) expect([w[i], w[i + 1], w[i + 2], w[i + 3]]).toEqual([1, 0, 0, 0]);
    }
  });

  it("energy blade tip (rest) = blade node + BLADE_TIP, i.e. the trail / check reference point", () => {
    const skin = final.json.skins[0];
    const names: string[] = skin.joints.map((j: number) => final.json.nodes[j].name);
    const energyIdx = names.indexOf("RightBladeEnergy");
    const mat = final.json.materials.findIndex((m: any) => m.name === "BLADE_Energy");
    const prim = final.json.meshes[0].primitives.find((p: any) => p.material === mat);
    const pos = floats(acc(final, prim.attributes.POSITION));
    const jn = acc(final, prim.attributes.JOINTS_0);
    let minY = Infinity;
    for (let i = 0; i < pos.length / 3; i++) if (jn[i * 4] === energyIdx) minY = Math.min(minY, pos[i * 3 + 1]!);
    const bladeY = 0.5 + 0.06 + 0.33 - 0.36; // Hips + Torso + Arm + Blade rest (rig.ts)
    expect(Math.abs(minY - (bladeY + BLADE_TIP[1]))).toBeLessThan(0.005);
  });

  it("eye morph targets Alert / Attack / Hit / Victory with base vertex count", () => {
    const eyes = final.json.meshes.find((m: any) => m.name === "BLADE_eyes");
    expect(eyes.extras.targetNames).toEqual(["Alert", "Attack", "Hit", "Victory"]);
    const p = eyes.primitives[0];
    const n = final.json.accessors[p.attributes.POSITION].count;
    for (const t of p.targets) expect(final.json.accessors[t.POSITION].count).toBe(n);
  });

  it("validator: skinned mesh without binary -> violation; FINAL_CANDIDATE + finalArt true -> violation", () => {
    expect(validateBladeGltf(final.json).violations.some((v) => v.includes("needs the GLB binary"))).toBe(true);
    const j = JSON.parse(JSON.stringify(final.json));
    j.asset.extras.finalArt = true;
    expect(validateBladeGltf(j, { bin: final.bin }).violations.some((v) => v.includes("finalArt"))).toBe(true);
  });

  it("?model= resolves to known files, default final", () => {
    expect(resolveBladeModel(null)).toEqual({ id: "final", file: "BLADE_final_v1.glb" });
    expect(resolveBladeModel("blockout").file).toBe(BLADE_GLB);
    expect(resolveBladeModel("../../etc").id).toBe("final");
  });
});

describe("BLADE presentation (render-only)", () => {
  const ALL = [...CLIP_NAMES, "Victory", "Defeat"];
  const base = (o: Partial<PresentationInput> = {}): PresentationInput => ({ dt: 1 / 60, events: [], action: "none", speed: 0, grounded: true, nearestTarget: Infinity, simClip: "Idle", simT: 0, ...o });
  const kill: CombatEvent = { type: "kill", target: "d1", time: 0 };

  it("Victory after a kill only once idle; any attack cancels it and the attack clip plays", () => {
    const p = createPresentation(ALL);
    expect(p.update(base({ events: [kill], action: "light", simClip: "Attack1", simT: 0.1 })).clip).toBe("Attack1");
    expect(p.update(base()).clip).toBe("Victory");
    const o = p.update(base({ action: "light", simClip: "Attack1", simT: 0.05 }));
    expect(o.clip).toBe("Attack1");
    expect(o.override).toBeNull();
  });

  it("override never replaces an attack / dash / charge clip", () => {
    const p = createPresentation(ALL);
    p.update(base({ events: [kill, { type: "playerReset", time: 0 }] }));
    for (const [action, clip] of [["light", "Attack2"], ["heavy", "HeavySlash"], ["storm", "StormBreaker"], ["dash", "Dash"], ["heavyCharge", "HeavyCharge"]] as const) {
      for (let i = 0; i < 30; i++) expect(p.update(base({ action, simClip: clip, simT: i / 60 })).clip).toBe(clip);
    }
  });

  it("Defeat on playerReset, ends after its length + hold", () => {
    const p = createPresentation(ALL);
    expect(p.update(base({ events: [{ type: "playerReset", time: 0 }], action: "hurt", simClip: "Hurt" })).clip).toBe("Defeat");
    let t = 0;
    let last = "Defeat";
    while (t < PRESENTATION.defeatLen + PRESENTATION.defeatHold + 0.1) {
      last = p.update(base({ action: "hurt", simClip: "Hurt" })).clip;
      t += 1 / 60;
    }
    expect(last).toBe("Hurt");
  });

  it("blockout (no Victory/Defeat clips) is never overridden", () => {
    const p = createPresentation(CLIP_NAMES);
    expect(p.update(base({ events: [kill, { type: "playerReset", time: 0 }] })).clip).toBe("Idle");
    expect(p.update(base()).clip).toBe("Idle");
  });

  it("blades: drawn instantly at attack start, retracted after the calm time; expressions follow state", () => {
    const p = createPresentation(ALL);
    expect(p.update(base()).drawn).toBe(0);
    const a = p.update(base({ action: "light", simClip: "Attack1" }));
    expect(a.drawn).toBe(1);
    expect(a.expression).toBe("Attack");
    let o = a;
    for (let t = 0; t < PRESENTATION.sheatheAfter + PRESENTATION.combatMemory + 1; t += 1 / 60) o = p.update(base());
    expect(o.drawn).toBe(0);
    expect(o.expression).toBe("Idle");
    expect(p.update(base({ nearestTarget: 3 })).expression).toBe("Alert");
    expect(p.update(base({ action: "hurt", simClip: "Hurt" })).expression).toBe("Hit");
  });
});
