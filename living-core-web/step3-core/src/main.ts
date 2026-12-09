/**
 * STEP 2 BLADE vertical slice entry point (separate version; STEP 1 spike untouched).
 * Query parameters (all optional):
 *   hz=60|30         simulation rate (default 60)
 *   stress=<ms>      busy-wait per rendered frame to emulate a slow device (0-300)
 *   dpr=<n>          max effective device pixel ratio (default 1.5)
 *   shadow=<n>       shadow map size (default 2048 desktop, 1024 coarse pointer)
 *   touch=1          force touch controls visible
 *   autopilot=circle scripted movement + periodic jump (soak test)
 *   hud=0            hide HUD
 */
import { Engine } from "@babylonjs/core/Engines/engine";
// Deep imports do not register engine extensions implicitly: GPU timer queries live here.
import "@babylonjs/core/Engines/Extensions/engine.query";
// I20: EngineInstrumentation.gpuFrameTimeCounter calls engine.getGPUFrameTimeCounter(), registered only by this module.
import "@babylonjs/core/Engines/AbstractEngine/abstractEngine.timeQuery";
import { EngineInstrumentation } from "@babylonjs/core/Instrumentation/engineInstrumentation";
import { SceneInstrumentation } from "@babylonjs/core/Instrumentation/sceneInstrumentation";
import { FixedStepLoop, defaultLoopConfig } from "./core/loop";
import { InputBuffer, moveToWorld } from "./core/input";
import { DEFAULT_CHARACTER_PARAMS, groundHeightAt, type CharacterState } from "./core/character";
import { terrainHeight, OBSTACLES } from "./core/world";
import { attachKeyboard, attachMouse, createTouchControls } from "./input/devices";
import { createSpikeScene, fetchGlbBytes, loadGlbFromBytes } from "./render/scene";
import { createBladeVisual, readGlbJson, type BladeVisual } from "./render/blade";
import { createCombatFx, type CombatFx } from "./render/combatFx";
import { occluders } from "./render/occlusion";
import { createSfx } from "./audio/sfx";
import { createDefaultWorld, stepCombat, type CombatEvent } from "./game/combat";
import { MOVES, PLAYER_MAX_HP, STORM_COOLDOWN, HEAVY } from "./game/moves";
import { resolveBladeModel } from "./blade/asset";
import { createBladeExtras, type BladeExtras } from "./render/bladeExtras";
import { createPresentation, type PresentationOutput } from "./render/bladePresentation";
import { bladeTips } from "./blade/fk";
import { Metrics, collectEnvironment, jsHeapMB } from "./perf/metrics";
import { SaveStore, requestPersistence, SAVE_DB_NAME, type SaveDataV2 } from "./save/saveStore";
import { runStorageSelfTest } from "./save/selfTest";
import { FrameStats } from "./perf/frameStats";
import { VerifyPanel, type VerifyApp } from "./verify/panel";
import { DeviceChecks } from "./verify/deviceChecks";
import { Vector3 } from "@babylonjs/core/Maths/math.vector";
import { Matrix } from "@babylonjs/core/Maths/math.vector";
import { TELEPORT_STEP_M } from "./verify/scenarios";
import { kvGet, kvDel, kvSet } from "./verify/kv";

const BUILD_ID = "step3.0-core-a";

const params = new URLSearchParams(location.search);
/** STEP 2.6: `?model=final|final-lod1|blockout` (default final-design candidate). */
const BLADE_MODEL = resolveBladeModel(params.get("model"));
const num = (k: string, d: number, lo: number, hi: number) => {
  const v = Number(params.get(k));
  return params.has(k) && Number.isFinite(v) ? Math.max(lo, Math.min(hi, v)) : d;
};
const coarse = matchMedia("(pointer: coarse)").matches;
const config: { hz: 30 | 60; stressMs: number; maxDpr: number; shadowMapSize: number; forceTouch: boolean; autopilot: string; hud: boolean } = {
  hz: num("hz", 60, 30, 60) === 30 ? 30 : 60,
  stressMs: num("stress", 0, 0, 300),
  maxDpr: num("dpr", 1.5, 0.5, 4),
  shadowMapSize: num("shadow", coarse ? 1024 : 2048, 256, 4096),
  forceTouch: params.get("touch") === "1",
  autopilot: params.get("autopilot") ?? "",
  hud: params.get("hud") !== "0",
};

const metrics = new Metrics();
metrics.mark("bootStart");

function fatal(msg: string): never {
  const el = document.getElementById("fatal");
  if (el) {
    el.textContent = msg;
    el.style.display = "flex";
  }
  (window as unknown as { __spike: unknown }).__spike = { ready: false, fatal: msg };
  throw new Error(msg);
}

function hasWebGL2(): boolean {
  try {
    const c = document.createElement("canvas");
    const gl = c.getContext("webgl2");
    const ok = !!gl;
    gl?.getExtension("WEBGL_lose_context")?.loseContext();
    return ok;
  } catch {
    return false;
  }
}

