/**
 * STEP 2.6 — validate BLADE GLB files against the model contract (src/blade/contract.ts).
 * Usage: npx rolldown tools/validate-blade-glb.ts --platform node --format esm -o /tmp/v.mjs && node /tmp/v.mjs <file.glb>...
 * Exit code 1 if any file violates the contract.
 */
import { readFileSync } from "node:fs";
import { validateBladeGltf } from "../src/blade/contract";

export function parseGlb(buf: Uint8Array): { json: unknown; bin: Uint8Array } {
  const dv = new DataView(buf.buffer, buf.byteOffset, buf.byteLength);
  if (dv.getUint32(0, true) !== 0x46546c67) throw new Error("not a GLB");
  let off = 12;
  let json: unknown = null;
  let bin: Uint8Array = new Uint8Array(0);
  while (off < buf.byteLength) {
    const len = dv.getUint32(off, true);
    const type = dv.getUint32(off + 4, true);
    const body = buf.subarray(off + 8, off + 8 + len);
    if (type === 0x4e4f534a) json = JSON.parse(new TextDecoder().decode(body));
    if (type === 0x004e4942) bin = body;
    off += 8 + len;
  }
  return { json, bin };
}

let bad = 0;
for (const f of process.argv.slice(2)) {
  const { json, bin } = parseGlb(readFileSync(f));
  const r = validateBladeGltf(json, { bin });
  console.log(JSON.stringify({ file: f, ok: r.ok, measured: r.measured, violations: r.violations }));
  if (!r.ok) bad++;
}
process.exit(bad ? 1 : 0);
