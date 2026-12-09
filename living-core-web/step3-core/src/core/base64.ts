/**
 * Base64 -> bytes without fetch(data:...).
 *
 * The Artifact sandbox CSP blocks fetch() of data: URLs (connect-src), so the
 * decode must happen in JS. Uses the native Uint8Array.fromBase64 when present
 * (Chromium 140+, Firefox 133+, Safari 18.2+), otherwise atob in fixed-size chunks
 * so no single intermediate string exceeds CHUNK characters.
 */
const CHUNK = 1 << 20; // 1M base64 chars (multiple of 4) per atob call

type FromBase64 = (s: string) => Uint8Array;

export function decodeBase64(input: string): Uint8Array {
  const b64 = input.replace(/\s+/g, "");
  if (b64.length % 4 !== 0) throw new Error(`invalid base64 length: ${b64.length}`);
  if (!/^[A-Za-z0-9+/]*={0,2}$/.test(b64)) throw new Error("invalid base64 characters");

  const native = (Uint8Array as unknown as { fromBase64?: FromBase64 }).fromBase64;
  if (typeof native === "function") return native(b64);

  const padding = b64.endsWith("==") ? 2 : b64.endsWith("=") ? 1 : 0;
  const out = new Uint8Array((b64.length / 4) * 3 - padding);
  let offset = 0;
  for (let i = 0; i < b64.length; i += CHUNK) {
    const bin = atob(b64.slice(i, i + CHUNK));
    for (let j = 0; j < bin.length; j++) out[offset + j] = bin.charCodeAt(j);
    offset += bin.length;
  }
  if (offset !== out.length) throw new Error(`base64 decode size mismatch: ${offset} != ${out.length}`);
  return out;
}

/** Forces the atob path (for tests). */
export function decodeBase64Fallback(input: string): Uint8Array {
  const native = (Uint8Array as unknown as { fromBase64?: FromBase64 }).fromBase64;
  try {
    (Uint8Array as unknown as { fromBase64?: FromBase64 }).fromBase64 = undefined;
    return decodeBase64(input);
  } finally {
    (Uint8Array as unknown as { fromBase64?: FromBase64 }).fromBase64 = native;
  }
}
