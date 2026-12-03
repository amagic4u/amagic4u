/**
 * STEP 1 supplement verification (headless Chromium, Playwright library).
 * Usage: node tests/e2e/run-e2e-supplement.cjs [baseUrl]
 *
 * Runs the SAME in-page verification code the tester uses on Android ("검증" panel),
 * then drives the Android manual checklist with mobile EMULATION (CDP touch events,
 * emulated visibility, viewport rotation, real page reload). Emulated results are labelled.
 * Software GPU (SwiftShader): frame-rate numbers are not representative of real hardware.
 */
const { chromium, devices } = require("playwright");
const fs = require("fs");
const path = require("path");

const BASE = (process.argv.find((a) => a.startsWith("http")) || "http://localhost:4173/").replace(/\/?$/, "/");
const OUT = path.join(__dirname, "results", "supplement");
fs.mkdirSync(OUT, { recursive: true });
const results = [];
const record = (id, name, status, evidence) => {
  results.push({ id, name, status, evidence });
  console.log(`[${status}] ${id} ${name} :: ${JSON.stringify(evidence).slice(0, 500)}`);
};
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function openPage(browser, query = "", ctxOpts = {}) {
  const context = await browser.newContext({ viewport: { width: 480, height: 270 }, ...ctxOpts });
  const page = await context.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(String(e)));
  page.on("console", (m) => m.type() === "error" && errors.push(m.text()));
  await page.goto(BASE + (query ? `?${query}` : ""));
  await page.waitForFunction(() => window.__spike && (window.__spike.ready || window.__spike.fatal), null, { timeout: 90000 });
  const fatal = await page.evaluate(() => window.__spike.fatal || null);
  if (fatal) throw new Error(`fatal: ${fatal}`);
  return { context, page, errors };
}
const manual = (page) => page.evaluate(() => Object.fromEntries(window.__spike.verify.tracker.items.map((i) => [i.id, { status: i.status, evidence: i.evidence }])));

