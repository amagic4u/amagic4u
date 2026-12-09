import { describe, expect, it } from "vitest";
import { occluders, segmentHitsBox } from "../../src/render/occlusion";
import type { Obstacle } from "../../src/core/world";

const wall: Obstacle = { id: "w", minX: -1, maxX: 1, minZ: 4, maxZ: 5, topY: 3, bottomY: -1 };

describe("camera occlusion", () => {
  it("segment through a wall is occluded, beside or above it is not", () => {
    expect(occluders({ x: 0, y: 2, z: 10 }, { x: 0, y: 1, z: 0 }, [wall])).toEqual(["w"]);
    expect(occluders({ x: 3, y: 2, z: 10 }, { x: 3, y: 1, z: 0 }, [wall])).toEqual([]);
    expect(occluders({ x: 0, y: 12, z: 10 }, { x: 0, y: 6, z: 0 }, [wall])).toEqual([]);
  });
  it("segment ending before the box does not hit it", () => {
    expect(segmentHitsBox(0, 1, 10, 0, 1, 6, [-1, -1, 4], [1, 3, 5])).toBe(false);
  });
});
