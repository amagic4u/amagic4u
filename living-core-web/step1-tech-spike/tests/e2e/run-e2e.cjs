/**
 * STEP 1 browser verification suite (Playwright library, headless Chromium).
 * Usage: node tests/e2e/run-e2e.cjs [baseUrl] [--only=ID,ID] [--soak=seconds]
 *
 * IMPORTANT: this runs on a Linux container with a SOFTWARE GPU (SwiftShader).
 * Functional results are valid for desktop Chromium. Frame-rate numbers are NOT representative of real hardware.
 * Android touch cases use mobile EMULATION (CDP touch events), not a real Android device.
 */
const { chromium, devices } = require("playwright");
const fs = require("fs");
const path = require("path");

const BASE = (process.argv.find((a) => a.startsWith("http")) || "http://localhost:4173/").replace(/\/?$/, "/");
const ONLY = (process.argv.find((a) => a.startsWith("--only=")) || "").slice(7).split(",").filter(Boolean);
const SOAK = Number((process.argv.find((a) => a.startsWith("--soak=")) || "--soak=0").slice(7));
// E2E_OUT lets a regression run write elsewhere so the original STEP 1 evidence files are preserved.
const OUT = process.env.E2E_OUT ? path.resolve(process.env.E2E_OUT) : path.join(__dirname, "results");
fs.mkdirSync(OUT, { recursive: true });

const results = [];
function record(id, name, status, evidence) {
  results.push({ id, name, status, evidence });
  console.log(`[${status}] ${id} ${name} :: ${JSON.stringify(evidence).slice(0, 400)}`);
}
const want = (id) => ONLY.length === 0 || ONLY.includes(id);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function openPage(browser, query = "", ctxOpts = {}) {
  const context = await browser.newContext({ viewport: { width: 640, height: 360 }, ...ctxOpts });
  const page = await context.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(String(e)));
  page.on("console", (m) => {
    if (m.type() === "error") errors.push(m.text());
  });
  const t0 = Date.now();
  await page.goto(BASE + (query ? `?${query}` : ""));
  await page.waitForFunction(() => window.__spike && (window.__spike.ready || window.__spike.fatal), null, { timeout: 90000 });
  const fatal = await page.evaluate(() => window.__spike.fatal || null);
  if (fatal) throw new Error(`fatal: ${fatal}`);
  return { context, page, errors, wallBootMs: Date.now() - t0 };
}

const st = (page) => page.evaluate(() => ({ ...window.__spike.character }));
async function holdKeys(page, keys, ms) {
  for (const k of keys) await page.keyboard.down(k);
  await sleep(ms);
  for (const k of keys) await page.keyboard.up(k);
}
async function settle(page, ms = 600) {
  await sleep(ms);
}

