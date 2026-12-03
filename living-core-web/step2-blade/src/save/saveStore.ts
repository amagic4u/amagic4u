/**
 * IndexedDB save store for the STEP 1 spike.
 *
 * Isolation: uses its own database name. It never opens, reads or writes any other database or
 * localStorage key, so it cannot touch saves of the existing LIVING CORE version.
 *
 * Guarantees verified by the in-browser self test (src/save/selfTest.ts):
 *  - checksum (SHA-256) is computed BEFORE the write transaction starts
 *    (awaiting crypto inside a transaction would let IndexedDB auto-commit it);
 *  - new slot, last-good backup and meta are written in ONE readwrite transaction (all or nothing);
 *  - a corrupt slot is moved to quarantine (never deleted) and the backup is restored;
 *  - a record from a newer schema is refused and left untouched.
 */
import { sha256Hex, type Sha256Backend } from "../core/sha256";

export const SAVE_DB_NAME = "livingcore-web-step2-blade";
const DB_VERSION = 1;
export const SAVE_SCHEMA_VERSION = 2;

const STORE_SLOTS = "slots";
const STORE_META = "meta";
const STORE_QUARANTINE = "quarantine";

export interface SaveDataV2 {
  player: { x: number; y: number; z: number; yaw: number };
  stats: { jumps: number; landings: number };
  playTimeSec: number;
}

/** Legacy shape used only to verify the migration chain. */
export interface SaveDataV1 {
  pos: [number, number, number];
  yaw: number;
  jumps: number;
}

export interface SaveRecord {
  slotId: string;
  schemaVersion: number;
  savedAt: string;
  checksum: string;
  body: string;
}

export type SaveFault = "abort-after-write" | "throw-during-write";

export interface SaveOutcome {
  ok: boolean;
  attempts: number;
  checksumBackend: Sha256Backend;
  bytes: number;
  backupWritten: boolean;
  quarantined: boolean;
  error?: string;
}

export type LoadOutcome =
  | { status: "empty" }
  | { status: "ok"; source: "current"; data: SaveDataV2; migratedFrom?: number }
  | { status: "recovered"; source: "backup"; data: SaveDataV2; reason: string; migratedFrom?: number }
  | { status: "error"; reason: string };

export class SaveError extends Error {}

export function prevSlotId(slotId: string): string {
  return `${slotId}#prev`;
}

function checksumInput(schemaVersion: number, savedAt: string, body: string): string {
  return `${schemaVersion}\n${savedAt}\n${body}`;
}

export async function buildRecord(slotId: string, schemaVersion: number, body: string, savedAt = new Date().toISOString()): Promise<{ record: SaveRecord; backend: Sha256Backend }> {
  const { hex, backend } = await sha256Hex(checksumInput(schemaVersion, savedAt, body));
  return { record: { slotId, schemaVersion, savedAt, checksum: hex, body }, backend };
}

type Verify = { valid: true; data: SaveDataV2; migratedFrom?: number } | { valid: false; reason: "checksum" | "parse" | "future-schema" | "shape" };

function isFiniteNum(v: unknown): v is number {
  return typeof v === "number" && Number.isFinite(v);
}

export function migrateToCurrent(schemaVersion: number, parsed: unknown): SaveDataV2 | null {
  let v = schemaVersion;
  let data: unknown = parsed;
  if (v === 1) {
    const d = data as SaveDataV1;
    if (!Array.isArray(d?.pos) || d.pos.length !== 3 || !d.pos.every(isFiniteNum) || !isFiniteNum(d.yaw) || !isFiniteNum(d.jumps)) return null;
    data = { player: { x: d.pos[0], y: d.pos[1], z: d.pos[2], yaw: d.yaw }, stats: { jumps: d.jumps, landings: 0 }, playTimeSec: 0 } satisfies SaveDataV2;
    v = 2;
  }
  if (v !== SAVE_SCHEMA_VERSION) return null;
  const d = data as SaveDataV2;
  const p = d?.player;
  if (!p || ![p.x, p.y, p.z, p.yaw].every(isFiniteNum) || !d.stats || !isFiniteNum(d.stats.jumps) || !isFiniteNum(d.stats.landings) || !isFiniteNum(d.playTimeSec)) return null;
  return d;
}

export async function verifyRecord(r: SaveRecord): Promise<Verify> {
  if (!isFiniteNum(r.schemaVersion) || r.schemaVersion > SAVE_SCHEMA_VERSION) return { valid: false, reason: "future-schema" };
  const { hex } = await sha256Hex(checksumInput(r.schemaVersion, r.savedAt, r.body));
  if (hex !== r.checksum) return { valid: false, reason: "checksum" };
  let parsed: unknown;
  try {
    parsed = JSON.parse(r.body);
  } catch {
    return { valid: false, reason: "parse" };
  }
  const data = migrateToCurrent(r.schemaVersion, parsed);
  if (!data) return { valid: false, reason: "shape" };
  return r.schemaVersion < SAVE_SCHEMA_VERSION ? { valid: true, data, migratedFrom: r.schemaVersion } : { valid: true, data };
}

