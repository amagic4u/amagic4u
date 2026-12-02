import { describe, expect, it } from "vitest";
import { buildRecord, verifyRecord, migrateToCurrent, SAVE_SCHEMA_VERSION } from "../../src/save/saveStore";

describe("save record verification (pure parts)", () => {
  it("valid v2 record verifies", async () => {
    const data = { player: { x: 1, y: 2, z: 3, yaw: 0 }, stats: { jumps: 1, landings: 1 }, playTimeSec: 5 };
    const { record } = await buildRecord("s", SAVE_SCHEMA_VERSION, JSON.stringify(data));
    const v = await verifyRecord(record);
    expect(v.valid).toBe(true);
  });
  it("tampered body fails checksum", async () => {
    const { record } = await buildRecord("s", SAVE_SCHEMA_VERSION, JSON.stringify({ a: 1 }));
    const v = await verifyRecord({ ...record, body: '{"a":2}' });
    expect(v).toEqual({ valid: false, reason: "checksum" });
  });
  it("tampered schemaVersion fails checksum (version is covered)", async () => {
    const { record } = await buildRecord("s", 1, JSON.stringify({ pos: [1, 2, 3], yaw: 0, jumps: 0 }));
    const v = await verifyRecord({ ...record, schemaVersion: 2 });
    expect(v.valid).toBe(false);
  });
  it("future schema is refused", async () => {
    const { record } = await buildRecord("s", SAVE_SCHEMA_VERSION + 1, "{}");
    expect(await verifyRecord(record)).toEqual({ valid: false, reason: "future-schema" });
  });
  it("migrates v1 -> v2 and rejects malformed v1", () => {
    expect(migrateToCurrent(1, { pos: [1, 2, 3], yaw: 0.5, jumps: 2 })).toEqual({ player: { x: 1, y: 2, z: 3, yaw: 0.5 }, stats: { jumps: 2, landings: 0 }, playTimeSec: 0 });
    expect(migrateToCurrent(1, { pos: [1, 2], yaw: 0, jumps: 0 })).toBeNull();
  });
});
