/**
 * STEP 2.6: copy of run-e2e-step2_5.cjs (kept unchanged) run against a chosen BLADE model (--model=final|blockout).
 *  - S01 expects the model's own status / clip count (final: FINAL_CANDIDATE, 20 clips; blockout: TEMPORARY_BLOCKOUT, 18).
 *  - Every other STEP 2/2.5 check is unchanged (same thresholds) and runs on the chosen model.
 *  - N1-N7 (STEP 2.6): feet on ground, jump/land feet, attack expression + drawn blades, Victory presentation,
 *    blade retraction after calm, in-game screenshots, triangle / draw-call sample (INFO).
 * Results: tests/e2e/results/step2.6/<model>/
 * Usage: node tests/e2e/run-e2e-step2_6.cjs [baseUrl] [--model=final|blockout] [--soak]
 *
 * STEP 2.5 header (unchanged behaviour):
 * STEP 2.5: copy of run-e2e-step2.cjs (kept unchanged) with the STEP 2.5 additions:
 *  - S11 expects 19 CBT rows (K11 added) and K11 PASS; A.B6 (real heavy hold) recorded.
 *  - X1 layout at the Android report's viewports, X2 player visibility, X3 K11 detail, X4 optional 10 min soak (--soak).
 * Results: tests/e2e/results/step2.5/ (STEP 2 results are not overwritten).
 * Usage: node tests/e2e/run-e2e-step2_5.cjs [baseUrl] [--soak]     (default http://localhost:4173/)
 *
 * - PC: real keyboard / mouse events through Playwright.
 * - Android: device EMULATION only (Pixel 7 profile + CDP touch events). Results are labelled
 *   "PASS (emulated)"; they do not replace a run on a real Android device.
 * - Software GPU (SwiftShader): FPS numbers are not representative of real hardware.
 */
const { chromium, devices } = require("playwright");
const fs = require("fs");
const path = require("path");

const BASE = (process.argv.find((a) => a.startsWith("http")) || "http://localhost:4173/").replace(/\/?$/, "/");
const MODEL = (process.argv.find((a) => a.startsWith("--model=")) || "--model=final").slice(8);
if (!["final", "final-lod1", "blockout"].includes(MODEL)) throw new Error(`unknown model ${MODEL}`);
const EXPECT = MODEL === "blockout" ? { status: "TEMPORARY_BLOCKOUT", clips: 18 } : { status: "FINAL_CANDIDATE", clips: 20 };
const OUT = path.join(__dirname, "results", "step2.6", MODEL);
const SOAK = process.argv.includes("--soak");
fs.mkdirSync(OUT, { recursive: true });
const results = [];
const record = (id, name, status, evidence) => {
  results.push({ id, name, status, evidence });
  console.log(`[${status}] ${id} ${name} :: ${JSON.stringify(evidence).slice(0, 600)}`);
};
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const REQUIRED_PARTS = ["Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "LeftBlade", "RightBlade", "Eyes", "EnergyEffects"];

async function openPage(browser, query = "", ctxOpts = {}) {
  const context = await browser.newContext({ viewport: { width: 960, height: 540 }, ...ctxOpts });
  const page = await context.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(String(e)));
  page.on("console", (m) => m.type() === "error" && errors.push(m.text()));
  await page.goto(BASE + `?model=${MODEL}` + (query ? `&${query}` : ""));
  await page.waitForFunction(() => window.__spike && (window.__spike.ready || window.__spike.fatal), null, { timeout: 120000 });
  const fatal = await page.evaluate(() => window.__spike.fatal || null);
  if (fatal) throw new Error(`fatal: ${fatal}`);
  return { context, page, errors };
}
const events = (page, since = 0) => page.evaluate((s) => window.__spike.combatLog.filter((e) => e.time > s), since);
const simTime = (page) => page.evaluate(() => window.__spike.world.time);
/**
 * Test isolation: dummy_a restored to full HP at home, the drone parked (no pulses), player 1.3 m in front
 * of dummy_a, standing still. The other dummies are > 4 m away (outside every attack range).
 */
const nearDummy = (page) =>
  page.evaluate(() => {
    const S = window.__spike;
    const t = S.world.targets.find((x) => x.id === "dummy_a");
    Object.assign(t, { x: t.homeX, z: t.homeZ, vx: 0, vz: 0, hp: t.maxHp, alive: true, respawnT: 0, hitstun: 0, hitstop: 0 });
    for (const d of S.world.targets) if (d.kind === "drone") Object.assign(d, { alive: false, respawnT: 1e9, pulseT: 0 });
    S.world.player.hp = 100;
    S.teleport(t.homeX - 1.3, t.homeZ);
    S.world.player.ch.yaw = Math.PI / 2;
  });
/** Wait until a combat event of `type` newer than sim time `since` exists (input consumed), then idle. */
const waitEvent = (page, type, since) =>
  page.waitForFunction(([ty, s]) => window.__spike.combatLog.some((e) => e.type === ty && e.time > s), [type, since], { timeout: 15000 });
