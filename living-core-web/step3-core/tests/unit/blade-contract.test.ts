/**
 * STEP 2.5 — the BLADE model contract (src/blade/contract.ts) holds for the current blockout GLB, and the
 * validator rejects models that would break movement / attacks / hit boxes / trails when swapped in.
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { validateBladeGltf, CLIP_CONTRACT, MATERIAL_SLOTS, BUDGET } from "../../src/blade/contract";
import { CLIP_NAMES } from "../../src/blade/clips";
import { MOVES, moveTotal, type MoveId } from "../../src/game/moves";
import { BLADE_GLB } from "../../src/blade/asset";

const GLB_URL = new URL(`../../public/assets/models/${BLADE_GLB}`, import.meta.url);

function readJson(): any {
  const buf = readFileSync(GLB_URL);
  const len = buf.readUInt32LE(12);
  return JSON.parse(buf.subarray(20, 20 + len).toString("utf8"));
}
const clone = <T>(x: T): T => JSON.parse(JSON.stringify(x)) as T;

describe("BLADE model contract", () => {
  const json = readJson();

  it("current blockout satisfies the contract", () => {
    const r = validateBladeGltf(json);
    expect(r.violations).toEqual([]);
    expect(r.ok).toBe(true);
    expect(r.measured.assetStatus).toBe("TEMPORARY_BLOCKOUT");
    expect(r.measured.triangles).toBeLessThanOrEqual(BUDGET.maxTriangles);
  });

  it("contract clip list = simulation clip list; attack clips = move frame data", () => {
    expect(CLIP_CONTRACT.map((c) => c.name)).toEqual([...CLIP_NAMES]);
    for (const id of Object.keys(MOVES) as MoveId[]) {
      expect(CLIP_CONTRACT.find((c) => c.name === MOVES[id].clip)!.duration).toBeCloseTo(moveTotal(id), 9);
    }
    expect(Object.keys(MATERIAL_SLOTS)).toContain("BLADE_Energy");
  });

  const broken: Array<[string, (j: any) => void, RegExp]> = [
    ["renamed blade node", (j) => (j.nodes.find((n: any) => n.name === "RightBlade").name = "R_Sword"), /node missing: RightBlade/],
    ["blade re-parented to torso", (j) => {
      const names = j.nodes.map((n: any) => n.name);
      const rb = names.indexOf("RightBlade");
      j.nodes[names.indexOf("RightArm")].children = [];
      j.nodes[names.indexOf("Torso")].children.push(rb);
    }, /parent: RightBlade/],
    ["arm moved 5 cm (hit box / FK sync)", (j) => (j.nodes.find((n: any) => n.name === "RightArm").translation[0] -= 0.05), /rest: RightArm translation/],
    ["missing clip", (j) => (j.animations = j.animations.filter((a: any) => a.name !== "StormBreaker")), /clip missing: StormBreaker/],
    ["clip length changed", (j) => {
      const a = j.animations.find((x: any) => x.name === "Attack1");
      for (const s of a.samplers) j.accessors[s.input].max[0] += 0.1;
    }, /clip Attack1: duration/],
    ["energy material renamed", (j) => (j.materials.find((m: any) => m.name === "BLADE_Energy").name = "Glow"), /material slot missing: BLADE_Energy/],
    ["model scaled to centimetres", (j) => {
      for (const n of j.nodes) if (n.translation) n.translation = n.translation.map((x: number) => x * 100);
    }, /rest: Hips translation/],
    ["claims FINAL without finalArt", (j) => (j.asset.extras.assetStatus = "FINAL"), /finalArt must be true/],
    ["root carries a transform", (j) => (j.nodes[0].translation = [0, 0.1, 0]), /root: BLADE must have identity/],
  ];
  it.each(broken)("rejects: %s", (_n, mutate, re) => {
    const j = clone(json);
    mutate(j);
    const r = validateBladeGltf(j);
    expect(r.ok).toBe(false);
    expect(r.violations.join("\n")).toMatch(re);
  });

  it("rejects an over-budget texture", () => {
    const r = validateBladeGltf(json, { imageSizes: [[4096, 4096]] });
    expect(r.violations.join("\n")).toMatch(/texture 4096x4096/);
  });
});