function openDb(name: string): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    let req: IDBOpenDBRequest;
    try {
      req = indexedDB.open(name, DB_VERSION);
    } catch (e) {
      reject(new SaveError(`indexedDB.open threw: ${String(e)}`));
      return;
    }
    req.onupgradeneeded = () => {
      const db = req.result;
      if (!db.objectStoreNames.contains(STORE_SLOTS)) db.createObjectStore(STORE_SLOTS, { keyPath: "slotId" });
      if (!db.objectStoreNames.contains(STORE_META)) db.createObjectStore(STORE_META, { keyPath: "key" });
      if (!db.objectStoreNames.contains(STORE_QUARANTINE)) db.createObjectStore(STORE_QUARANTINE, { autoIncrement: true });
    };
    req.onsuccess = () => {
      const db = req.result;
      db.onversionchange = () => db.close();
      resolve(db);
    };
    req.onerror = () => reject(new SaveError(`indexedDB.open failed: ${req.error?.name ?? "unknown"}`));
    req.onblocked = () => reject(new SaveError("indexedDB.open blocked by another connection"));
  });
}

export function deleteDb(name: string): Promise<void> {
  return new Promise((resolve, reject) => {
    const req = indexedDB.deleteDatabase(name);
    req.onsuccess = () => resolve();
    req.onerror = () => reject(new SaveError(`deleteDatabase failed: ${req.error?.name ?? "unknown"}`));
    req.onblocked = () => reject(new SaveError("deleteDatabase blocked"));
  });
}

function txDone(tx: IDBTransaction): Promise<void> {
  return new Promise((resolve, reject) => {
    tx.oncomplete = () => resolve();
    tx.onabort = () => reject(new SaveError(`transaction aborted: ${tx.error?.name ?? "AbortError"}`));
    tx.onerror = () => {
      /* onabort follows; keep the first error via tx.error */
    };
  });
}

function getRecord(store: IDBObjectStore, key: string): Promise<SaveRecord | undefined> {
  return new Promise((resolve, reject) => {
    const req = store.get(key);
    req.onsuccess = () => resolve(req.result as SaveRecord | undefined);
    req.onerror = () => reject(new SaveError(`get failed: ${req.error?.name ?? "unknown"}`));
  });
}

export class SaveStore {
  private constructor(private readonly db: IDBDatabase, readonly dbName: string) {}

  static async open(name: string = SAVE_DB_NAME): Promise<SaveStore> {
    if (typeof indexedDB === "undefined") throw new SaveError("IndexedDB is not available");
    return new SaveStore(await openDb(name), name);
  }

  close(): void {
    this.db.close();
  }

  async readRaw(slotId: string): Promise<SaveRecord | undefined> {
    const tx = this.db.transaction(STORE_SLOTS, "readonly");
    const done = txDone(tx);
    const r = await getRecord(tx.objectStore(STORE_SLOTS), slotId);
    await done;
    return r;
  }

  /** Test helper: write a record verbatim (used to inject corruption / legacy schema). */
  async writeRaw(record: SaveRecord): Promise<void> {
    const tx = this.db.transaction(STORE_SLOTS, "readwrite");
    const done = txDone(tx);
    tx.objectStore(STORE_SLOTS).put(record);
    await done;
  }

  async quarantineCount(): Promise<number> {
    const tx = this.db.transaction(STORE_QUARANTINE, "readonly");
    const done = txDone(tx);
    const n = await new Promise<number>((resolve, reject) => {
      const req = tx.objectStore(STORE_QUARANTINE).count();
      req.onsuccess = () => resolve(req.result);
      req.onerror = () => reject(new SaveError("count failed"));
    });
    await done;
    return n;
  }

