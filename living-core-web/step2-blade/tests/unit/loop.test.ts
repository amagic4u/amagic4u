import { describe, expect, it } from "vitest";
import { FixedStepLoop, defaultLoopConfig } from "../../src/core/loop";

const fakeClock = () => 0;

describe("FixedStepLoop", () => {
  it("runs exactly hz steps per simulated second at steady frame rate (60Hz, 144fps render)", () => {
    let steps = 0;
    const loop = new FixedStepLoop(defaultLoopConfig(60), () => steps++, fakeClock);
    for (let i = 0; i < 144; i++) loop.advance(1000 / 144);
    expect(steps).toBeGreaterThanOrEqual(59);
    expect(steps).toBeLessThanOrEqual(60);
    expect(loop.stats.droppedMs).toBe(0);
  });

  it("30Hz alternative runs 30 steps per second", () => {
    let steps = 0;
    const loop = new FixedStepLoop(defaultLoopConfig(30), () => steps++, fakeClock);
    for (let i = 0; i < 60; i++) loop.advance(1000 / 60);
    expect(steps).toBeGreaterThanOrEqual(29);
    expect(steps).toBeLessThanOrEqual(30);
  });

  it("keeps real time at 20fps (frame drop within step cap)", () => {
    let steps = 0;
    const loop = new FixedStepLoop(defaultLoopConfig(60), () => steps++, fakeClock);
    for (let i = 0; i < 20; i++) loop.advance(50);
    expect(steps).toBeGreaterThanOrEqual(59);
    expect(loop.stats.stepCapFrames).toBe(0);
  });

  it("clamps huge deltas (tab return) and caps steps per frame", () => {
    let steps = 0;
    const cfg = defaultLoopConfig(60);
    const loop = new FixedStepLoop(cfg, () => steps++, fakeClock);
    const n = loop.advance(5000);
    expect(n).toBe(cfg.maxStepsPerFrame);
    expect(loop.stats.clampedFrames).toBe(1);
    expect(loop.stats.stepCapFrames).toBe(1);
    expect(loop.stats.droppedMs).toBeGreaterThan(4900);
    // No backlog carried into the next frame -> no spiral.
    expect(loop.advance(1000 / 60)).toBeLessThanOrEqual(2);
  });

  it("does not accumulate backlog at 5fps (spiral-of-death guard)", () => {
    let steps = 0;
    const cfg = defaultLoopConfig(60);
    const loop = new FixedStepLoop(cfg, () => steps++, fakeClock);
    for (let i = 0; i < 50; i++) expect(loop.advance(200)).toBeLessThanOrEqual(cfg.maxStepsPerFrame);
    expect(loop.alpha).toBeLessThan(1);
  });

  it("pause discards time and resume starts clean", () => {
    let steps = 0;
    const loop = new FixedStepLoop(defaultLoopConfig(60), () => steps++, fakeClock);
    loop.advance(10);
    loop.pause();
    expect(loop.advance(1000)).toBe(0);
    loop.resume();
    expect(loop.alpha).toBe(0);
    expect(loop.stats.pauses).toBe(1);
  });

  it("ignores negative / NaN deltas", () => {
    const loop = new FixedStepLoop(defaultLoopConfig(60), () => {}, fakeClock);
    expect(loop.advance(-5)).toBe(0);
    expect(loop.advance(Number.NaN)).toBe(0);
  });

  it("alpha stays in [0,1)", () => {
    const loop = new FixedStepLoop(defaultLoopConfig(60), () => {}, fakeClock);
    for (let i = 0; i < 1000; i++) {
      loop.advance(Math.random() * 40);
      expect(loop.alpha).toBeGreaterThanOrEqual(0);
      expect(loop.alpha).toBeLessThan(1);
    }
  });
});