async function boot(): Promise<void> {
  if (!hasWebGL2()) fatal("WebGL 2.0을 지원하지 않는 브라우저입니다. (WebGL 2.0 required)");
  const canvas = document.getElementById("renderCanvas") as HTMLCanvasElement | null;
  if (!canvas) fatal("canvas missing");

  const engine = new Engine(canvas, true, { stencil: true, powerPreference: "high-performance", preserveDrawingBuffer: false, disableWebGL2Support: false }, true);
  if (engine.webGLVersion < 2) fatal(`WebGL ${engine.webGLVersion} context only. WebGL 2.0 required.`);
  const dpr = window.devicePixelRatio || 1;
  engine.setHardwareScalingLevel(1 / Math.min(dpr, config.maxDpr));
  metrics.mark("engineReady");

  const sceneOpts = { shadowMapSize: config.shadowMapSize, modelBaseUrl: "./assets/models/", modelEncoding: (import.meta.env.MODE === "artifact" ? "base64-txt" : "glb") as "glb" | "base64-txt" };
  const spike = createSpikeScene(engine, sceneOpts);
  const { scene } = spike;
  const sceneInstr = new SceneInstrumentation(scene);
  sceneInstr.captureFrameTime = true;
  const engineInstr = new EngineInstrumentation(engine);
  try {
    engineInstr.captureGPUFrameTime = true;
  } catch (e) {
    metrics.event("gpu-timer-unavailable", String(e));
  }

  const env: Record<string, unknown> = collectEnvironment(engine.getGlInfo(), engine.webGLVersion, {
    build: BUILD_ID,
    babylonVersion: Engine.Version,
    hardwareScalingLevel: engine.getHardwareScalingLevel(),
    renderSize: `${engine.getRenderWidth()}x${engine.getRenderHeight()}`,
    shadowMapSize: config.shadowMapSize,
    caps: {
      maxTextureSize: engine.getCaps().maxTextureSize,
      astc: !!engine.getCaps().astc,
      etc2: !!engine.getCaps().etc2,
      s3tc: !!engine.getCaps().s3tc,
      bptc: !!engine.getCaps().bptc,
      timerQuery: !!engine.getCaps().timerQuery,
    },
  });

  // Device identity (User-Agent Client Hints; may be withheld inside a cross-origin frame).
  try {
    const uad = (navigator as Navigator & { userAgentData?: { getHighEntropyValues(h: string[]): Promise<Record<string, unknown>> } }).userAgentData;
    if (uad) {
      const hi = await uad.getHighEntropyValues(["model", "platformVersion", "fullVersionList", "architecture", "bitness"]);
      env.uaModel = hi.model ?? null;
      env.uaPlatformVersion = hi.platformVersion ?? null;
      env.uaFullVersionList = hi.fullVersionList ?? null;
      env.uaArchitecture = hi.architecture ?? null;
    }
  } catch (e) {
    env.uaHighEntropyError = String(e);
  }
  env.screenOrientation = screen.orientation?.type ?? null;

  // ---- Simulation state
  const input = new InputBuffer();
  const world = createDefaultWorld();
  const character: CharacterState = world.player.ch;
  const prev = { x: character.x, y: character.y, z: character.z, yaw: character.yaw };
  const prevTargets = new Map(world.targets.map((t) => [t.id, { x: t.x, y: t.y, z: t.z }]));
  /** Combat events produced since the last rendered frame (consumed by fx / sfx / trackers). */
  const pendingEvents: CombatEvent[] = [];
  const combatLog: CombatEvent[] = [];
  const fwd = spike.cameraForwardXZ;
  let respawnsSeen = 0;
  let playTimeSec = 0;
  let maxPenetration = 0;
  // Teleport monitor: per-step and per-rendered-frame displacement (explicit teleport/load excluded).
  const tpThresholdFrame = () => loop.config.maxStepsPerFrame * TELEPORT_STEP_M;
  const tp = { maxStepMoveM: 0, maxFrameMoveM: 0, teleportSteps: 0, skipNextFrame: false };
  const tpWin = { maxStepMoveM: 0, maxFrameMoveM: 0, teleportSteps: 0 };
  let lastRendered: { x: number; y: number; z: number } | null = null;

  let loopCfg = defaultLoopConfig(config.hz);
  const loop = new FixedStepLoop(loopCfg, (dt) => {
    prev.x = character.x;
    prev.y = character.y;
    prev.z = character.z;
    prev.yaw = character.yaw;
    for (const t of world.targets) {
      const pt = prevTargets.get(t.id)!;
      pt.x = t.x;
      pt.y = t.y;
      pt.z = t.z;
    }
    const snap = input.sampleForStep();
    const wv = moveToWorld(fwd, snap.moveX, snap.moveY);
    stepCombat(world, { ...snap, worldX: wv.x, worldZ: wv.z }, dt);
    if (world.events.length) {
      pendingEvents.push(...world.events);
      combatLog.push(...world.events);
      if (combatLog.length > 400) combatLog.splice(0, combatLog.length - 400);
      world.events.length = 0;
    }
    playTimeSec += dt;
    if (character.respawns === 0 || character.respawns === respawnsSeen) {
      const d = Math.hypot(character.x - prev.x, character.y - prev.y, character.z - prev.z);
      tp.maxStepMoveM = Math.max(tp.maxStepMoveM, d);
      tpWin.maxStepMoveM = Math.max(tpWin.maxStepMoveM, d);
      if (d > TELEPORT_STEP_M) {
        tp.teleportSteps++;
        tpWin.teleportSteps++;
        metrics.event("teleport-step", `${d.toFixed(3)}m`);
      }
    }
    respawnsSeen = character.respawns;
    // Verification probe: deepest wall penetration seen (should stay ~0).
    for (const o of OBSTACLES) {
      if (character.y >= o.topY - DEFAULT_CHARACTER_PARAMS.stepHeight) continue;
      const cx = Math.max(o.minX, Math.min(character.x, o.maxX));
      const cz = Math.max(o.minZ, Math.min(character.z, o.maxZ));
      const pen = DEFAULT_CHARACTER_PARAMS.radius - Math.hypot(character.x - cx, character.z - cz);
      if (pen > maxPenetration) maxPenetration = pen;
    }
  });

  attachKeyboard(input);
  attachMouse(input, canvas);
  const sfx = createSfx();
  const unlockAudio = () => sfx.unlock();
  window.addEventListener("pointerdown", unlockAudio);
  window.addEventListener("keydown", unlockAudio);
  const hudRoot = document.getElementById("overlay")!;
  const touch = createTouchControls(input, hudRoot);
  const showTouch = (on: boolean) => touch.root.classList.toggle("visible", on);
  const frameStats = new FrameStats();
  let autoWalk = false;
  let autoWalkT = 0;
  const setHz = (hz: 30 | 60) => {
    if (hz === config.hz) return;
    config.hz = hz;
    loopCfg = defaultLoopConfig(hz);
    loop.reconfigure(loopCfg);
    // Render the current state from now on (no backward jump of the interpolated pose).
    Object.assign(prev, { x: character.x, y: character.y, z: character.z, yaw: character.yaw });
    for (const t of world.targets) Object.assign(prevTargets.get(t.id)!, { x: t.x, y: t.y, z: t.z });
    metrics.event("sim-rate", `${hz}Hz`);
  };
  const verifyApp: VerifyApp = {
    build: BUILD_ID,
    env: () => env,
    getHz: () => config.hz,
    setHz,
    maxStepsPerFrame: () => loop.config.maxStepsPerFrame,
    frameStats,
    setAutoWalk: (on) => {
      autoWalk = on;
      if (!on) input.setAxis("verify", 0, 0);
    },
    teleport: {
      resetWindow: () => Object.assign(tpWin, { maxStepMoveM: 0, maxFrameMoveM: 0, teleportSteps: 0 }),
      window: () => ({ maxFrameMoveM: Math.round(tpWin.maxFrameMoveM * 1e4) / 1e4, maxStepMoveM: Math.round(tpWin.maxStepMoveM * 1e4) / 1e4, teleportSteps: tpWin.teleportSteps, thresholdFrameM: tpThresholdFrame(), thresholdStepM: TELEPORT_STEP_M }),
    },
    save: async () => {
      const r = await saveNow();
      return { ok: r.ok, detail: JSON.stringify(r).slice(0, 200) };
    },
    load: async () => {
      const r = await loadNow();
      return { ok: r.status === "ok" || r.status === "recovered", detail: JSON.stringify(r).slice(0, 200) };
    },
    selfTest: () => runStorageSelfTest(),
    reentrySave: async () => {
      const snap = snapshot();
      const r = await saveNow("reentry_probe");
      if (r.ok) await kvSet("reentryProbe", { slot: "reentry_probe", player: snap.player, at: Date.now(), via: "button" });
      return { ok: r.ok, detail: JSON.stringify(r).slice(0, 200) };
    },
    snapshot: () => ({
      config: { ...config, loop: loop.config },
      loopStats: { ...loop.stats },
      inputStats: { ...input.stats },
      touchStats: { ...touch.stats },
      character: { ...character },
      combat: combatSummary(),
      teleport: { ...tp, thresholdStepM: TELEPORT_STEP_M, thresholdFrameM: tpThresholdFrame() },
      maxPenetration,
      blade: bladeInfo(),
      marks: metrics.marks,
      storageInfo,
      gpuTimer: gpuInfo(),
      events: metrics.events.slice(-80),
      samples: metrics.samples.slice(-60),
    }),
  };
  // STEP 2.5 device-side checks (D1 layout, D2 visibility, D3 soak).
  const projTmp = new Vector3();
  const device = new DeviceChecks(
    {
      playerScreen: () => {
        const cam = spike.camera;
        const rw = engine.getRenderWidth();
        const rh = engine.getRenderHeight();
        const k = canvas.clientWidth > 0 ? canvas.clientWidth / rw : 1;
        const vp = cam.viewport.toGlobal(rw, rh);
        const tm = scene.getTransformMatrix();
        return [1.45, 0.05].map((dy) => {
          projTmp.set(blade.root.position.x, blade.root.position.y + dy, blade.root.position.z);
          const v = Vector3.Project(projTmp, Matrix.IdentityReadOnly, tm, vp);
          if (v.z < 0 || v.z > 1) return null;
          return { x: v.x * k, y: v.y * k };
        });
      },
    },
    {
      teleportSteps: () => tp.teleportSteps,
      maxPenetration: () => maxPenetration,
      fps: (ms) => frameStats.window(ms).fps,
    },
  );
  const verify = new VerifyPanel(verifyApp, hudRoot, device);
  touch.onEvent = (e) => {
    verify.tracker.onTouch(e, frameInput);
    verify.blade.onTouch(e);
  };
  verify.tracker.onResize(window.innerWidth, window.innerHeight, performance.now()); // orientation baseline
  const frameInput = () => ({
    now: performance.now(),
    steps: 0,
    maxStepsPerFrame: loop.config.maxStepsPerFrame,
    x: character.x,
    z: character.z,
    vx: character.vx,
    vz: character.vz,
    grounded: character.grounded,
    jumps: character.jumps,
    inputPresses: input.stats.jumpPresses,
    inputConsumed: input.stats.jumpConsumed,
    touchAxis: touch.axis(),
    renderW: engine.getRenderWidth(),
    renderH: engine.getRenderHeight(),
    canvasW: canvas.clientWidth,
    canvasH: canvas.clientHeight,
  });
  const gpuInfo = () => {
    const supported = !!engine.getCaps().timerQuery;
    let lastSecAvgMs: number | null = null;
    try {
      if (supported) lastSecAvgMs = Math.round(engineInstr.gpuFrameTimeCounter.lastSecAverage * 1e-6 * 1000) / 1000;
    } catch {
      lastSecAvgMs = null;
    }
    return { timerQuerySupported: supported, gpuFrameMsLastSecAvg: lastSecAvgMs };
  };
  showTouch(coarse || config.forceTouch);
  window.addEventListener("pointerdown", (e) => {
    if (e.pointerType === "touch") showTouch(true);
  });

  // ---- Persistence (spike's own DB only)
  let store: SaveStore | null = null;
  let storageInfo: Record<string, unknown> = {};
  try {
    store = await SaveStore.open(SAVE_DB_NAME);
    storageInfo = await requestPersistence();
  } catch (e) {
    metrics.event("storage-unavailable", String(e));
  }
  // Re-entry check (M7b): a probe left by the button or by going to background.
  await verify.restore();
  try {
    const probe = await kvGet<{ slot: string; player: { x: number; y: number; z: number; yaw: number }; at: number; via: string }>("reentryProbe");
    if (probe && store) {
      const ageSec = (Date.now() - probe.at) / 1000;
      await kvDel("reentryProbe");
      if (ageSec >= 0 && ageSec < 1800) {
        const r = await store.load(probe.slot);
        if (r.status === "ok" || r.status === "recovered") {
          Object.assign(character, { x: r.data.player.x, y: r.data.player.y, z: r.data.player.z, yaw: r.data.player.yaw, vx: 0, vy: 0, vz: 0, grounded: true });
          world.player.aimYaw = r.data.player.yaw;
          Object.assign(prev, { x: character.x, y: character.y, z: character.z, yaw: character.yaw });
          const err = Math.hypot(r.data.player.x - probe.player.x, r.data.player.y - probe.player.y, r.data.player.z - probe.player.z);
          const info = { via: probe.via, slot: probe.slot, ageSec: Math.round(ageSec), loadStatus: r.status, restoreErrorM: Math.round(err * 1e6) / 1e6 };
          verify.setReentry(info);
          verify.tracker.set("M7b", err < 0.01 ? "PASS" : "FAIL", info);
        } else {
          verify.tracker.set("M7b", "FAIL", { via: probe.via, slot: probe.slot, loadStatus: r.status });
        }
      }
    }
  } catch (e) {
    metrics.event("reentry-check-failed", String(e));
  }
  const snapshot = (): SaveDataV2 => ({
    player: { x: character.x, y: character.y, z: character.z, yaw: character.yaw },
    stats: { jumps: character.jumps, landings: character.landings },
    playTimeSec,
  });
  const saveNow = async (slot = "slot_1") => {
    if (!store) return { ok: false, error: "no store" };
    const r = await store.save(slot, snapshot());
    metrics.event(r.ok ? "save-ok" : "save-fail", `${slot} attempts=${r.attempts} ${r.error ?? ""}`);
    return r;
  };
  const loadNow = async (slot = "slot_1") => {
    if (!store) return { status: "error", reason: "no store" };
    const r = await store.load(slot);
    if (r.status === "ok" || r.status === "recovered") {
      Object.assign(character, { x: r.data.player.x, y: r.data.player.y, z: r.data.player.z, yaw: r.data.player.yaw, vx: 0, vy: 0, vz: 0 });
      world.player.aimYaw = r.data.player.yaw;
      Object.assign(prev, { x: character.x, y: character.y, z: character.z, yaw: character.yaw });
      tp.skipNextFrame = true;
    }
    metrics.event("load", `${slot} ${r.status}`);
    return r;
  };

  // ---- Tab visibility / lifecycle
  let lastFrame = performance.now();
  document.addEventListener("visibilitychange", () => {
    if (document.visibilityState === "hidden") {
      loop.pause();
      input.clearHeld();
      touch.reset();
      metrics.event("hidden");
      verify.tracker.onVisibility(true, performance.now(), 0);
      device.abortSoak("hidden (백그라운드 전환)");
      // Autosave, then leave a re-entry probe pointing at it (M7b: closing and reopening the page).
      const snap = snapshot();
      void saveNow("autosave").then((r) => (r.ok ? kvSet("reentryProbe", { slot: "autosave", player: snap.player, at: Date.now(), via: "background" }) : undefined)).catch(() => undefined);
    } else {
      loop.resume();
      lastFrame = performance.now();
      const ax = touch.axis();
      verify.tracker.onVisibility(false, performance.now(), Math.hypot(ax.x, ax.y));
      metrics.event("visible");
    }
  });
  window.addEventListener("blur", () => {
    input.clearHeld();
    touch.reset();
  });
  window.addEventListener("pagehide", () => metrics.event("pagehide"));
  const onResize = () => {
    engine.resize();
    verify.tracker.onResize(window.innerWidth, window.innerHeight, performance.now());
    // Re-measure the layout once the browser has applied the new size (D1).
    window.setTimeout(() => device.measureLayout(), 300);
    metrics.event("resize", `${window.innerWidth}x${window.innerHeight} ${screen.orientation?.type ?? ""}`);
  };
  window.addEventListener("resize", onResize);
  screen.orientation?.addEventListener?.("change", onResize);
  engine.onContextLostObservable.add(() => {
    loop.pause();
    metrics.event("webgl-context-lost");
  });
  engine.onContextRestoredObservable.add(() => {
    loop.resume();
    lastFrame = performance.now();
    metrics.event("webgl-context-restored");
  });

  // ---- Assets: BLADE (GLB generated from repository data; model chosen by ?model=)
  let blade: BladeVisual;
  let bladeExtras: BladeExtras;
  try {
    const bytes = await fetchGlbBytes(sceneOpts, BLADE_MODEL.file);
    const json = readGlbJson(bytes);
    const container = await loadGlbFromBytes(scene, bytes);
    blade = createBladeVisual(scene, container, spike.shadows, json);
    bladeExtras = createBladeExtras(container, blade);
    // Asset label follows the loaded model's status (index.html default = blockout text).
    const assetEl = document.querySelector(".c-asset");
    const ASSET_LABELS: Record<string, string> = {
      TEMPORARY_BLOCKOUT: "BLADE 임시 블록아웃 모델 (최종 아트 아님)",
      FINAL_CANDIDATE: "BLADE 디자인 후보 v1 (최종 아트 아님)", // not longer than the blockout text (D1 layout at 640x269)
      FINAL: "BLADE 최종 모델",
    };
    if (assetEl) assetEl.textContent = ASSET_LABELS[blade.assetStatus] ?? `BLADE 모델 상태 미확인 (${blade.assetStatus})`;
  } catch (e) {
    fatal(`BLADE GLB load failed: ${String(e)}`);
  }
  metrics.mark("playerLoaded");
  const tipNodes = { right: scene.getTransformNodeByName("RightBladeTip")!, left: scene.getTransformNodeByName("LeftBladeTip")! };
  const fx: CombatFx = createCombatFx(scene, spike.shadows, world, tipNodes, hudRoot);
  const presentation = createPresentation(blade.clipNames);
  let pres: PresentationOutput | null = null;
  const bladeInfo = () => ({
    asset: BLADE_MODEL.file,
    model: BLADE_MODEL.id,
    extras: bladeExtras.info(),
    presentation: pres ? { clip: pres.clip, override: pres.override, expression: pres.expression, drawn: Math.round(pres.drawn * 100) / 100 } : null,
    assetStatus: blade.assetStatus,
    clips: blade.clipNames.length,
    current: blade.current,
    nodes: [...blade.nodes.keys()].filter((n) => !n.startsWith("BLADE_")).sort(),
  });
  const combatSummary = () => {
    const p = world.player;
    return {
      hp: p.hp,
      action: p.action,
      move: p.move,
      t: Math.round(p.t * 1000) / 1000,
      comboIndex: p.comboIndex,
      stormCd: Math.round(p.stormCd * 100) / 100,
      dashCd: Math.round(p.dashCd * 100) / 100,
      anim: { ...p.anim },
      stats: { ...p.stats },
      targets: world.targets.map((t) => ({ id: t.id, kind: t.kind, hp: t.hp, alive: t.alive, x: Math.round(t.x * 100) / 100, z: Math.round(t.z * 100) / 100, hits: t.hitsTaken, damage: t.damageTaken })),
    };
  };

  // ---- Autopilot (soak test)
  let autoT = 0;
  let nextAutoJump = 3;

  // ---- HUD
  const hudText = document.getElementById("hudText")!;
  const cHp = document.getElementById("cHpFill")!;
  const cHpText = document.getElementById("cHpText")!;
  const cStorm = document.getElementById("cStorm")!;
  const cCombo = document.getElementById("cCombo")!;
  const cResult = document.getElementById("cResult")!;
  let resultTimer = 0;
  const showResult = (txt: string, cls: string) => {
    cResult.textContent = txt;
    cResult.className = `c-result ${cls}`;
    resultTimer = 0.9;
  };
  const updateCombatHud = (frameDtSec: number) => {
    const p = world.player;
    cHp.style.width = `${Math.max(0, (p.hp / PLAYER_MAX_HP) * 100)}%`;
    cHpText.textContent = `HP ${Math.ceil(p.hp)}/${PLAYER_MAX_HP}`;
    const ready = p.stormCd <= 0;
    cStorm.textContent = ready ? "STORM 준비" : `STORM ${p.stormCd.toFixed(1)}s`;
    cStorm.classList.toggle("ready", ready);
    touch.buttons.skill.classList.toggle("cooldown", !ready);
    touch.buttons.skill.style.setProperty("--cd", String(ready ? 0 : p.stormCd / STORM_COOLDOWN));
    touch.buttons.dash.classList.toggle("cooldown", p.dashCd > 0);
    const step = p.action === "light" && p.move ? MOVES[p.move].clip.replace("Attack", "") : "";
    cCombo.textContent = step ? `콤보 ${step}/4` : p.action === "heavyCharge" ? `충전 ${Math.min(p.chargeT, HEAVY.maxCharge).toFixed(2)}s` : "";
    if (resultTimer > 0) {
      resultTimer -= frameDtSec;
      if (resultTimer <= 0) cResult.textContent = "";
    }
  };
  const status = document.getElementById("hudStatus")!;
  if (!config.hud) document.getElementById("hud")!.style.display = "none";
  const hudEl = document.getElementById("hud")!;
  hudEl.classList.toggle("collapsed", coarse && params.get("hudOpen") !== "1");
  document.getElementById("btnHudToggle")?.addEventListener("click", () => hudEl.classList.toggle("collapsed"));

  // ---- Sampling (1 Hz)
  let lastSteps = 0;
  let lastCost = 0;
  let frameMax = 0;
  const deviceTimer = window.setInterval(() => {
    if (document.visibilityState !== "visible") return;
    device.sampleVisibility();
    device.tickSoak(performance.now());
  }, 500);
  window.setTimeout(() => device.measureLayout(), 500);
  const sampleTimer = window.setInterval(() => {
    const st = loop.stats;
    const steps = st.steps - lastSteps;
    const cost = st.stepCostMs - lastCost;
    lastSteps = st.steps;
    lastCost = st.stepCostMs;
    const s = {
      t: Math.round(performance.now()),
      fps: Math.round(engine.getFps() * 10) / 10,
      frameTimeMs: Math.round(sceneInstr.frameTimeCounter.lastSecAverage * 100) / 100,
      frameTimeMaxMs: Math.round(frameMax * 100) / 100,
      drawCalls: sceneInstr.drawCallsCounter.current,
      activeTriangles: Math.round(scene.getActiveIndices() / 3),
      activeMeshes: scene.getActiveMeshes().length,
      jsHeapMB: jsHeapMB(),
      simSteps: steps,
      simStepCostMsAvg: steps ? Math.round((cost / steps) * 1000) / 1000 : 0,
      droppedMs: Math.round(st.droppedMs),
    };
    frameMax = 0;
    metrics.push(s);
    const fw = frameStats.window(1000);
    const g = gpuInfo();
    hudText.textContent =
      `Render  ${fw.fps} FPS · 간격 p50 ${fw.intervalP50} p95 ${fw.intervalP95} max ${fw.intervalMax}ms\n` +
      `Sim     ${config.hz}Hz 목표 · 실측 ${s.simSteps} step/s · cap ${st.stepCapFrames} clamp ${st.clampedFrames}\n` +
      `CPU     루프 ${fw.cpuAvg}ms · scene.render ${s.frameTimeMs}ms · GPU ${g.gpuFrameMsLastSecAvg ?? "측정 불가"}\n` +
      `Scene   draw ${s.drawCalls} · tri ${s.activeTriangles.toLocaleString()} · heap ${s.jsHeapMB ?? "n/a"}MB(근사)\n` +
      `pos ${character.x.toFixed(1)},${character.y.toFixed(1)},${character.z.toFixed(1)} ${character.grounded ? "ground" : "air"} · jumps ${character.jumps} · 순간이동 ${tp.teleportSteps}\n` +
      `BLADE   ${blade.current} · ${world.player.action} · 적중 ${world.player.stats.hits} · 피해 ${world.player.stats.damage} · ${blade.assetStatus}\n` +
      `WebGL${engine.webGLVersion} ${String(env.glRenderer).slice(0, 48)}`;
    status.dataset.summary = verify.summaryLine();
    if (!status.dataset.busy) status.textContent = verify.summaryLine();
  }, 1000);

  // ---- Frame loop
  const frameDtGuard = (v: number) => (Number.isFinite(v) && v > 0 ? v : 0);
  scene.onAfterRenderObservable.addOnce(() => {
    metrics.mark("firstFrame");
    metrics.mark("interactive");
  });
  const faded = new Set<string>();
  const camPos = { x: 0, y: 0, z: 0 };

  engine.runRenderLoop(() => {
    const now = performance.now();
    if (autoWalk) {
      autoWalkT += Math.min(frameDtGuard(now - lastFrame), 100) / 1000;
      input.setAxis("verify", Math.cos(autoWalkT * 0.8), Math.sin(autoWalkT * 0.8));
    }
    const frameDt = now - lastFrame;
    lastFrame = now;
    if (frameDt > frameMax) frameMax = frameDt;

    if (config.stressMs > 0) {
      const until = performance.now() + config.stressMs;
      while (performance.now() < until) {
        /* emulate a slow device */
      }
    }
    if (config.autopilot === "circle" && !loop.isPaused) {
      autoT += frameDt / 1000;
      input.setAxis("autopilot", Math.cos(autoT * 0.6), Math.sin(autoT * 0.6));
      if (autoT > nextAutoJump) {
        input.pressJump();
        nextAutoJump = autoT + 3;
      }
    }

    const steps = loop.advance(frameDt);
    const a = loop.alpha;
    const x = prev.x + (character.x - prev.x) * a;
    const y = prev.y + (character.y - prev.y) * a;
    const z = prev.z + (character.z - prev.z) * a;
    let dyaw = character.yaw - prev.yaw;
    if (dyaw > Math.PI) dyaw -= 2 * Math.PI;
    if (dyaw < -Math.PI) dyaw += 2 * Math.PI;
    const fdt = Math.min(frameDtGuard(frameDt), 250) / 1000;
    const p = world.player;
    blade.root.position.set(x, y, z);
    blade.root.rotation.y = prev.yaw + dyaw * a;
    // STEP 2.6 presentation: expression / blades / Victory-Defeat (render-only, never during attacks).
    let nearest = Infinity;
    for (const t of world.targets) if (t.alive) nearest = Math.min(nearest, Math.hypot(t.x - character.x, t.z - character.z));
    pres = presentation.update({
      dt: fdt,
      events: pendingEvents,
      action: p.action,
      speed: Math.hypot(character.vx, character.vz),
      grounded: character.grounded,
      nearestTarget: nearest,
      simClip: p.anim.clip,
      simT: p.anim.t,
    });
    blade.apply(pres.clip, pres.t, fdt);
    bladeExtras.setExpression(pres.weights);
    bladeExtras.setBlink(pres.blink);
    bladeExtras.setDrawn(pres.drawn);
    blade.setEnergy(p.action === "storm" ? 1 : p.action === "heavyCharge" ? Math.min(1, p.chargeT / HEAVY.maxCharge) : 0);
    fx.setTrails(p.action === "light" || p.action === "heavy" || p.action === "storm");
    fx.sync(world, a, prevTargets, fdt);
    // Combat framing: centroid of nearby living enemies.
    let n = 0;
    let fx0 = 0;
    let fz0 = 0;
    let spread = 0;
    for (const t of world.targets) {
      if (!t.alive) continue;
      const d = Math.hypot(t.x - x, t.z - z);
      if (d > 8) continue;
      n++;
      fx0 += t.x;
      fz0 += t.z;
      spread = Math.max(spread, d);
    }
    const groundY = groundHeightAt(x, z, y, DEFAULT_CHARACTER_PARAMS);
    spike.followTarget(x, y, z, fdt, n ? { x: fx0 / n, z: fz0 / n, spread } : null, groundY);
    fx.updatePlayerFx(world, x, y, z, groundY, fdt);
    if (pendingEvents.length) {
      fx.onEvents(pendingEvents, world);
      sfx.onEvents(pendingEvents);
      verify.blade.onCombat(pendingEvents, now);
      for (const e of pendingEvents) {
        if (e.type === "hit") spike.shake(e.heavy ? 0.18 : e.move === "STORM" ? 0.05 : 0.06);
        else if (e.type === "playerHurt") spike.shake(0.15);
        if (e.type === "stormEnd") showResult(e.hits > 0 ? `STORM ${e.hits} HIT` : "STORM MISS", e.hits > 0 ? "hit" : "miss");
        else if (e.type === "miss") showResult("MISS", "miss");
        else if (e.type === "hit" && e.move !== "STORM") showResult(e.heavy ? `HEAVY ${e.damage}` : `HIT ${e.damage}`, "hit");
        else if (e.type === "pulse" && e.dodged) showResult("회피!", "hit");
      }
      pendingEvents.length = 0;
    }
    // Occlusion: fade walls between camera and player.
    const cp = spike.camera.position;
    camPos.x = cp.x;
    camPos.y = cp.y;
    camPos.z = cp.z;
    const occ = new Set(occluders(camPos, { x, y: y + 0.8, z }, OBSTACLES));
    for (const [id, m] of spike.wallMeshes) {
      const on = occ.has(id);
      if (on !== faded.has(id)) {
        m.visibility = on ? 0.3 : 1;
        if (on) faded.add(id);
        else faded.delete(id);
      }
    }
    scene.render();
    fx.updateDamageNumbers(spike.camera, fdt);
    updateCombatHud(fdt);
    if (lastRendered && !tp.skipNextFrame) {
      const d = Math.hypot(x - lastRendered.x, y - lastRendered.y, z - lastRendered.z);
      tp.maxFrameMoveM = Math.max(tp.maxFrameMoveM, d);
      tpWin.maxFrameMoveM = Math.max(tpWin.maxFrameMoveM, d);
    }
    tp.skipNextFrame = false;
    lastRendered = { x, y, z };
    const fi = frameInput();
    fi.steps = steps;
    verify.tracker.onFrame(fi);
    frameStats.push({ t: now, intervalMs: frameDt, cpuFrameMs: performance.now() - now, steps });
  });

  // ---- Buttons
  const bind = (id: string, fn: () => Promise<unknown>) =>
    document.getElementById(id)?.addEventListener("click", async () => {
      status.dataset.busy = "1";
      status.textContent = "...";
      try {
        status.textContent = JSON.stringify(await fn()).slice(0, 300);
      } catch (e) {
        status.textContent = `error: ${String(e)}`;
      }
      setTimeout(() => delete status.dataset.busy, 4000);
    });
  const report = () => ({
    env,
    storageInfo,
    config: { ...config, loop: loop.config },
    marks: metrics.marks,
    loopStats: { ...loop.stats },
    inputStats: { ...input.stats },
    touchStats: { ...touch.stats },
    character: { ...character },
    combat: combatSummary(),
    combatEvents: combatLog.slice(-200),
    blade: bladeInfo(),
    maxPenetration,
    events: metrics.events,
    samples: metrics.samples.slice(-900),
  });
  bind("btnSave", async () => {
    const r = await verifyApp.save();
    verify.logStorage({ at: new Date().toISOString(), action: "Save", ok: r.ok, detail: r.detail });
    return r;
  });
  bind("btnLoad", async () => {
    const r = await verifyApp.load();
    verify.logStorage({ at: new Date().toISOString(), action: "Load", ok: r.ok, detail: r.detail });
    return r;
  });
  bind("btnSelfTest", async () => {
    const r = await runStorageSelfTest();
    const ok = r.every((c) => c.pass);
    const detail = `${r.filter((c) => c.pass).length}/${r.length} PASS` + r.filter((c) => !c.pass).map((c) => ` FAIL:${c.name}`).join("");
    verify.logStorage({ at: new Date().toISOString(), action: "Storage test", ok, detail });
    return detail;
  });
  document.getElementById("btnVerify")?.addEventListener("click", () => verify.open());
  bind("btnHz", async () => {
    setHz(config.hz === 60 ? 30 : 60);
    return `sim ${config.hz}Hz (실행 중 전환, 새로고침 없음)`;
  });

  // ---- Test/automation surface
  (window as unknown as { __spike: unknown }).__spike = {
    ready: true,
    build: BUILD_ID,
    config,
    env,
    report,
    character,
    input,
    loop,
    touch,
    metrics,
    world,
    blade,
    bladeInfo,
    combatSummary,
    combatLog,
    sfx,
    fx,
    scene,
    /** Rig FK reference (character space) for runtime animation/hitbox sync checks. */
    fkTips: (clip: string, t: number) => bladeTips(clip, t),
    gpuTimerApi: () => ({ getGPUFrameTimeCounter: typeof (engine as unknown as { getGPUFrameTimeCounter?: unknown }).getGPUFrameTimeCounter, lastSecAvgMs: gpuInfo().gpuFrameMsLastSecAvg }),
    tipWorld: (side: "right" | "left") => {
      const v = blade.tipWorld(side);
      return { x: v.x, y: v.y, z: v.z };
    },
    get maxPenetration() {
      return maxPenetration;
    },
    resetPenetration() {
      maxPenetration = 0;
    },
    terrainHeight,
    teleport(x: number, z: number) {
      Object.assign(character, { x, z, y: terrainHeight(x, z) + 0.01, vx: 0, vy: 0, vz: 0, grounded: true });
      Object.assign(prev, { x, y: character.y, z, yaw: character.yaw });
      tp.skipNextFrame = true;
    },
    cameraTarget: () => ({ x: spike.camera.target.x, y: spike.camera.target.y, z: spike.camera.target.z }),
    sceneInfo: () => ({
      meshes: scene.meshes.length,
      materials: scene.materials.map((m) => `${m.getClassName()}:${m.name}`),
      textures: scene.textures.map((t) => `${t.getClassName()}:${t.name || "(unnamed)"}`),
      animationGroups: scene.animationGroups.map((g) => g.name),
      playingAnimation: blade.current,
      shadowCasters: spike.shadows.getShadowMap()?.renderList?.length ?? 0,
      lights: scene.lights.map((l) => l.getClassName()),
      pbrTextureSlots: scene.materials.map((m) => {
        const pm = m as unknown as Record<string, { name?: string; isReady?: () => boolean } | null>;
        const slots: Record<string, string> = {};
        for (const k of ["albedoTexture", "metallicTexture", "bumpTexture", "ambientTexture"]) {
          const t = pm[k];
          if (t) slots[k] = `${t.name || "(unnamed)"}|ready=${String(t.isReady?.())}`;
        }
        return { material: m.name, slots };
      }),
    }),
    gl: () => engine._gl,
    saveNow,
    loadNow,
    runStorageSelfTest,
    verify,
    verifyApp,
    device,
    frameStats,
    setHz,
    tp,
    dispose() {
      window.clearInterval(sampleTimer);
      window.clearInterval(deviceTimer);
      engine.dispose();
    },
  };
  document.body.dataset.ready = "1";
}

boot().catch((e) => {
  console.error(e);
  const w = window as unknown as { __spike?: { fatal?: string } };
  if (!w.__spike) w.__spike = { fatal: `Boot failed: ${String(e)}` };
  const el = document.getElementById("fatal");
  if (el && el.style.display !== "flex") {
    el.textContent = `Boot failed: ${String(e)}`;
    el.style.display = "flex";
  }
});