  /** One save attempt. Throws SaveError on failure; previously stored data stays intact. */
  async saveOnce(slotId: string, data: SaveDataV2, fault?: SaveFault): Promise<Omit<SaveOutcome, "attempts">> {
    const body = JSON.stringify(data);
    // 1) Checksum BEFORE any transaction is opened.
    const { record, backend } = await buildRecord(slotId, SAVE_SCHEMA_VERSION, body);

    // 2) Verify the currently stored slot (async crypto) BEFORE the write transaction.
    const current = await this.readRaw(slotId);
    const currentVerified = current ? (await verifyRecord(current)).valid : false;

    // 3) Single atomic write transaction: no await on non-IDB promises inside.
    const tx = this.db.transaction([STORE_SLOTS, STORE_META, STORE_QUARANTINE], "readwrite");
    const done = txDone(tx);
    const slots = tx.objectStore(STORE_SLOTS);
    let backupWritten = false;
    let quarantined = false;

    const getReq = slots.get(slotId);
    getReq.onsuccess = () => {
      try {
        const live = getReq.result as SaveRecord | undefined;
        if (live && current && live.checksum === current.checksum) {
          if (currentVerified) {
            slots.put({ ...live, slotId: prevSlotId(slotId) });
            backupWritten = true;
          } else {
            tx.objectStore(STORE_QUARANTINE).add({ reason: "corrupt-on-save", at: record.savedAt, record: live });
            quarantined = true;
          }
        }
        // live changed since verification (concurrent writer): keep existing backup untouched.
        if (fault === "throw-during-write") {
          // A non-cloneable value makes put() throw DataCloneError synchronously.
          slots.put({ ...record, poison: () => 0 } as unknown as SaveRecord);
        }
        slots.put(record);
        tx.objectStore(STORE_META).put({ key: `lastGood:${slotId}`, slotId, checksum: record.checksum, savedAt: record.savedAt });
        if (fault === "abort-after-write") tx.abort();
      } catch (e) {
        try {
          tx.abort();
        } catch {
          /* already finished */
        }
      }
    };

    await done;
    return { ok: true, checksumBackend: backend, bytes: body.length, backupWritten, quarantined };
  }

  /** Save with bounded retry. faultOnce applies only to the first attempt. */
  async save(slotId: string, data: SaveDataV2, opts: { retries?: number; faultOnce?: SaveFault; faultAlways?: SaveFault } = {}): Promise<SaveOutcome> {
    const retries = Math.max(0, Math.min(3, opts.retries ?? 1));
    let lastErr = "";
    for (let attempt = 1; attempt <= retries + 1; attempt++) {
      const fault = opts.faultAlways ?? (attempt === 1 ? opts.faultOnce : undefined);
      try {
        const r = await this.saveOnce(slotId, data, fault);
        return { ...r, attempts: attempt };
      } catch (e) {
        lastErr = e instanceof Error ? e.message : String(e);
        if (attempt <= retries) await new Promise((res) => setTimeout(res, 50 * 2 ** (attempt - 1)));
      }
    }
    return { ok: false, attempts: retries + 1, checksumBackend: "webcrypto", bytes: 0, backupWritten: false, quarantined: false, error: lastErr };
  }

  async load(slotId: string): Promise<LoadOutcome> {
    const tx = this.db.transaction(STORE_SLOTS, "readonly");
    const done = txDone(tx);
    const store = tx.objectStore(STORE_SLOTS);
    const [cur, prev] = await Promise.all([getRecord(store, slotId), getRecord(store, prevSlotId(slotId))]);
    await done;

    if (!cur) return { status: "empty" };
    const v = await verifyRecord(cur);
    if (v.valid) return v.migratedFrom ? { status: "ok", source: "current", data: v.data, migratedFrom: v.migratedFrom } : { status: "ok", source: "current", data: v.data };
    if (v.reason === "future-schema") return { status: "error", reason: "future-schema: record left untouched" };

    if (prev) {
      const pv = await verifyRecord(prev);
      if (pv.valid) {
        // Recovery transaction: quarantine the bad record, restore backup into the main slot.
        const rtx = this.db.transaction([STORE_SLOTS, STORE_QUARANTINE], "readwrite");
        const rdone = rtx && txDone(rtx);
        rtx.objectStore(STORE_QUARANTINE).add({ reason: `load-${v.reason}`, at: new Date().toISOString(), record: cur });
        rtx.objectStore(STORE_SLOTS).put({ ...prev, slotId });
        await rdone;
        return pv.migratedFrom
          ? { status: "recovered", source: "backup", data: pv.data, reason: v.reason, migratedFrom: pv.migratedFrom }
          : { status: "recovered", source: "backup", data: pv.data, reason: v.reason };
      }
    }
    return { status: "error", reason: `${v.reason}: no valid backup (record kept for inspection)` };
  }
}

export async function requestPersistence(): Promise<{ persisted: boolean | "unsupported"; quota?: number; usage?: number }> {
  const sm = navigator.storage;
  if (!sm?.persist) return { persisted: "unsupported" };
  let persisted = false;
  try {
    persisted = (await sm.persisted()) || (await sm.persist());
  } catch {
    persisted = false;
  }
  try {
    const est = await sm.estimate();
    return { persisted, quota: est.quota, usage: est.usage };
  } catch {
    return { persisted };
  }
}
