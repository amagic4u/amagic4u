import { describe, expect, it } from "vitest";
import { readFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { decodeBase64, decodeBase64Fallback } from "../../src/core/base64";

const cases = ["", "f", "fo", "foo", "foob", "fooba", "foobar"];

describe("decodeBase64", () => {
  it("RFC 4648 vectors (native and atob paths)", () => {
    for (const s of cases) {
      const b64 = Buffer.from(s).toString("base64");
      expect(Buffer.from(decodeBase64(b64)).toString()).toBe(s);
      expect(Buffer.from(decodeBase64Fallback(b64)).toString()).toBe(s);
    }
  });

  it("rejects malformed input", () => {
    expect(() => decodeBase64("abc")).toThrow();
    expect(() => decodeBase64("ab!d")).toThrow();
  });

  it("Fox.glb round trip matches the original bytes (multi-chunk safe)", () => {
    const glb = readFileSync(new URL("../../../step1-tech-spike/public/assets/models/Fox.glb", import.meta.url));
    const b64 = glb.toString("base64").replace(/(.{76})/g, "$1\n");
    const sha = (b: Uint8Array) => createHash("sha256").update(b).digest("hex");
    expect(sha(decodeBase64(b64))).toBe(sha(glb));
    expect(sha(decodeBase64Fallback(b64))).toBe(sha(glb));
  });

  it("large input crosses the 1M-char chunk boundary in the atob path", () => {
    const raw = new Uint8Array(3 * 700_000 + 1).map((_, i) => (i * 31) & 0xff);
    const out = decodeBase64Fallback(Buffer.from(raw).toString("base64"));
    expect(out.length).toBe(raw.length);
    expect(Buffer.from(out).equals(Buffer.from(raw))).toBe(true);
  });
});