const waitIdle = (page) => page.waitForFunction(() => window.__spike.world.player.action === "none", null, { timeout: 15000 });

async function main() {
  const browser = await chromium.launch();
  console.log("Chromium", browser.version(), "base", BASE);

  // ------------------------------------------------ PC session
  {
    const { context, page, errors } = await openPage(browser);
    await sleep(1500);

    // S01 model
    const info = await page.evaluate(() => ({
      blade: window.__spike.bladeInfo(),
      scene: window.__spike.sceneInfo(),
      gpu: window.__spike.gpuTimerApi(),
      meshNames: window.__spike.scene.meshes.map((m) => m.name),
    }));
    const missing = REQUIRED_PARTS.filter((p) => !info.blade.nodes.includes(p));
    const foxLeft = info.meshNames.filter((n) => /fox|avocado/i.test(n));
    record(
      "S01",
      `BLADE GLB (${MODEL}) loaded: required parts, ${EXPECT.clips} clips, marked ${EXPECT.status}, no Fox/Avocado`,
      missing.length === 0 && info.blade.clips === EXPECT.clips && info.blade.assetStatus === EXPECT.status && foxLeft.length === 0 ? "PASS" : "FAIL",
      { asset: info.blade.asset, model: info.blade.model, assetStatus: info.blade.assetStatus, clips: info.blade.clips, extras: info.blade.extras, missing, foxLeft, animationGroups: info.scene.animationGroups.length },
    );
    record("S02", "I20 fix: engine.getGPUFrameTimeCounter registered (no TypeError)", info.gpu.getGPUFrameTimeCounter === "function" ? "PASS" : "FAIL", info.gpu);

    // S03 locomotion animation transitions (real keyboard)
    await page.evaluate(() => (window.__spike.teleport(-6, -12), (window.__spike.world.player.ch.yaw = Math.PI / 2)));
    await sleep(300);
    const seq = async (fn, ms) => {
      await page.evaluate(() => {
        window.__seq = [];
        window.__seqObs = window.__spike.scene.onAfterRenderObservable.add(() => {
          const c = window.__spike.blade.current;
          if (window.__seq[window.__seq.length - 1] !== c) window.__seq.push(c);
        });
      });
      await fn();
      await sleep(ms);
      return page.evaluate(() => {
        window.__spike.scene.onAfterRenderObservable.remove(window.__seqObs);
        return window.__seq;
      });
    };
    await page.focus("#renderCanvas");
    const runSeq = await seq(async () => {
      await page.keyboard.down("KeyW");
      await sleep(1200);
      await page.keyboard.up("KeyW");
    }, 1200);
    const jumpSeq = await seq(async () => {
      await page.keyboard.press("Space");
    }, 1800);
    const sub = (a, b) => {
      let i = 0;
      for (const x of a) if (x === b[i]) i++;
      return i === b.length;
    };
    record(
      "S03",
      "Animation transitions: Idle>Start>Run>Stop>Idle, Jump>Fall>Land>Idle (rendered clip)",
      sub(runSeq, ["Idle", "Start", "Run", "Stop", "Idle"]) && sub(jumpSeq, ["Jump", "Fall", "Land", "Idle"]) ? "PASS" : "FAIL",
      { runSeq, jumpSeq },
    );

    // S04 Babylon-space blade tips vs rig FK (validates glTF mirroring) + inside hit shape
    await nearDummy(page);
    await sleep(200);
    await page.evaluate(() => {
      const S = window.__spike;
      window.__tips = [];
      window.__tipObs = S.scene.onAfterRenderObservable.add(() => {
        const p = S.world.player;
        if (p.action !== "light" && p.action !== "heavy" && p.action !== "storm") return;
        if (S.blade.current !== p.anim.clip || p.anim.t < 0.05) return; // attack cross-fade completes at clip time 0.05 s
        const r = S.blade.root;
        const yaw = r.rotation.y;
        const c = Math.cos(yaw);
        const s = Math.sin(yaw);
        const out = {};
        for (const side of ["right", "left"]) {
          const w = S.tipWorld(side);
          const dx = w.x - r.position.x;
          const dz = w.z - r.position.z;
          out[side] = [dx * c - dz * s, w.y - r.position.y, dx * s + dz * c];
        }
        const fk = S.fkTips(p.anim.clip, p.anim.t);
        const err = Math.max(...["right", "left"].map((k) => Math.hypot(out[k][0] - fk[k][0], out[k][1] - fk[k][1], out[k][2] - fk[k][2])));
        window.__tips.push({ clip: p.anim.clip, t: p.anim.t, err, rx: out.right[0], rz: out.right[2] });
      });
    });
    for (let i = 0; i < 4; i++) {
      await page.keyboard.press("KeyJ");
      await sleep(260);
    }
    await waitIdle(page);
    const tips = await page.evaluate(() => {
      window.__spike.scene.onAfterRenderObservable.remove(window.__tipObs);
      return window.__tips;
    });
    const maxErr = Math.max(0, ...tips.map((x) => x.err));
    const clipsSeen = [...new Set(tips.map((x) => x.clip))];
    // L1 right blade must start on the character's right (+x) and finish on the left (-x): wrong mirroring flips this.
    const l1 = tips.filter((x) => x.clip === "Attack1");
    const mirrorOk = l1.length >= 2 && l1[0].rx > 0 && l1[l1.length - 1].rx < 0;
    record("S04", "Rendered blade tips equal rig FK in character space (glTF X-mirror verified)", tips.length >= 8 && maxErr < 0.02 && mirrorOk ? "PASS" : "FAIL", {
      samples: tips.length,
      maxErrM: Math.round(maxErr * 1e4) / 1e4,
      clipsSeen,
      l1FirstRightX: l1[0] && Math.round(l1[0].rx * 100) / 100,
      l1LastRightX: l1.length ? Math.round(l1[l1.length - 1].rx * 100) / 100 : null,
    });

    // S05 keyboard: 4-hit combo
    await nearDummy(page);
    await sleep(300);
    let t0 = await simTime(page);
    for (let i = 0; i < 4; i++) {
      await page.keyboard.press("KeyJ");
      await sleep(240);
    }
    await waitIdle(page);
    let ev = await events(page, t0);
    const swings = ev.filter((e) => e.type === "swing").map((e) => e.move);
    const hits = ev.filter((e) => e.type === "hit");
    record("S05", "PC keyboard J x4: L1>L2>L3>L4 combo, every swing hits once", swings.join(">") === "L1>L2>L3>L4" && hits.length === 4 && ev.some((e) => e.type === "combo4") ? "PASS" : "FAIL", {
      swings: swings.join(">"),
      damage: hits.map((h) => h.damage).join(","),
    });

    // S06 keyboard heavy (hold K)
    await nearDummy(page);
    await sleep(300);
    t0 = await simTime(page);
    await page.keyboard.down("KeyK");
    await sleep(700);
    await page.keyboard.up("KeyK");
    await waitIdle(page);
    ev = await events(page, t0);
    const rel = ev.find((e) => e.type === "heavyRelease");
    const hh = ev.filter((e) => e.type === "hit" && e.move === "HEAVY");
    record("S06", "PC keyboard K hold 0.7 s: charged heavy slash hits (30-50)", rel && rel.charge >= 0.35 && hh.length === 1 && hh[0].damage >= 30 && hh[0].damage <= 50 ? "PASS" : "FAIL", {
      charge: rel && Math.round(rel.charge * 1000) / 1000,
      damage: hh.map((h) => h.damage),
    });

    // S07 keyboard Storm Breaker + cooldown
    await nearDummy(page);
    await sleep(300);
    t0 = await simTime(page);
    await page.keyboard.press("KeyL");
    await waitEvent(page, "stormEnd", t0);
    await waitIdle(page);
    await page.keyboard.press("KeyL"); // on cooldown: must not start again
    await sleep(500);
    ev = await events(page, t0);
    const sEnd = ev.find((e) => e.type === "stormEnd");
    const sStarts = ev.filter((e) => e.type === "stormStart").length;
    const cd = await page.evaluate(() => window.__spike.world.player.stormCd);
    const hudStorm = await page.textContent("#cStorm");
    record("S07", "PC keyboard L: Storm Breaker multi-hit, then cooldown blocks re-cast, HUD shows cooldown", sStarts === 1 && sEnd && sEnd.hits >= 4 && cd > 0 && /s$/.test(hudStorm) ? "PASS" : "FAIL", {
      starts: sStarts,
      hits: sEnd && sEnd.hits,
      cooldownLeftS: Math.round(cd * 10) / 10,
      hud: hudStorm,
    });

    // S08 keyboard dash
    await page.evaluate(() => (window.__spike.teleport(-6, -12), (window.__spike.world.player.ch.yaw = Math.PI / 2)));
    await sleep(300);
    const p0 = await page.evaluate(() => ({ x: window.__spike.world.player.ch.x, z: window.__spike.world.player.ch.z }));
    t0 = await simTime(page);
    await page.keyboard.press("ShiftLeft");
    await waitEvent(page, "dash", t0);
    await waitIdle(page);
    ev = await events(page, t0);
    const p1 = await page.evaluate(() => ({ x: window.__spike.world.player.ch.x, z: window.__spike.world.player.ch.z }));
    const dashM = Math.hypot(p1.x - p0.x, p1.z - p0.z);
    record("S08", "PC Shift: dash event, distance ~3.65 m", ev.some((e) => e.type === "dash") && Math.abs(dashM - 3.65) < 0.05 ? "PASS" : "FAIL", { dashM: Math.round(dashM * 1000) / 1000 });

    // S09 mouse: left click attack, right hold heavy
    await nearDummy(page);
    await sleep(300);
    t0 = await simTime(page);
    const box = await page.locator("#renderCanvas").boundingBox();
    await page.mouse.move(box.x + box.width * 0.6, box.y + box.height * 0.5);
    await page.mouse.down({ button: "left" });
    await page.mouse.up({ button: "left" });
    await waitIdle(page);
    await page.mouse.down({ button: "right" });
    await sleep(600);
    await page.mouse.up({ button: "right" });
    await waitIdle(page);
    ev = await events(page, t0);
    record("S09", "PC mouse: left click = attack, right hold = heavy", ev.some((e) => e.type === "swing" && e.move === "L1") && ev.some((e) => e.type === "heavyRelease") ? "PASS" : "FAIL", {
      types: [...new Set(ev.map((e) => e.type))],
    });

    // S10 live 30Hz switch: combat still deterministic
    await page.evaluate(() => window.__spike.setHz(30));
    await nearDummy(page);
    await sleep(400);
    t0 = await simTime(page);
    for (let i = 0; i < 4; i++) {
      await page.keyboard.press("KeyJ");
      await sleep(240);
    }
    await waitIdle(page);
    ev = await events(page, t0);
    const steps30 = await page.evaluate(() => window.__spike.metrics.samples.slice(-1)[0].simSteps);
    await page.evaluate(() => window.__spike.setHz(60));
    const sw30 = ev.filter((e) => e.type === "swing").map((e) => e.move).join(">");
    const dmg30 = ev.filter((e) => e.type === "hit").map((e) => e.damage).join(",");
    record("S10", "Runtime 30Hz: same combo result (L1>L2>L3>L4, 10,10,14,22)", sw30 === "L1>L2>L3>L4" && dmg30 === "10,10,14,22" ? "PASS" : "FAIL", { swings: sw30, damage: dmg30, simStepsLastSec: steps30 });

    // S11 in-page suite (same code as the Android panel)
    await page.evaluate(() => window.__spike.verify.runAuto());
    const rep = await page.evaluate(() => window.__spike.verify.buildReport());
    const fails = rep.auto.results.filter((r) => r.status !== "PASS").map((r) => r.id);
    const cbt = rep.auto.results.filter((r) => r.group === "CBT");
    record("S11", "In-page suite incl. CBT combat rows (same code as Android panel)", fails.length === 0 && cbt.length === 19 && cbt.some((r) => r.id === "K11" && r.status === "PASS") ? "PASS" : "FAIL", { summary: rep.auto.summary, cbtRows: cbt.length, fails, schema: rep.schema });
    for (const r of rep.auto.results) results.push({ id: `S11.${r.id}`, name: r.name, status: r.status, evidence: r.measured });
    record("S12", "Storage self-test 13 cases", rep.auto.selfTest.length === 13 && rep.auto.selfTest.every((c) => c.pass) ? "PASS" : "FAIL", { pass: rep.auto.selfTest.filter((c) => c.pass).length });
    fs.writeFileSync(path.join(OUT, "pc-report.json"), JSON.stringify(rep, null, 2));

    // S13 save / load
    await page.evaluate(() => window.__spike.teleport(-8, -4));
    await sleep(200);
    const saved = await page.evaluate(async () => {
      const r = await window.__spike.saveNow();
      const c = window.__spike.world.player.ch;
      return { ok: r.ok, x: c.x, z: c.z };
    });
    await page.evaluate(() => window.__spike.teleport(2, 8));
    const loaded = await page.evaluate(async () => {
      const r = await window.__spike.loadNow();
      const c = window.__spike.world.player.ch;
      return { status: r.status, x: c.x, z: c.z };
    });
    const dErr = Math.hypot(saved.x - loaded.x, saved.z - loaded.z);
    record("S13", "Save then Load restores BLADE position", saved.ok && loaded.status === "ok" && dErr < 1e-6 ? "PASS" : "FAIL", { saved, loaded, errM: dErr });

    // S14 combat screenshot (Storm Breaker) + performance sample
    await nearDummy(page);
    await page.evaluate(() => (window.__spike.world.player.stormCd = 0));
    await sleep(300);
    await page.keyboard.press("KeyL");
    await sleep(700);
    await page.screenshot({ path: path.join(OUT, "pc-storm.png") });
    await waitIdle(page);
    await page.keyboard.press("KeyJ");
    await sleep(150);
    await page.screenshot({ path: path.join(OUT, "pc-attack.png") });
    await sleep(2500);
    const samples = await page.evaluate(() => window.__spike.metrics.samples.slice(-3));
    const last = samples[samples.length - 1];
    record("S14", "Performance sample (SwiftShader software GPU; not representative)", "INFO", { fps: last.fps, drawCalls: last.drawCalls, activeTriangles: last.activeTriangles, simStepCostMsAvg: last.simStepCostMsAvg });
    const pen = await page.evaluate(() => window.__spike.maxPenetration);
    const tp = await page.evaluate(() => ({ ...window.__spike.tp }));
    record("S15", "Monitors: wall penetration <= 1 mm, no teleport step during PC session", pen <= 0.001 && tp.teleportSteps === 0 ? "PASS" : "FAIL", { maxPenetrationM: pen, teleportSteps: tp.teleportSteps, maxStepMoveM: Math.round(tp.maxStepMoveM * 1000) / 1000 });
    // ---------------- STEP 2.6 N1-N7
    /** Lowest point of the rendered player (skinned: skeleton applied) minus the character origin y. */
    const feet = () =>
      page.evaluate(() => {
        const S = window.__spike;
        const root = S.scene.getTransformNodeByName("bladePlayer");
        let minY = Infinity;
        for (const m of root.getChildMeshes(false)) {
          if (!m.isEnabled() || m.getTotalVertices() === 0) continue;
          m.computeWorldMatrix(true);
          if (m.skeleton) m.refreshBoundingInfo({ applySkeleton: true, applyMorph: false });
          else m.refreshBoundingInfo();
          minY = Math.min(minY, m.getBoundingInfo().boundingBox.minimumWorld.y);
        }
        return { dy: minY - S.character.y, grounded: S.character.grounded, clip: S.world.player.anim.clip };
      });
    await page.evaluate(() => {
      const S = window.__spike;
      for (const d of S.world.targets) if (d.kind === "drone") Object.assign(d, { alive: false, respawnT: 1e9, pulseT: 0 });
      S.teleport(-6, -12);
    });
    await sleep(1200);
    const f0 = await feet();
    record("N1", "Feet on the ground in Idle (lowest rendered point - character y, |d| <= 0.03 m)", f0.grounded && Math.abs(f0.dy) <= 0.03 ? "PASS" : "FAIL", f0);
    // N2: vertical jump in place on flat ground; ground y = character y before the jump (x/z must not change).
    const g0 = await page.evaluate(() => ({ y: window.__spike.character.y, x: window.__spike.character.x, z: window.__spike.character.z }));
    const jumpSamples = [];
    await page.keyboard.down("Space");
    await sleep(120);
    await page.keyboard.up("Space");
    for (let i = 0; i < 40; i++) {
      const f = await feet();
      const c = await page.evaluate(() => ({ y: window.__spike.character.y, x: window.__spike.character.x, z: window.__spike.character.z }));
      jumpSamples.push({ ...f, aboveGround: f.dy + c.y - g0.y, drift: Math.hypot(c.x - g0.x, c.z - g0.z) });
      await sleep(40);
    }
    await sleep(800);
    const fLand = await feet();
    const airborne = jumpSamples.filter((x) => !x.grounded);
    const minGround = Math.min(...airborne.map((x) => x.aboveGround));
    const minAir = Math.min(...airborne.map((x) => x.dy));
    record("N2", "Jump / land: lowest rendered point never below the ground (>= -0.03 m) in the air; feet on ground after landing (|d| <= 0.03 m)", airborne.length >= 3 && minGround >= -0.03 && Math.max(...jumpSamples.map((x) => x.drift)) < 0.01 && fLand.grounded && Math.abs(fLand.dy) <= 0.03 ? "PASS" : "FAIL", {
      airborneSamples: airborne.length,
      minAboveGroundM: Math.round(minGround * 1000) / 1000,
      clips: [...new Set(jumpSamples.map((x) => x.clip))].join(","),
      afterLand: fLand,
    });
    record("N2b", "Finding: lowest point relative to the character origin in the air (Jump clip takeoff foot pitch; same clip on both models)", "INFO", { minAirDyM: Math.round(minAir * 1000) / 1000 });
    // N3 attack: expression and drawn blades during the swing
    await nearDummy(page);
    await sleep(400);
    const presDuring = [];
    await page.keyboard.press("j");
    for (let i = 0; i < 12; i++) {
      presDuring.push(await page.evaluate(() => ({ action: window.__spike.world.player.action, p: window.__spike.bladeInfo().presentation })));
      await sleep(25);
    }
    await page.screenshot({ path: path.join(OUT, "ingame-attack.png") });
    const inLight = presDuring.filter((x) => x.action === "light");
    record("N3", "Attack: expression Attack and blades drawn (1) during every sampled light-attack frame", inLight.length >= 2 && inLight.every((x) => x.p && x.p.expression === "Attack" && x.p.drawn === 1) ? "PASS" : "FAIL", {
      samples: inLight.length,
      seen: [...new Set(inLight.map((x) => `${x.p && x.p.expression}/${x.p && x.p.drawn}`))].join(","),
    });
    await waitIdle(page);
    // N4 Victory presentation after a kill (final model has the clip; blockout must never show it)
    const tKill = await simTime(page);
    await page.evaluate(() => (window.__spike.world.targets.find((x) => x.id === "dummy_a").hp = 1));
    await page.keyboard.press("j");
    await waitEvent(page, "kill", tKill);
    let vic = null;
    for (let i = 0; i < 60 && !vic; i++) {
      const p = await page.evaluate(() => window.__spike.bladeInfo().presentation);
      if (p && p.override === "Victory") vic = p;
      await sleep(50);
    }
    if (vic) await page.screenshot({ path: path.join(OUT, "ingame-victory.png") });
    if (MODEL === "blockout") record("N4", "Blockout: no Victory override (clip absent), simulation clips only", vic === null ? "PASS" : "FAIL", { vic });
    else record("N4", "Victory presentation plays after a kill once idle (render-only)", vic && vic.expression === "Victory" ? "PASS" : "FAIL", { vic });
    // N5 blades retract after calm (no target within 6 m)
    await page.evaluate(() => {
      const S = window.__spike;
      S.teleport(-6, -12);
    });
    let calm = null;
    for (let i = 0; i < 60; i++) {
      calm = await page.evaluate(() => ({ p: window.__spike.bladeInfo().presentation, nearest: Math.min(...window.__spike.world.targets.filter((t) => t.alive).map((t) => Math.hypot(t.x - window.__spike.character.x, t.z - window.__spike.character.z))) }));
      if (calm.p && calm.p.drawn === 0) break;
      await sleep(250);
    }
    record("N5", "Blades retract (drawn 0) after the calm time away from targets; expression back to Idle", calm.p && calm.p.drawn === 0 && calm.p.expression === "Idle" ? "PASS" : "FAIL", calm);
    await page.screenshot({ path: path.join(OUT, "ingame-calm.png") });
    // N6 in-game screenshots near the training dummies (quarter view)
    await nearDummy(page);
    await sleep(600);
    await page.screenshot({ path: path.join(OUT, "ingame-idle-near-dummy.png") });
    const tSt = await simTime(page);
    await page.keyboard.press("l");
    await waitEvent(page, "stormStart", tSt);
    await sleep(450);
    await page.screenshot({ path: path.join(OUT, "ingame-storm.png") });
    await waitIdle(page);
    record("N6", "In-game screenshots saved (idle, attack, storm, calm, victory if any)", "INFO", { files: fs.readdirSync(OUT).filter((f) => f.startsWith("ingame-")) });
    const perf = await page.evaluate(() => {
      const S = window.__spike;
      const root = S.scene.getTransformNodeByName("bladePlayer");
      const ms = root.getChildMeshes(false).filter((m) => m.getTotalVertices() > 0);
      return { playerMeshes: ms.length, playerTriangles: ms.reduce((a, m) => a + (m.getTotalIndices() / 3) | 0, 0), skinned: ms.filter((m) => !!m.skeleton).length, morph: ms.filter((m) => !!m.morphTargetManager).length, last: S.metrics.samples.slice(-1)[0] };
    });
    record("N7", "Player mesh / triangle / draw-call sample (SwiftShader; INFO, not an Android measurement)", "INFO", { ...perf, last: perf.last && { fps: perf.last.fps, drawCalls: perf.last.drawCalls, activeTriangles: perf.last.activeTriangles } });

    record("S16", "No page errors during PC session", errors.length === 0 ? "PASS" : "FAIL", { errors });
    await context.close();
  }

  // ------------------------------------------------ Android EMULATION (Pixel 7)
  {
    const dev = devices["Pixel 7"];
    const { context, page, errors } = await openPage(browser, "dpr=0.5", { ...dev });
    const cdp = await context.newCDPSession(page);
    await sleep(1500);
    const lbl = "[Emulated Pixel 7]";
    const rect = (sel) =>
      page.evaluate((s) => {
        const el = document.querySelector(s);
        if (!el) return null;
        const r = el.getBoundingClientRect();
        return { x: r.x, y: r.y, w: r.width, h: r.height, cx: r.x + r.width / 2, cy: r.y + r.height / 2 };
      }, sel);
    const layoutCheck = async (tag) => {
      const sels = ["[data-testid=btn-attack]", "[data-testid=btn-heavy]", "[data-testid=btn-skill]", "[data-testid=btn-dash]", "[data-testid=jump-btn]", "#combatHud", "#hud", "[data-testid=joy-zone]"];
      const rs = {};
      for (const s of sels) rs[s] = await rect(s);
      const vp = page.viewportSize();
      const overlaps = [];
      const ov = (a, b) => a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
      const keys = Object.keys(rs);
      for (let i = 0; i < keys.length; i++)
        for (let j = i + 1; j < keys.length; j++) {
          const a = rs[keys[i]];
          const b = rs[keys[j]];
          if (a && b && ov(a, b)) overlaps.push(`${keys[i]} x ${keys[j]}`);
        }
      const offscreen = keys.filter((k) => rs[k] && (rs[k].x < 0 || rs[k].y < 0 || rs[k].x + rs[k].w > vp.width + 0.5 || rs[k].y + rs[k].h > vp.height + 0.5));
      return { tag, viewport: vp, overlaps, offscreen };
    };
    const lp = await layoutCheck("portrait");
    await page.screenshot({ path: path.join(OUT, "pixel7-emulated-portrait.png") });
    const pt = (x, y, id) => ({ x, y, id, radiusX: 4, radiusY: 4, force: 1 });
    const T = (type, pts) => cdp.send("Input.dispatchTouchEvent", { type, touchPoints: pts });
    const tap = async (c, id, holdMs = 0) => {
      await T("touchStart", [pt(c.cx, c.cy, id)]);
      if (holdMs) await sleep(holdMs);
      await T("touchEnd", []);
    };
    const B = () => page.evaluate(() => Object.fromEntries(window.__spike.verify.blade.items.map((i) => [i.id, { status: i.status, evidence: i.evidence }])));

    await nearDummy(page);
    await sleep(400);
    const bAtk = await rect("[data-testid=btn-attack]");
    const bHeavy = await rect("[data-testid=btn-heavy]");
    const bSkill = await rect("[data-testid=btn-skill]");
    const bDash = await rect("[data-testid=btn-dash]");
    // B1 touch combo
    const tB1 = await simTime(page);
    for (let i = 0; i < 4; i++) {
      await tap(bAtk, 10 + i);
      await sleep(240);
    }
    await waitEvent(page, "swing", tB1);
    await waitIdle(page);
    const b1Swings = (await events(page, tB1)).filter((e) => e.type === "swing").map((e) => e.move).join(">");
    // B2 heavy hold
    await nearDummy(page);
    await sleep(300);
    await tap(bHeavy, 20, 550);
    await waitIdle(page);
    // B3 storm
    await nearDummy(page);
    await sleep(300);
    await tap(bSkill, 30);
    await waitIdle(page);
    await sleep(300);
    await page.screenshot({ path: path.join(OUT, "pixel7-emulated-after-storm.png") });
    // B4 dash while moving (joystick held)
    await page.evaluate(() => (window.__spike.teleport(-6, -12), (window.__spike.world.player.ch.yaw = Math.PI / 2)));
    await sleep(300);
    const vp = page.viewportSize();
    const sx = 80;
    const sy = vp.height - 170;
    await T("touchStart", [pt(sx, sy, 40)]);
    for (let i = 1; i <= 5; i++) {
      await T("touchMove", [pt(sx, sy - 12 * i, 40)]);
      await sleep(30);
    }
    await sleep(400);
    await T("touchStart", [pt(sx, sy - 60, 40), pt(bDash.cx, bDash.cy, 41)]);
    await sleep(50);
    await T("touchMove", [pt(sx, sy - 60, 40)]);
    await sleep(600);
    // B5 attack while joystick held (multitouch)
    await T("touchStart", [pt(sx, sy - 60, 40), pt(bAtk.cx, bAtk.cy, 42)]);
    await sleep(50);
    await T("touchMove", [pt(sx, sy - 60, 40)]);
    await sleep(500);
    await T("touchEnd", []);
    await waitIdle(page);
    await sleep(400);
    const b = await B();
    for (const id of ["B1", "B2", "B3", "B4", "B5", "B6"]) record(`A.${id}`, `${lbl} ${id}`, b[id].status === "PASS" ? "PASS (emulated)" : "FAIL", id === "B1" ? { ...b[id].evidence, swings: b1Swings } : b[id].evidence);
    const touchStats = await page.evaluate(() => ({ ...window.__spike.touch.stats }));

    // Layout in landscape
    await page.setViewportSize({ width: vp.height, height: vp.width });
    await sleep(1500);
    const ll = await layoutCheck("landscape");
    await page.screenshot({ path: path.join(OUT, "pixel7-emulated-landscape.png") });
    record("A.L1", `${lbl} Touch buttons / HUD / joystick zone do not overlap and stay on screen (portrait + landscape)`, [lp, ll].every((l) => l.overlaps.length === 0 && l.offscreen.length === 0) ? "PASS (emulated)" : "FAIL", { portrait: lp, landscape: ll });

    // Re-entry: B results persist, M7b via panel button (real reload)
    await page.click("#btnVerify");
    await sleep(300);
    await page.screenshot({ path: path.join(OUT, "pixel7-emulated-verify-panel.png") });
    await Promise.all([page.waitForNavigation({ timeout: 60000 }), page.click("[data-act=reentry]")]);
    await page.waitForFunction(() => window.__spike && window.__spike.ready, null, { timeout: 120000 });
    await sleep(800);
    const after = await page.evaluate(() => ({
      M7b: window.__spike.verify.tracker.get("M7b"),
      B: window.__spike.verify.blade.items.map((i) => i.status),
    }));
    record("A.R1", `${lbl} Re-entry after reload: position restored (M7b), B1-B6 results persisted`, after.M7b.status === "PASS" && after.B.every((s) => s === "PASS") ? "PASS (emulated)" : "FAIL", { M7b: after.M7b.evidence, B: after.B });
    record("A.E1", `${lbl} No page errors`, errors.length === 0 ? "PASS" : "FAIL", { errors, touchStats });
    await context.close();
  }

  // ------------------------------------------------ STEP 2.5 additions (emulation; not a real-device result)
  {
    const dev = devices["Pixel 7"];
    const { context, page, errors } = await openPage(browser, "dpr=0.5", { ...dev });
    await sleep(1500);
    const lbl = "[Emulated touch]";
    // X1: the viewports reported by the Android device (resize events) plus common phone sizes.
    const vps = [[640, 317], [640, 269], [411, 731], [412, 892], [892, 412], [915, 412], [360, 640], [740, 360]];
    const lay = [];
    for (const [w, h] of vps) {
      await page.setViewportSize({ width: w, height: h });
      await sleep(700);
      const s = await page.evaluate(() => window.__spike.device.measureLayout());
      lay.push({ viewport: s.viewport, overlaps: s.overlaps, offscreen: s.offscreen, minTouchPx: s.minTouchPx });
      if ((w === 640 && h === 269) || (w === 640 && h === 317)) await page.screenshot({ path: path.join(OUT, `layout-${w}x${h}-emulated.png`) });
    }
    const d1 = await page.evaluate(() => window.__spike.device.get("D1"));
    record("X1", `${lbl} D1 layout: no overlap / off-screen, touch >= 44 px at Android report viewports 640x317, 640x269 and 6 more`, lay.every((l) => !l.overlaps.length && !l.offscreen.length && l.minTouchPx >= 44) && d1.status === "PASS" ? "PASS (emulated)" : "FAIL", { layouts: lay, D1: d1.status });

    // X2: player visibility while moving and fighting (portrait and low landscape).
    const vis = [];
    for (const [w, h] of [[412, 892], [640, 269]]) {
      await page.setViewportSize({ width: w, height: h });
      await sleep(600);
      await page.evaluate(() => {
        const S = window.__spike;
        Object.assign(S.device.vis, { samples: 0, offscreen: 0, underUi: 0, behindCamera: 0, worst: null });
        S.verifyApp.setAutoWalk(true);
        window.__visT = setInterval(() => S.device.sampleVisibility(), 100);
        window.__atkT = setInterval(() => S.input.pressAction("attack"), 700);
      });
      await sleep(15000);
      const v = await page.evaluate(() => {
        clearInterval(window.__visT);
        clearInterval(window.__atkT);
        window.__spike.verifyApp.setAutoWalk(false);
        return { ...window.__spike.device.vis };
      });
      vis.push({ viewport: `${w}x${h}`, ...v });
      await page.screenshot({ path: path.join(OUT, `visibility-${w}x${h}-emulated.png`) });
    }
    record("X2", `${lbl} D2 visibility: player head/feet on screen and not under UI (15 s walk + attacks, 2 viewports)`, vis.every((v) => v.samples >= 120 && v.offscreen + v.underUi + v.behindCamera === 0) ? "PASS (emulated)" : "FAIL", { vis });

    // X3: K11 detail from the in-page suite (same code as the Android panel).
    const k11 = await page.evaluate(() => {
      const r = window.__spike.verify.buildReport();
      return r;
    });
    record("X3", "Report schema STEP 2.5 includes device section", k11.schema === "livingcore-step2.5-verify/1" && !!k11.device && k11.manual.some((m) => m.id === "D3") ? "PASS" : "FAIL", { schema: k11.schema, deviceKeys: Object.keys(k11.device || {}), manualIds: k11.manual.map((m) => m.id).join(",") });
    record("X5", `${lbl} No page errors`, errors.length === 0 ? "PASS" : "FAIL", { errors });
    await context.close();
  }

  // X4: 10 minute soak (D3) on this PC, headless SwiftShader. Not an Android result.
  if (SOAK) {
    const { context, page, errors } = await openPage(browser);
    await sleep(1500);
    await page.evaluate(() => {
      const S = window.__spike;
      S.device.startSoak(performance.now());
      S.verifyApp.setAutoWalk(true);
      window.__atkT = setInterval(() => S.input.pressAction("attack"), 900);
      window.__skT = setInterval(() => S.input.pressAction("skill"), 9000);
    });
    const t0 = Date.now();
    while (await page.evaluate(() => window.__spike.device.soakRunning)) {
      if (Date.now() - t0 > 13 * 60 * 1000) break;
      await sleep(10000);
    }
    const d3 = await page.evaluate(() => window.__spike.device.get("D3"));
    record("X4", "D3 10 min soak on PC headless (SwiftShader; not Android)", d3.status === "PASS" ? "PASS (PC headless)" : d3.status === "FAIL" ? "FAIL" : "INFO", { D3: d3, errors });
    await context.close();
  }

  await browser.close();
  const summary = results.reduce((a, r) => ((a[r.status] = (a[r.status] || 0) + 1), a), {});
  fs.writeFileSync(path.join(OUT, "results.json"), JSON.stringify({ base: BASE, at: new Date().toISOString(), summary, results }, null, 2));
  console.log("SUMMARY", JSON.stringify(summary));
  process.exitCode = results.some((r) => r.status === "FAIL") ? 1 : 0;
}

main().catch((e) => {
  console.error(e);
  process.exitCode = 2;
});