async function main() {
  const browser = await chromium.launch();
  const version = browser.version();
  console.log("Chromium", version, "base", BASE);

  // ------------------------------------------------ P01 in-page automatic suite (PC)
  {
    const { context, page, errors } = await openPage(browser);
    await sleep(2000);
    await page.evaluate(() => window.__spike.verify.runAuto());
    const rep = await page.evaluate(() => window.__spike.verify.buildReport());
    const a = rep.auto;
    const fails = a.results.filter((r) => r.status !== "PASS").map((r) => r.id);
    record("P01", "In-page scenario suite (SIM/CHR/HZ, same code as Android panel)", fails.length === 0 ? "PASS" : "FAIL", { summary: a.summary, fails });
    for (const r of a.results) results.push({ id: `P01.${r.id}`, name: r.name, status: r.status, evidence: r.measured });
    record("P02", "Live runtime 60/30Hz switch (R01)", a.live.status, a.live.measured);
    const st = a.selfTest;
    record("P03", "Storage self-test in page (13 cases)", st.length === 13 && st.every((c) => c.pass) ? "PASS" : "FAIL", { cases: st.map((c) => `${c.pass ? "PASS" : "FAIL"} ${c.name}`) });
    const json = JSON.stringify(rep);
    record("P04", "Report JSON valid and below db document limit (256 KiB)", json.length < 256 * 1024 ? "PASS" : "FAIL", { bytes: json.length });
    const send = await page.evaluate(() => window.__spike.verify.sendReport());
    record("P05", "Report send without Artifact viewer falls back (no crash)", /전송 기능 없음/.test(send) ? "PASS" : "FAIL", { message: send });
    record("P06", "No page errors during P01-P05", errors.length === 0 ? "PASS" : "FAIL", { errors });
    fs.writeFileSync(path.join(OUT, "pc-report.json"), JSON.stringify(rep, null, 2));
    await context.close();
  }

  // ------------------------------------------------ P10 HUD separation + HUD 60/30Hz button (no reload)
  {
    const { context, page, errors } = await openPage(browser);
    // Measure after asset loading finished (Avocado decode causes start-up hitches).
    await page.waitForFunction(() => window.__spike.propsLoaded > 0, null, { timeout: 90000 });
    await sleep(3000);
    await page.evaluate(() => (window.__noReloadMarker = 1));
    const hud60 = await page.textContent("#hudText");
    const before = await page.evaluate(() => window.__spike.frameStats.window(2000));
    await page.click("#btnHz");
    await sleep(3000);
    const after = await page.evaluate(() => ({ w: window.__spike.frameStats.window(2000), marker: window.__noReloadMarker, hz: window.__spike.config.hz, rateChanges: window.__spike.loop.stats.rateChanges }));
    await sleep(1100);
    const hud30 = await page.textContent("#hudText");
    const ok = /^Render /m.test(hud60) && /^Sim +60Hz/m.test(hud60) && /^Sim +30Hz/m.test(hud30) && after.marker === 1 && after.hz === 30 && Math.abs(after.w.simStepsPerSec - 30) <= 1 && Math.abs(before.simStepsPerSec - 60) <= 2;
    record("P10", "HUD shows render FPS and sim rate separately; 60/30Hz button switches without reload", ok ? "PASS" : "FAIL", { hud60: hud60.split("\n").slice(0, 3), hud30: hud30.split("\n").slice(0, 3), stepsPerSec60: before.simStepsPerSec, renderFps60: before.fps, stepsPerSec30: after.w.simStepsPerSec, renderFps30: after.w.fps, reloaded: after.marker !== 1, rateChanges: after.rateChanges, errors });
    await context.close();
  }

  // ------------------------------------------------ P20 Save / Load / Storage test buttons (UI clicks)
  {
    const { context, page, errors } = await openPage(browser);
    await sleep(1500);
    await page.evaluate(() => window.__spike.teleport(-2, -14));
    await sleep(400);
    const saved = await page.evaluate(() => ({ x: window.__spike.character.x, z: window.__spike.character.z }));
    await page.click("#btnSave");
    await page.waitForFunction(() => /"ok":true|"ok":false|error/.test(document.getElementById("hudStatus").textContent), null, { timeout: 15000 });
    const saveStatus = await page.textContent("#hudStatus");
    await page.evaluate(() => window.__spike.teleport(5, 5));
    await sleep(300);
    await page.click("#btnLoad");
    await page.waitForFunction(() => /status/.test(document.getElementById("hudStatus").textContent), null, { timeout: 15000 });
    const loadStatus = await page.textContent("#hudStatus");
    const loaded = await page.evaluate(() => ({ x: window.__spike.character.x, z: window.__spike.character.z }));
    await page.click("#btnSelfTest");
    await page.waitForFunction(() => /PASS/.test(document.getElementById("hudStatus").textContent), null, { timeout: 30000 });
    const selfStatus = await page.textContent("#hudStatus");
    const log = await page.evaluate(() => window.__spike.verify.buildReport().storageLog);
    record("P20", "Save button: normal save", /"ok":true/.test(saveStatus) ? "PASS" : "FAIL", { status: saveStatus.slice(0, 200) });
    record("P21", "Load button: normal load restores saved position", /status\W+ok/.test(loadStatus) && Math.abs(loaded.x - saved.x) < 0.05 && Math.abs(loaded.z - saved.z) < 0.05 ? "PASS" : "FAIL", { saved, loaded, status: loadStatus.slice(0, 160) });
    record("P22", "Storage test button: 13/13", /^"?13\/13 PASS/.test(selfStatus) ? "PASS" : "FAIL", { status: selfStatus });
    record("P23", "Button runs recorded in verification log", log.length >= 3 && ["Save", "Load", "Storage test"].every((a) => log.some((l) => l.action === a)) ? "PASS" : "FAIL", { log: log.map((l) => `${l.action}:${l.ok}`), errors });
    await context.close();
  }

  // ------------------------------------------------ P30 Android checklist with mobile emulation
  {
    const dev = devices["Pixel 7"];
    // dpr=0.5 lowers the software-rendered resolution so emulated touches arrive at a realistic pace.
    const { context, page, errors } = await openPage(browser, "dpr=0.5", { ...dev });
    const cdp = await context.newCDPSession(page);
    await page.waitForFunction(() => window.__spike.propsLoaded > 0, null, { timeout: 90000 });
    await sleep(1500);
    await page.evaluate(() => window.__spike.teleport(-2, -14));
    await sleep(500);
    const vp = page.viewportSize();
    const jb = await page.evaluate(() => {
      const r = document.querySelector(".jump-btn").getBoundingClientRect();
      return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
    });
    const pt = (x, y, id) => ({ x, y, id, radiusX: 4, radiusY: 4, force: 1 });
    const T = (type, pts) => cdp.send("Input.dispatchTouchEvent", { type, touchPoints: pts });
    const sx = 90;
    const sy = vp.height - 160;

    // M1 + M2 + M3: drag up (forward), jump with 2nd finger, turn right mid-air.
    await T("touchStart", [pt(sx, sy, 1)]);
    for (let i = 1; i <= 6; i++) {
      await T("touchMove", [pt(sx, sy - 12 * i, 1)]);
      await sleep(30);
    }
    await sleep(900);
    await T("touchStart", [pt(sx, sy - 72, 1), pt(jb.x, jb.y, 2)]);
    await sleep(60);
    // CDP: a point missing from the list is released. touchEnd would release every finger.
    await T("touchMove", [pt(sx, sy - 72, 1)]); // finger 2 lifts, joystick finger stays
    await sleep(40);
    await T("touchMove", [pt(sx + 72, sy, 1)]); // joystick now points right (90 deg turn) while airborne
    await sleep(900);
    await T("touchEnd", []);
    await sleep(600);
    const m123 = await manual(page);

    // M4: 10 rapid taps on JUMP (120 ms apart).
    const tapT0 = Date.now();
    for (let i = 0; i < 10; i++) {
      await T("touchStart", [pt(jb.x, jb.y, 3)]);
      await T("touchEnd", []);
    }
    const tapMs = Date.now() - tapT0;
    await sleep(1200);
    // M5: drag out of the joystick zone (to the right half) and back, then release.
    await T("touchStart", [pt(sx, sy, 4)]);
    for (const x of [sx + 30, sx + 60, vp.width * 0.5 + 40, vp.width * 0.5 + 80, vp.width * 0.5 + 40, sx + 60, sx + 20]) {
      await T("touchMove", [pt(x, sy - 10, 4)]);
      await sleep(60);
    }
    await T("touchEnd", []);
    await sleep(500);
    // M6: background (emulated visibility, headless keeps rAF running).
    await page.evaluate(() => {
      Object.defineProperty(document, "visibilityState", { configurable: true, get: () => "hidden" });
      document.dispatchEvent(new Event("visibilitychange"));
    });
    await sleep(1500);
    await page.evaluate(() => {
      Object.defineProperty(document, "visibilityState", { configurable: true, get: () => "visible" });
      document.dispatchEvent(new Event("visibilitychange"));
    });
    await sleep(800);
    // M7a: rotation (portrait -> landscape viewport).
    await page.setViewportSize({ width: vp.height, height: vp.width });
    await sleep(2500);
    const mid = await manual(page);
    await page.screenshot({ path: path.join(OUT, "pixel7-emulated-landscape.png") });
    // M7b: re-entry via the panel button (save + reload).
    await page.click("#btnVerify");
    await sleep(300);
    await page.screenshot({ path: path.join(OUT, "pixel7-emulated-verify-panel.png") });
    await Promise.all([page.waitForNavigation({ timeout: 30000 }), page.click("[data-act=reentry]")]);
    await page.waitForFunction(() => window.__spike && window.__spike.ready, null, { timeout: 90000 });
    await sleep(800);
    const fin = await manual(page);
    const touchStats = await page.evaluate(() => ({ ...window.__spike.touch.stats }));
    const lbl = "[Emulated Pixel 7]";
    for (const id of ["M1", "M2", "M3", "M4", "M5", "M6", "M7a"]) {
      const src = ["M1", "M2", "M3"].includes(id) ? m123 : mid;
      record(`P30.${id}`, `${lbl} ${id}`, src[id].status === "PASS" ? "PASS (emulated)" : "FAIL", id === "M4" ? { ...src[id].evidence, cdpTapLoopMs: tapMs } : src[id].evidence);
    }
    record("P30.M7b", `${lbl} M7b re-entry (real reload)`, fin.M7b.status === "PASS" ? "PASS (emulated)" : "FAIL", fin.M7b.evidence);
    const persisted = ["M1", "M2", "M3", "M4", "M5", "M6", "M7a"].every((id) => fin[id].status === mid[id].status || (id <= "M3" && fin[id].status === m123[id].status));
    record("P31", "Checklist results persist across reload", persisted ? "PASS" : "FAIL", { afterReload: Object.fromEntries(Object.entries(fin).map(([k, v]) => [k, v.status])) });
    record("P32", "No page errors during emulated Android checklist", errors.length === 0 ? "PASS" : "FAIL", { errors, touchStats });
    // Negative control: tester FAIL mark overrides, reset clears.
    await page.evaluate(() => window.__spike.verify.tracker.markFail("M1", true));
    const marked = (await manual(page)).M1.status;
    await page.evaluate(() => window.__spike.verify.tracker.reset());
    const cleared = Object.values(await manual(page)).every((v) => v.status === "NOT TESTED");
    record("P33", "Tester FAIL mark and checklist reset", marked === "FAIL" && cleared ? "PASS" : "FAIL", { marked, cleared });
    await context.close();
  }

  // ------------------------------------------------ P40 negative control: lost-input detector really detects
  {
    const { context, page } = await openPage(browser, "", { ...devices["Pixel 7"] });
    await sleep(1200);
    // Simulate a burst where presses are dropped before the simulation consumes them (clearHeld mid-burst).
    const r = await page.evaluate(async () => {
      const s = window.__spike;
      const btn = document.querySelector(".jump-btn");
      for (let i = 0; i < 9; i++) {
        btn.dispatchEvent(new PointerEvent("pointerdown", { pointerId: 50 + i, bubbles: true, pointerType: "touch" }));
        if (i === 4) s.input.pressJump(), s.input.clearHeld(); // drop pending presses on purpose
        await new Promise((res) => setTimeout(res, 100));
      }
      await new Promise((res) => setTimeout(res, 1200));
      return s.verify.tracker.items.find((i) => i.id === "M4");
    });
    record("P40", "Negative control: M4 reports FAIL when presses are lost", r.status === "FAIL" ? "PASS" : "FAIL", r.evidence);
    await context.close();
  }

  await browser.close();
  const summary = {
    pass: results.filter((r) => r.status === "PASS").length,
    passEmulated: results.filter((r) => r.status === "PASS (emulated)").length,
    fail: results.filter((r) => r.status === "FAIL").length,
  };
  fs.writeFileSync(path.join(OUT, "supplement-results.json"), JSON.stringify({ chromium: version, base: BASE, at: new Date().toISOString(), summary, results }, null, 2));
  console.log("SUMMARY", JSON.stringify(summary));
}

main()
  .catch((e) => {
    console.error(e);
    process.exitCode = 1;
  })
  .finally(() => setTimeout(() => process.exit(process.exitCode || 0), 500));
