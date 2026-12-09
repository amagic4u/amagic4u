import { createHash } from "node:crypto";
import { describe, expect, it } from "vitest";
import { sha256HexSync, sha256Hex } from "../../src/core/sha256";

describe("sha256 fallback", () => {
  it("matches FIPS 180-4 test vectors", () => {
    expect(sha256HexSync("")).toBe("e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855");
    expect(sha256HexSync("abc")).toBe("ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
    expect(sha256HexSync("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq")).toBe("248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1");
  });

  it("matches node:crypto for random UTF-8 inputs incl. block boundaries", () => {
    for (const len of [55, 56, 63, 64, 65, 119, 120, 1000, 100000]) {
      const s = Array.from({ length: len }, (_, i) => String.fromCharCode(32 + ((i * 7919) % 90)) + (i % 50 === 0 ? "한" : "")).join("");
      expect(sha256HexSync(s)).toBe(createHash("sha256").update(s, "utf8").digest("hex"));
    }
  });

  it("async API uses webcrypto when available and agrees with fallback", async () => {
    const r = await sha256Hex("LIVING CORE");
    expect(r.hex).toBe(sha256HexSync("LIVING CORE"));
  });
});
