import { describe, expect, it } from "vitest";
import { InputBuffer } from "../../src/core/input";
import { FixedStepLoop, defaultLoopConfig } from "../../src/core/loop";

describe("InputBuffer", () => {
  it("latches a jump pressed during a frame with zero simulation steps", () => {
    const input = new InputBuffer();
    let jumped = 0;
    const loop = new FixedStepLoop(defaultLoopConfig(60), () => {
      if (input.sampleForStep().jump) jumped++;
    }, () => 0);
    input.pressJump(); // press + release within one 4ms frame
    expect(loop.advance(4)).toBe(0);
    expect(jumped).toBe(0);
    loop.advance(16);
    expect(jumped).toBe(1);
    expect(input.stats.jumpPresses).toBe(input.stats.jumpConsumed);
  });

  it("consumes a jump only once when multiple steps run in one frame", () => {
    const input = new InputBuffer();
    let jumped = 0;
    const loop = new FixedStepLoop(defaultLoopConfig(60), () => {
      if (input.sampleForStep().jump) jumped++;
    }, () => 0);
    input.pressJump();
    expect(loop.advance(70)).toBeGreaterThan(1);
    expect(jumped).toBe(1);
  });

  it("combines sources and normalizes diagonal", () => {
    const input = new InputBuffer();
    input.setAxis("keyboard", 1, 1);
    const s = input.sampleForStep();
    expect(Math.hypot(s.moveX, s.moveY)).toBeCloseTo(1, 6);
  });

  it("clearHeld releases axes (blur / hidden)", () => {
    const input = new InputBuffer();
    input.setAxis("touch", 0.5, 0.5);
    input.clearHeld();
    const s = input.sampleForStep();
    expect(s.moveX).toBe(0);
    expect(s.moveY).toBe(0);
  });

  it("sanitizes non-finite axis values", () => {
    const input = new InputBuffer();
    input.setAxis("x", Number.NaN, Infinity);
    const s = input.sampleForStep();
    expect(Number.isFinite(s.moveX) && Number.isFinite(s.moveY)).toBe(true);
  });
});
