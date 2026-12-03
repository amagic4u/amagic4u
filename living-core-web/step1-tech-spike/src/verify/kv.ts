/**
 * Tiny key-value store for verification state (manual checklist, re-entry probe, runs).
 * Separate database so it never touches the spike's save DB or any database of the existing project.
 */
export const VERIFY_DB_NAME = "livingcore-web-step1-spike-verify";
const STORE = "kv";

function open(): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    const req = indexedDB.open(VERIFY_DB_NAME, 1);
    req.onupgradeneeded = () => {
      if (!req.result.objectStoreNames.contains(STORE)) req.result.createObjectStore(STORE);
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error ?? new Error("verify kv open failed"));
    req.onblocked = () => reject(new Error("verify kv open blocked"));
  });
}

async function tx<T>(mode: IDBTransactionMode, fn: (s: IDBObjectStore) => IDBRequest<T>): Promise<T> {
  const db = await open();
  try {
    return await new Promise<T>((resolve, reject) => {
      const t = db.transaction(STORE, mode);
      const req = fn(t.objectStore(STORE));
      let value: T;
      req.onsuccess = () => {
        value = req.result;
      };
      t.oncomplete = () => resolve(value);
      t.onabort = () => reject(t.error ?? new Error("verify kv aborted"));
      t.onerror = () => reject(t.error ?? new Error("verify kv error"));
    });
  } finally {
    db.close();
  }
}

export const kvGet = <T>(key: string) => tx<T | undefined>("readonly", (s) => s.get(key) as IDBRequest<T | undefined>);
export const kvSet = (key: string, value: unknown) => tx("readwrite", (s) => s.put(value, key)).then(() => undefined);
export const kvDel = (key: string) => tx("readwrite", (s) => s.delete(key)).then(() => undefined);
