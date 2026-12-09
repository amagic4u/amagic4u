import { describe, expect, it } from "vitest";
import { runAllScenarios, summarize } from "../../src/verify/scenarios";

describe("verification scenarios (same code as the on-device Verify panel)", () => {
  const results = runAllScenarios();
  for (const r of results) {
    it(`${r.id} ${r.name}`, () => {
      expect(r.status, `${r.criteria}\n${JSON.stringify(r.measured)}`).toBe("PASS");
    });
  }
  it("covers every required scenario at both rates", () => {
    const ids = results.map((r) => r.id);
    for (let i = 1; i <= 10; i++) for (const hz of [30, 60]) expect(ids).toContain(`C${String(i).padStart(2, "0")}@${hz}`);
    expect(summarize(results).total).toBeGreaterThanOrEqual(33);
  });
});