async function main() {
  const browser = await chromium.launch();
  const version = browser.version();
  console.log("Chromium", version, "base", BASE);

  // ---------------------------------------------------------------- T01 boot + rendering
  if (want("T01")) {
    const { context, page, errors, wallBootMs } = await openPage(browser);
    await page.waitForFunction(() => window.__spike.propsLoaded > 0, null, { timeout: 90000 });
    await settle(page, 1500);
    const info = await page.evaluate(() => ({ env: window.__spike.env, marks: window.__spike.metrics.marks, scene: window.__spike.sceneInfo(), props: window.__spike.propsLoaded }));
    const s = info.scene;
    record("T01", "WebGL 2.0 boot (production build)", info.env.webGLVersion === 2 && errors.length === 0 ? "PASS" : "FAIL", { webGLVersion: info.env.webGLVersion, renderer: info.env.glRenderer, errors, wallBootMs });
    record("T02", "GLB load: Fox (skinned, 3 clips) + Avocado (PBR textured)", s.animationGroups.length === 3 && info.props === 6 ? "PASS" : "FAIL", { animationGroups: s.animationGroups, avocadoInstances: info.props, marks: info.marks });
    const pbr = s.materials.filter((m) => m.startsWith("PBRMaterial"));
    record("T03", "PBR materials", pbr.length >= 5 ? "PASS" : "FAIL", { materials: s.materials });
    const slot = (mat) => (s.pbrTextureSlots.find((x) => x.material === mat) || { slots: {} }).slots;
    const avo = slot("2256_Avocado_d");
    const fox = slot("fox_material");
    const ter = slot("terrainMat");
    const allReady = [avo, fox, ter].every((o) => Object.values(o).length > 0 && Object.values(o).every((v) => v.endsWith("ready=true")));
    record("T04", "Textures (GLB PNG: base color / metal-rough / normal; runtime DynamicTexture)", allReady && avo.albedoTexture && avo.metallicTexture && avo.bumpTexture ? "PASS" : "FAIL", { avocado: avo, fox, terrain: ter });
    record("T05", "Lights + shadow map", s.lights.includes("DirectionalLight") && s.shadowCasters > 0 ? "PASS" : "FAIL", { lights: s.lights, shadowCasters: s.shadowCasters });
    record("T06", "Skeletal animation playing", s.playingAnimation === "Survey" ? "PASS" : "FAIL", { playing: s.playingAnimation });
    await context.close();
  }

  // ---------------------------------------------------------------- T10 keyboard movement etc.
  if (want("T10")) {
    const { context, page, errors } = await openPage(browser);
    await page.click("#renderCanvas", { position: { x: 600, y: 330 } });
    await page.evaluate(() => window.__spike.teleport(-2, -14));
    await settle(page);
    const a = await st(page);
    await holdKeys(page, ["KeyW"], 1500);
    const b = await st(page);
    const dx = b.x - a.x;
    const dz = b.z - a.z;
    const dist = Math.hypot(dx, dz);
    const dot = (dx * Math.SQRT1_2 + dz * Math.SQRT1_2) / (dist || 1); // camera forward = (+0.707, +0.707)
    record("T10", "Keyboard move (W = camera forward)", dist > 2 && dot > 0.95 ? "PASS" : "FAIL", { dist: +dist.toFixed(3), dirDotCameraForward: +dot.toFixed(4) });
    const playing = await page.evaluate(() => window.__spike.sceneInfo().playingAnimation);
    record("T11", "Facing follows movement (yaw)", Math.abs(b.yaw - Math.PI / 4) < 0.05 ? "PASS" : "FAIL", { yaw: +b.yaw.toFixed(4), expected: +(Math.PI / 4).toFixed(4), animWhileMovingEnd: playing });
    await holdKeys(page, ["KeyD"], 800);
    const c = await st(page);
    record("T12", "Direction change (D = camera right, yaw 135 deg)", Math.abs(c.yaw - (3 * Math.PI) / 4) < 0.05 ? "PASS" : "FAIL", { yaw: +c.yaw.toFixed(4), expected: +((3 * Math.PI) / 4).toFixed(4) });

    // jump + gravity + landing
    await page.evaluate(() => window.__spike.teleport(-2, -14));
    await settle(page, 800);
    const j0 = await st(page);
    await page.keyboard.press("Space");
    let peak = -Infinity;
    let airborneSeen = false;
    for (let i = 0; i < 30; i++) {
      const s = await st(page);
      peak = Math.max(peak, s.y);
      if (!s.grounded) airborneSeen = true;
      await sleep(50);
    }
    await settle(page, 800);
    const j1 = await st(page);
    const rise = peak - j0.y;
    record("T13", "Jump + gravity", j1.jumps === j0.jumps + 1 && airborneSeen && rise > 1.0 ? "PASS" : "FAIL", { rise: +rise.toFixed(3), theoreticalApex: +(81 / 50).toFixed(3), jumps: j1.jumps });
    record("T14", "Landing detection", j1.landings === j0.landings + 1 && j1.grounded && Math.abs(j1.y - j0.y) < 0.01 ? "PASS" : "FAIL", { landingsDelta: j1.landings - j0.landings, grounded: j1.grounded, yErr: +(j1.y - j0.y).toFixed(5) });

    // wall collision (wall_e at x=13.25..14.75, z=-6..6): move +X = W+D
    await page.evaluate(() => {
      window.__spike.teleport(10.5, 0);
      window.__spike.resetPenetration();
    });
    await settle(page);
    await holdKeys(page, ["KeyW", "KeyD"], 2000);
    const w = await st(page);
    const pen = await page.evaluate(() => window.__spike.maxPenetration);
    record("T15", "Wall collision (no penetration while pushing 2 s)", w.x <= 13.25 - 0.45 + 1e-3 && pen < 1e-3 ? "PASS" : "FAIL", { x: +w.x.toFixed(4), wallFaceMinusRadius: 12.8, maxPenetration: pen });

    // terrain follow
    await page.evaluate(() => window.__spike.teleport(-30, -30));
    await settle(page);
    let maxErr = 0;
    let groundedSamples = 0;
    let n = 0;
    await page.keyboard.down("KeyW");
    for (let i = 0; i < 25; i++) {
      const r = await page.evaluate(() => {
        const c = window.__spike.character;
        return { err: Math.abs(c.y - window.__spike.terrainHeight(c.x, c.z)), g: c.grounded };
      });
      n++;
      if (r.g) {
        groundedSamples++;
        maxErr = Math.max(maxErr, r.err);
      }
      await sleep(80);
    }
    await page.keyboard.up("KeyW");
    record("T16", "Terrain following while walking over hills", groundedSamples === n && maxErr < 0.02 ? "PASS" : "FAIL", { samples: n, groundedSamples, maxHeightErr: +maxErr.toFixed(5) });

    // camera follow
    await settle(page, 1500);
    const cam = await page.evaluate(() => ({ t: window.__spike.cameraTarget(), c: { ...window.__spike.character } }));
    const camErr = Math.hypot(cam.t.x - cam.c.x, cam.t.z - cam.c.z);
    record("T17", "Quarter-view camera follows player", camErr < 0.1 ? "PASS" : "FAIL", { xzError: +camErr.toFixed(4) });
    record("T18", "No runtime errors during control tests", errors.length === 0 ? "PASS" : "FAIL", { errors });
    await page.screenshot({ path: path.join(OUT, "pc-640x360.png") });
    await context.close();
  }

  // ---------------------------------------------------------------- T20 input loss under frame drops
  if (want("T20")) {
    const { context, page } = await openPage(browser, "stress=70");
    await page.evaluate(() => window.__spike.teleport(-2, -14));
    await settle(page, 1000);
    const before = await page.evaluate(() => ({ j: window.__spike.character.jumps, in: { ...window.__spike.input.stats } }));
    // press + release inside the same task: no frame and no sim step can run in between
    await page.evaluate(() => {
      window.dispatchEvent(new KeyboardEvent("keydown", { code: "Space", key: " " }));
      window.dispatchEvent(new KeyboardEvent("keyup", { code: "Space", key: " " }));
    });
    await settle(page, 1500);
    const after = await page.evaluate(() => ({ j: window.__spike.character.jumps, in: { ...window.__spike.input.stats }, frames: window.__spike.loop.stats.frames }));
    record("T20", "Input not lost: tap shorter than a frame at ~13 fps", after.j === before.j + 1 && after.in.jumpPresses === after.in.jumpConsumed ? "PASS" : "FAIL", { before, after });
    await context.close();
  }

  // ---------------------------------------------------------------- T30 touch (mobile emulation)
  if (want("T30")) {
    const dev = devices["Pixel 7"];
    const { context, page, errors } = await openPage(browser, "", { ...dev });
    const cdp = await context.newCDPSession(page);
    const vis = await page.evaluate(() => getComputedStyle(document.querySelector(".touch-root")).display);
    await page.evaluate(() => window.__spike.teleport(-2, -14));
    await settle(page, 800);
    const a = await st(page);
    const vp = page.viewportSize();
    const jb = await page.evaluate(() => {
      const r = document.querySelector(".jump-btn").getBoundingClientRect();
      return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
    });
    const sx = 90;
    const sy = vp.height - 160;
    const pt = (x, y, id) => ({ x, y, id, radiusX: 4, radiusY: 4, force: 1 });
    await cdp.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [pt(sx, sy, 1)] });
    for (let i = 1; i <= 6; i++) {
      await cdp.send("Input.dispatchTouchEvent", { type: "touchMove", touchPoints: [pt(sx, sy - 12 * i, 1)] });
      await sleep(30);
    }
    await sleep(700);
    // second finger on JUMP while the joystick finger is still down
    await cdp.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [pt(sx, sy - 72, 1), pt(jb.x, jb.y, 2)] });
    await sleep(80);
    await cdp.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [pt(sx, sy - 72, 1)] });
    await sleep(700);
    await cdp.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
    await settle(page, 1200);
    const b = await st(page);
    const ts = await page.evaluate(() => ({ ...window.__spike.touch.stats, scrollY: window.scrollY, vvScale: window.visualViewport ? window.visualViewport.scale : null }));
    const dx = b.x - a.x;
    const dz = b.z - a.z;
    const dist = Math.hypot(dx, dz);
    const dot = (dx * Math.SQRT1_2 + dz * Math.SQRT1_2) / (dist || 1);
    record("T30", "[Emulated Pixel 7] Touch joystick drag up = forward", vis === "block" && dist > 1 && dot > 0.9 ? "PASS" : "FAIL", { controlsDisplay: vis, dist: +dist.toFixed(3), dot: +dot.toFixed(4) });
    record("T31", "[Emulated] Multi-touch: jump while joystick held", b.jumps === a.jumps + 1 && ts.maxSimultaneousPointers >= 2 ? "PASS" : "FAIL", { jumps: b.jumps - a.jumps, ...ts });
    record("T32", "[Emulated] No page scroll/zoom from gestures", ts.scrollY === 0 && (ts.vvScale === null || ts.vvScale === 1) && errors.length === 0 ? "PASS" : "FAIL", { scrollY: ts.scrollY, visualViewportScale: ts.vvScale, errors });
    await page.screenshot({ path: path.join(OUT, "mobile-emulated-pixel7.png") });
    await context.close();
  }

  // ---------------------------------------------------------------- T40 tab visibility + context loss
  if (want("T40")) {
    const { context, page, errors } = await openPage(browser);
    await settle(page, 1500);
    // Attempt a real background tab first.
    const other = await context.newPage();
    await other.goto("about:blank");
    await other.bringToFront();
    await sleep(1000);
    const realHidden = await page.evaluate(() => document.visibilityState);
    await page.bringToFront();
    await other.close();
    // Emulated hide/show (headless Chromium keeps every tab "visible").
    const pre = await page.evaluate(() => ({ ...window.__spike.loop.stats }));
    await page.evaluate(() => {
      window.__realVis = Object.getOwnPropertyDescriptor(Document.prototype, "visibilityState");
      Object.defineProperty(document, "visibilityState", { configurable: true, get: () => "hidden" });
      document.dispatchEvent(new Event("visibilitychange"));
    });
    await sleep(2500);
    const hidden = await page.evaluate(() => ({ paused: window.__spike.loop.isPaused, steps: window.__spike.loop.stats.steps }));
    await sleep(500);
    const hidden2 = await page.evaluate(() => window.__spike.loop.stats.steps);
    // Resume: measure steps executed in the first 3 rendered frames after the "visible" event.
    const resume = await page.evaluate(
      () =>
        new Promise((resolve) => {
          const s0 = window.__spike.loop.stats.steps;
          const c0 = window.__spike.loop.stats.stepCapFrames;
          Object.defineProperty(document, "visibilityState", { configurable: true, get: () => "visible" });
          document.dispatchEvent(new Event("visibilitychange"));
          requestAnimationFrame(() =>
            requestAnimationFrame(() =>
              requestAnimationFrame(() => resolve({ stepsFirst3Frames: window.__spike.loop.stats.steps - s0, capFirst3Frames: window.__spike.loop.stats.stepCapFrames - c0 })),
            ),
          );
        }),
    );
    await sleep(1500);
    const post = await page.evaluate(() => ({ loop: { ...window.__spike.loop.stats }, paused: window.__spike.loop.isPaused, events: window.__spike.metrics.events.map((e) => e.type) }));
    // Control window without any visibility change: how often does the step cap trigger naturally at this frame rate?
    const ctl0 = await page.evaluate(() => ({ ...window.__spike.loop.stats }));
    await sleep(4000);
    const ctl1 = await page.evaluate(() => ({ ...window.__spike.loop.stats }));
    const autosaved = post.events.includes("save-ok");
    record("T40", "Tab hidden: simulation paused, input cleared, autosave", hidden.paused && hidden.steps === hidden2 && autosaved ? "PASS (emulated event)" : "FAIL", { realBackgroundTabVisibility: realHidden, hiddenPaused: hidden.paused, stepsWhileHidden: hidden2 - hidden.steps, autosaved });
    // A catch-up burst after 3 s hidden would hit the per-frame cap (5) at once; normal frames stay below it.
    record("T41", "Tab visible: resume without catch-up burst", !post.paused && resume.capFirst3Frames === 0 && resume.stepsFirst3Frames <= 15 && post.loop.steps > hidden2 ? "PASS (emulated event)" : "FAIL", {
      resumed: !post.paused,
      ...resume,
      controlWindow4s: { frames: ctl1.frames - ctl0.frames, naturalStepCapFrames: ctl1.stepCapFrames - ctl0.stepCapFrames },
      wholeTestStepCapFramesDelta: ctl1.stepCapFrames - pre.stepCapFrames,
    });

    // WebGL context loss/restore
    const f0 = await page.evaluate(() => window.__spike.loop.stats.frames);
    const ok = await page.evaluate(() => {
      const ext = window.__spike.gl().getExtension("WEBGL_lose_context");
      if (!ext) return false;
      window.__loseExt = ext;
      ext.loseContext();
      return true;
    });
    await sleep(1000);
    await page.evaluate(() => window.__loseExt && window.__loseExt.restoreContext());
    await sleep(4000);
    const ctx = await page.evaluate(() => ({ frames: window.__spike.loop.stats.frames, events: window.__spike.metrics.events.map((e) => e.type), lost: window.__spike.gl().isContextLost() }));
    await page.screenshot({ path: path.join(OUT, "after-context-restore.png") });
    record("T42", "WebGL context lost -> restored, rendering continues", ok && ctx.events.includes("webgl-context-lost") && ctx.events.includes("webgl-context-restored") && !ctx.lost && ctx.frames > f0 + 5 ? "PASS" : "FAIL", { extAvailable: ok, framesAfter: ctx.frames - f0, contextLostNow: ctx.lost, errors });
    await context.close();
  }

  // ---------------------------------------------------------------- T50 storage
  if (want("T50")) {
    const { context, page } = await openPage(browser);
    const cases = await page.evaluate(() => window.__spike.runStorageSelfTest());
    for (const [i, c] of cases.entries()) record(`T50.${i}`, `[IndexedDB] ${c.name}`, c.pass ? "PASS" : "FAIL", c.detail);
    // persistence across reload
    await page.evaluate(() => window.__spike.teleport(-6, -14));
    await settle(page, 600);
    const saved = await page.evaluate(() => window.__spike.saveNow("slot_1"));
    const pos = await st(page);
    await page.reload();
    await page.waitForFunction(() => window.__spike && window.__spike.ready, null, { timeout: 90000 });
    const loaded = await page.evaluate(() => window.__spike.loadNow("slot_1"));
    const pos2 = await st(page);
    record("T51", "Save survives page reload", saved.ok && loaded.status === "ok" && Math.abs(pos2.x - pos.x) < 1e-9 && Math.abs(pos2.z - pos.z) < 1e-9 ? "PASS" : "FAIL", { saved, loaded: loaded.status, pos: [pos.x, pos.z], pos2: [pos2.x, pos2.z] });
    const dbs = await page.evaluate(async () => ({ dbs: indexedDB.databases ? (await indexedDB.databases()).map((d) => d.name) : "n/a", ls: localStorage.length, persist: window.__spike.report().storageInfo }));
    record("T52", "Storage isolation (only spike DB names, no localStorage)", Array.isArray(dbs.dbs) && dbs.dbs.every((n) => n.startsWith("livingcore-web-step1-spike")) && dbs.ls === 0 ? "PASS" : "FAIL", dbs);
    await context.close();
  }

  // ---------------------------------------------------------------- T60 loop: 60Hz vs 30Hz, frame drops
  if (want("T60")) {
    const rows = [];
    for (const hz of [60, 30]) {
      for (const stress of [0, 30, 60, 120]) {
        const { context, page } = await openPage(browser, `hz=${hz}&stress=${stress}&autopilot=circle&hud=0`, { viewport: { width: 320, height: 180 } });
        await sleep(3000);
        const t0 = await page.evaluate(() => ({ t: performance.now(), loop: { ...window.__spike.loop.stats } }));
        await sleep(8000);
        const t1 = await page.evaluate(() => ({ t: performance.now(), loop: { ...window.__spike.loop.stats } }));
        const sec = (t1.t - t0.t) / 1000;
        const frames = t1.loop.frames - t0.loop.frames;
        const steps = t1.loop.steps - t0.loop.steps;
        rows.push({
          hz,
          stressMsPerFrame: stress,
          fps: +(frames / sec).toFixed(1),
          simStepsPerSec: +(steps / sec).toFixed(1),
          realTimeRatio: +(steps / sec / hz).toFixed(3),
          stepCostMsAvg: +((t1.loop.stepCostMs - t0.loop.stepCostMs) / Math.max(1, steps)).toFixed(4),
          maxStepCostMs: +t1.loop.maxStepCostMs.toFixed(3),
          simCpuMsPerSec: +((t1.loop.stepCostMs - t0.loop.stepCostMs) / sec).toFixed(3),
          droppedMsPerSec: +((t1.loop.droppedMs - t0.loop.droppedMs) / sec).toFixed(1),
          stepCapFrames: t1.loop.stepCapFrames - t0.loop.stepCapFrames,
        });
        await context.close();
      }
    }
    console.table(rows);
    fs.writeFileSync(path.join(OUT, "loop-60-vs-30.json"), JSON.stringify(rows, null, 2));
    const r60 = rows.filter((r) => r.hz === 60);
    const okRealtime = r60.filter((r) => r.fps >= 13).every((r) => r.realTimeRatio > 0.95);
    const noSpiral = rows.every((r) => r.fps > 0 && r.simStepsPerSec > 0);
    const capWorks = rows.filter((r) => r.fps < 10).every((r) => r.stepCapFrames > 0 && r.droppedMsPerSec > 0);
    record("T60", "60Hz real-time kept while fps >= 13 (step cap 5)", okRealtime ? "PASS" : "FAIL", r60.map((r) => ({ fps: r.fps, ratio: r.realTimeRatio })));
    record("T61", "Frame drop: backlog discarded, no spiral of death", noSpiral && capWorks ? "PASS" : "FAIL", rows.map((r) => ({ hz: r.hz, fps: r.fps, dropped: r.droppedMsPerSec, cap: r.stepCapFrames })));
  }

  // ---------------------------------------------------------------- T70 perf snapshots + load timing
  if (want("T70")) {
    const perf = [];
    const profiles = [
      { name: "PC 1280x720 DPR1", opts: { viewport: { width: 1280, height: 720 } }, query: "" },
      { name: "Emulated Pixel 7", opts: { ...devices["Pixel 7"] }, query: "" },
      { name: "PC 640x360 DPR1", opts: { viewport: { width: 640, height: 360 } }, query: "" },
    ];
    for (const p of profiles) {
      const { context, page, wallBootMs } = await openPage(browser, p.query, p.opts);
      await page.waitForFunction(() => window.__spike.propsLoaded > 0, null, { timeout: 90000 });
      await sleep(12000);
      const rep = await page.evaluate(() => window.__spike.report());
      const last = rep.samples.slice(-8);
      const avg = (k) => +(last.reduce((s, x) => s + (x[k] || 0), 0) / last.length).toFixed(2);
      perf.push({
        profile: p.name,
        renderSize: rep.env.renderSize,
        fps: avg("fps"),
        frameTimeMs: avg("frameTimeMs"),
        drawCalls: avg("drawCalls"),
        activeTriangles: avg("activeTriangles"),
        activeMeshes: avg("activeMeshes"),
        jsHeapMB: avg("jsHeapMB"),
        marks: rep.marks,
        wallBootMs,
      });
      if (p.name.startsWith("PC 1280")) {
        await page.screenshot({ path: path.join(OUT, "pc-1280x720.png") });
        fs.writeFileSync(path.join(OUT, "report-pc-1280.json"), JSON.stringify(rep, null, 2));
      }
      await context.close();
    }
    // Throttled cold load (CDP network emulation), fresh context = empty cache.
    for (const net of [
      { name: "no throttle (localhost)", c: null },
      { name: "10 Mbps / 40 ms RTT", c: { offline: false, latency: 40, downloadThroughput: (10 * 1024 * 1024) / 8, uploadThroughput: (5 * 1024 * 1024) / 8 } },
      { name: "4 Mbps / 100 ms RTT", c: { offline: false, latency: 100, downloadThroughput: (4 * 1024 * 1024) / 8, uploadThroughput: (2 * 1024 * 1024) / 8 } },
    ]) {
      const context = await browser.newContext({ viewport: { width: 640, height: 360 } });
      const page = await context.newPage();
      const cdp = await context.newCDPSession(page);
      await cdp.send("Network.enable");
      if (net.c) await cdp.send("Network.emulateNetworkConditions", net.c);
      // Bytes on the wire (after HTTP compression), from CDP loadingFinished.encodedDataLength.
      const reqs = {};
      let bytes = 0;
      let glbBytes = 0;
      cdp.on("Network.responseReceived", (e) => (reqs[e.requestId] = e.response.url));
      cdp.on("Network.loadingFinished", (e) => {
        const u = reqs[e.requestId];
        if (!u || u.startsWith("data:")) return;
        bytes += e.encodedDataLength;
        if (u.includes(".glb")) glbBytes += e.encodedDataLength;
      });
      await page.goto(BASE);
      await page.waitForFunction(() => window.__spike && window.__spike.ready, null, { timeout: 180000 });
      await page.waitForFunction(() => window.__spike.propsLoaded > 0, null, { timeout: 180000 });
      const marks = await page.evaluate(() => ({ ...window.__spike.metrics.marks, navStart: 0 }));
      perf.push({ profile: `cold load: ${net.name}`, marks, transferredMB: +(bytes / 1048576).toFixed(2), glbMB: +(glbBytes / 1048576).toFixed(2) });
      await context.close();
    }
    console.log(JSON.stringify(perf, null, 2));
    fs.writeFileSync(path.join(OUT, "perf-snapshots.json"), JSON.stringify({ chromium: version, note: "SwiftShader software rendering; FPS not representative of real GPUs", perf }, null, 2));
    record("T70", "Perf metrics collected (fps, frame time, draw calls, triangles, heap, load marks)", perf.length >= 6 ? "PASS" : "FAIL", perf.map((p) => p.profile));
  }

  // ---------------------------------------------------------------- T80 soak
  if (SOAK > 0 && want("T80")) {
    const { context, page } = await openPage(browser, "autopilot=circle", { viewport: { width: 640, height: 360 } });
    // performance.memory is bucketed in Chromium without --enable-precise-memory-info; use CDP for exact heap.
    const cdpSoak = await context.newCDPSession(page);
    await cdpSoak.send("Performance.enable");
    const cdpMetrics = async () => {
      const { metrics } = await cdpSoak.send("Performance.getMetrics");
      const g = (n) => (metrics.find((m) => m.name === n) || { value: null }).value;
      return { heapUsedMB: +(g("JSHeapUsedSize") / 1048576).toFixed(2), domNodes: g("Nodes"), jsListeners: g("JSEventListeners") };
    };
    const t0 = Date.now();
    const series = [];
    while (Date.now() - t0 < SOAK * 1000) {
      await sleep(10000);
      const s = await page.evaluate(() => {
        const smp = window.__spike.metrics.samples.slice(-10);
        const avg = (k) => smp.reduce((a, x) => a + (x[k] || 0), 0) / smp.length;
        return { fps: avg("fps"), frameTimeMs: avg("frameTimeMs"), drawCalls: avg("drawCalls"), heap: avg("jsHeapMB"), steps: window.__spike.loop.stats.steps, jumps: window.__spike.character.jumps, respawns: window.__spike.character.respawns, pen: window.__spike.maxPenetration };
      });
      await cdpSoak.send("HeapProfiler.collectGarbage").catch(() => {});
      series.push({ t: Math.round((Date.now() - t0) / 1000), ...s, ...(await cdpMetrics()) });
      console.log(JSON.stringify(series[series.length - 1]));
    }
    fs.writeFileSync(path.join(OUT, "soak.json"), JSON.stringify({ seconds: SOAK, series }, null, 2));
    const first = series.slice(0, 3);
    const lastN = series.slice(-3);
    const m = (a, k) => a.reduce((s, x) => s + x[k], 0) / a.length;
    const heapGrowth = m(lastN, "heapUsedMB") - m(first, "heapUsedMB");
    const ftChange = m(lastN, "frameTimeMs") / m(first, "frameTimeMs");
    record("T80", `Soak ${SOAK}s autopilot: heap / frame time stable`, heapGrowth < 5 && ftChange < 1.25 ? "PASS" : "FAIL", { heapAfterGcStartMB: +m(first, "heapUsedMB").toFixed(2), heapAfterGcEndMB: +m(lastN, "heapUsedMB").toFixed(2), domNodesEnd: lastN[lastN.length - 1].domNodes, frameTimeRatioEndOverStart: +ftChange.toFixed(3), maxPenetration: lastN[lastN.length - 1].pen });
    await context.close();
  }

  await browser.close();
  const file = path.join(OUT, `e2e-results${ONLY.length ? "-" + ONLY.join("_") : ""}.json`);
  fs.writeFileSync(file, JSON.stringify({ chromium: version, base: BASE, runAt: new Date().toISOString(), results }, null, 2));
  const fails = results.filter((r) => r.status === "FAIL");
  console.log(`\n${results.length - fails.length}/${results.length} non-FAIL. Results: ${file}`);
  process.exitCode = fails.length ? 1 : 0;
}

main().catch((e) => {
  console.error(e);
  process.exitCode = 2;
}).finally(() => {
  // Never leave a hung browser behind (an unclosed browser keeps node alive).
  setTimeout(() => process.exit(process.exitCode ?? 0), 2000).unref();
});
