/**
 * In-browser storage verification. Runs against a dedicated throw-away database
 * (never the spike's own save DB, never any database of the existing project).
 */
import { sha256HexSync, sha256Hex } from "../core/sha256";
import { SaveStore, SAVE_SCHEMA_VERSION, buildRecord, deleteDb, prevSlotId, type SaveDataV2 } from "./saveStore";

export const SELFTEST_DB_NAME = "livingcore-web-step1-spike-selftest";

export interface CaseResult {
  name: string;
  pass: boolean;
  detail: string;
}

function sample(n: number): SaveDataV2 {
  return { player: { x: n, y: 1, z: -n, yaw: 0.5 }, stats: { jumps: n, landings: n }, playTimeSec: n * 10 };
}

export async function runStorageSelfTest(): Promise<CaseResult[]> {
  const results: CaseResult[] = [];
  const check = (name: string, pass: boolean, detail: string) => results.push({ name, pass, detail });

  try {
    await deleteDb(SELFTEST_DB_NAME);
  } catch (e) {
    check("reset selftest db", false, String(e));
    return results;
  }
  const store = await SaveStore.open(SELFTEST_DB_NAME);
  try {
    // 0. Checksum backend parity (Web Crypto vs fallback).
    const probe = "LIVING CORE 체크섬 probe ✓";
    const wc = await sha256Hex(probe);
    check("sha256 webcrypto == fallback", wc.hex === sha256HexSync(probe), `backend=${wc.backend} secureContext=${String(globalThis.isSecureContext)}`);

    // 1. Save + read.
    const s1 = await store.save("slot_1", sample(1));
    const l1 = await store.load("slot_1");
    check("save and read", s1.ok && l1.status === "ok" && l1.data.player.x === 1, `save=${JSON.stringify(s1)} load=${l1.status}`);

    // 2. Second save keeps last good copy as backup.
    const s2 = await store.save("slot_1", sample(2));
    const prev = await store.readRaw(prevSlotId("slot_1"));
    check("last good backup written", s2.ok && s2.backupWritten && !!prev && JSON.parse(prev.body).player.x === 1, `backupWritten=${s2.backupWritten} prevX=${prev ? JSON.parse(prev.body).player.x : "none"}`);

    // 3. Schema version stored.
    const raw = await store.readRaw("slot_1");
    check("schema version recorded", raw?.schemaVersion === SAVE_SCHEMA_VERSION, `schemaVersion=${raw?.schemaVersion}`);

    // 4. Atomicity: abort after all puts -> nothing changes (slot, backup).
    const beforeCur = await store.readRaw("slot_1");
    const beforePrev = await store.readRaw(prevSlotId("slot_1"));
    const s4 = await store.save("slot_1", sample(99), { retries: 0, faultAlways: "abort-after-write" });
    const afterCur = await store.readRaw("slot_1");
    const afterPrev = await store.readRaw(prevSlotId("slot_1"));
    check(
      "atomic: aborted transaction leaves slot and backup unchanged",
      !s4.ok && afterCur?.checksum === beforeCur?.checksum && afterPrev?.checksum === beforePrev?.checksum,
      `saveOk=${s4.ok} err=${s4.error ?? ""} curSame=${afterCur?.checksum === beforeCur?.checksum} prevSame=${afterPrev?.checksum === beforePrev?.checksum}`,
    );

    // 5. Write error mid-transaction (DataCloneError) -> rollback.
    const s5 = await store.save("slot_1", sample(98), { retries: 0, faultAlways: "throw-during-write" });
    const after5 = await store.readRaw("slot_1");
    check("atomic: write error rolls back", !s5.ok && after5?.checksum === beforeCur?.checksum, `saveOk=${s5.ok} err=${s5.error ?? ""}`);

    // 6. Failure recovery by retry.
    const s6 = await store.save("slot_1", sample(3), { retries: 1, faultOnce: "abort-after-write" });
    const l6 = await store.load("slot_1");
    check("save failure recovered by retry", s6.ok && s6.attempts === 2 && l6.status === "ok" && l6.data.player.x === 3, `attempts=${s6.attempts} loadX=${l6.status === "ok" ? l6.data.player.x : l6.status}`);

    // 7. Checksum detects corruption -> backup restored, bad record quarantined.
    const good = await store.readRaw("slot_1");
    if (good) await store.writeRaw({ ...good, body: good.body.replace('"x":3', '"x":4') });
    const qBefore = await store.quarantineCount();
    const l7 = await store.load("slot_1");
    const qAfter = await store.quarantineCount();
    const restored = await store.readRaw("slot_1");
    check(
      "checksum mismatch -> recover from last good backup",
      l7.status === "recovered" && l7.data.player.x === 2 && qAfter === qBefore + 1 && JSON.parse(restored?.body ?? "{}").player?.x === 2,
      `status=${l7.status} reason=${l7.status === "recovered" ? l7.reason : ""} quarantine=${qBefore}->${qAfter}`,
    );

    // 8. Migration v1 -> v2.
    const v1Body = JSON.stringify({ pos: [5, 6, 7], yaw: 1, jumps: 4 });
    const { record: v1 } = await buildRecord("slot_legacy", 1, v1Body);
    await store.writeRaw(v1);
    const l8 = await store.load("slot_legacy");
    check("schema migration v1 -> v2", l8.status === "ok" && l8.migratedFrom === 1 && l8.data.player.z === 7 && l8.data.stats.landings === 0, `status=${l8.status} migratedFrom=${l8.status === "ok" ? l8.migratedFrom : "-"}`);

    // 9. Future schema refused and preserved.
    const { record: v9 } = await buildRecord("slot_future", SAVE_SCHEMA_VERSION + 1, JSON.stringify({ any: 1 }));
    await store.writeRaw(v9);
    const l9 = await store.load("slot_future");
    const still9 = await store.readRaw("slot_future");
    check("future schema refused, record untouched", l9.status === "error" && still9?.checksum === v9.checksum, `status=${l9.status}`);

    // 10. Corrupt with no backup -> error, record kept.
    const { record: lone } = await buildRecord("slot_lone", SAVE_SCHEMA_VERSION, JSON.stringify(sample(7)));
    await store.writeRaw({ ...lone, checksum: "0".repeat(64) });
    const l10 = await store.load("slot_lone");
    const still10 = await store.readRaw("slot_lone");
    check("corrupt without backup -> error, record kept", l10.status === "error" && !!still10, `status=${l10.status}`);

    // 11. Malformed data with a VALID checksum (bug in a writer, not disk corruption): unparsable JSON.
    await store.save("slot_bad", sample(5));
    await store.save("slot_bad", sample(6));
    const { record: badJson } = await buildRecord("slot_bad", SAVE_SCHEMA_VERSION, '{"player":{"x":6,');
    await store.writeRaw(badJson);
    const l11 = await store.load("slot_bad");
    check("malformed JSON (valid checksum) -> recover from backup", l11.status === "recovered" && l11.reason === "parse" && l11.data.player.x === 5, `status=${l11.status} reason=${l11.status === "recovered" ? l11.reason : ""}`);

    // 12. Wrong field types with a valid checksum: shape validation rejects it.
    await store.save("slot_bad", sample(7));
    const { record: badShape } = await buildRecord("slot_bad", SAVE_SCHEMA_VERSION, JSON.stringify({ player: { x: "abc", y: 1, z: 0, yaw: 0 }, stats: { jumps: 1, landings: 1 }, playTimeSec: 1 }));
    await store.writeRaw(badShape);
    const l12 = await store.load("slot_bad");
    check("wrong field types (valid checksum) -> rejected, recover from backup", l12.status === "recovered" && l12.reason === "shape" && l12.data.player.x === 5, `status=${l12.status} reason=${l12.status === "recovered" ? l12.reason : ""}`);
  } catch (e) {
    check("unexpected exception", false, e instanceof Error ? `${e.name}: ${e.message}` : String(e));
  } finally {
    store.close();
    try {
      await deleteDb(SELFTEST_DB_NAME);
    } catch {
      /* best effort */
    }
  }
  return results;
}
