/**
 * STEP 1 technical verification entry point.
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
import { EngineInstrumentation } from "@babylonjs/core/Instrumentation/engineInstrumentation";
import { SceneInstrumentation } from "@babylonjs/core/Instrumentation/sceneInstrumentation";
import { FixedStepLoop, defaultLoopConfig } from "./core/loop";
import { InputBuffer } from "./core/input";
import { createCharacter, stepCharacter, DEFAULT_CHARACTER_PARAMS, type CharacterState } from "./core/character";
import { terrainHeight, OBSTACLES } from "./core/world";
import { attachKeyboard, createTouchControls } from "./input/devices";
import { createSpikeScene, type CharacterVisual } from "./render/scene";
import { Metrics, collectEnvironment, jsHeapMB } from "./perf/metrics";
import { SaveStore, requestPersistence, SAVE_DB_NAME, type SaveDataV2 } from "./save/saveStore";
import { runStorageSelfTest } from "./save/selfTest";

const BUILD_ID = "step1-spike-0.1.0";

const params = new URLSearchParams(location.search);
const num = (k: string, d: number, lo: number, hi: number) => {
  const v = Number(params.get(k));
  return params.has(k) && Number.isFinite(v) ? Math.max(lo, Math.min(hi, v)) : d;
};
const coarse = matchMedia("(pointer: coarse)").matches;
const config = {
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

  const spike = createSpikeScene(engine, { shadowMapSize: config.shadowMapSize, modelBaseUrl: "./assets/models/", modelEncoding: import.meta.env.MODE === "artifact" ? "base64-txt" : "glb" });
  const { scene } = spike;
  const sceneInstr = new SceneInstrumentation(scene);
  sceneInstr.captureFrameTime = true;
  const engineInstr = new EngineInstrumentation(engine);
  try {
    engineInstr.captureGPUFrameTime = true;
  } catch (e) {
    metrics.event("gpu-timer-unavailable", String(e));
  }

  const env = collectEnvironment(engine.getGlInfo(), engine.webGLVersion, {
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

  // ---- Simulation state
  const input = new InputBuffer();
  const character: CharacterState = createCharacter(0, 0);
  const prev = { x: character.x, y: character.y, z: character.z, yaw: character.yaw };
  const fwd = spike.cameraForwardXZ;
  const right = { x: fwd.z, z: -fwd.x };
  let playTimeSec = 0;
  let maxPenetration = 0;

  const loopCfg = defaultLoopConfig(config.hz);
  const loop = new FixedStepLoop(loopCfg, (dt) => {
    prev.x = character.x;
    prev.y = character.y;
    prev.z = character.z;
    prev.yaw = character.yaw;
    const snap = input.sampleForStep();
    const wx = right.x * snap.moveX + fwd.x * snap.moveY;
    const wz = right.z * snap.moveX + fwd.z * snap.moveY;
    stepCharacter(character, { ...snap, worldX: wx, worldZ: wz }, dt, DEFAULT_CHARACTER_PARAMS);
    playTimeSec += dt;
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
  const hudRoot = document.getElementById("overlay")!;
  const touch = createTouchControls(input, hudRoot);
  const showTouch = (on: boolean) => touch.root.classList.toggle("visible", on);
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
      Object.assign(prev, { x: character.x, y: character.y, z: character.z, yaw: character.yaw });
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
      void saveNow("autosave");
    } else {
      loop.resume();
      lastFrame = performance.now();
      metrics.event("visible");
    }
  });
  window.addEventListener("blur", () => {
    input.clearHeld();
    touch.reset();
  });
  window.addEventListener("pagehide", () => metrics.event("pagehide"));
  window.addEventListener("resize", () => engine.resize());
  engine.onContextLostObservable.add(() => {
    loop.pause();
    metrics.event("webgl-context-lost");
  });
  engine.onContextRestoredObservable.add(() => {
    loop.resume();
    lastFrame = performance.now();
    metrics.event("webgl-context-restored");
  });

  // ---- Assets
  let player: CharacterVisual;
  try {
    player = await spike.loadPlayer();
  } catch (e) {
    fatal(`GLB load failed: ${String(e)}`);
  }
  metrics.mark("playerLoaded");
  let propsLoaded = 0;

  // ---- Autopilot (soak test)
  let autoT = 0;
  let nextAutoJump = 3;

  // ---- HUD
  const hudText = document.getElementById("hudText")!;
  if (!config.hud) document.getElementById("hud")!.style.display = "none";

  // ---- Sampling (1 Hz)
  let lastSteps = 0;
  let lastCost = 0;
  let frameMax = 0;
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
    hudText.textContent =
      `FPS ${s.fps}  frame ${s.frameTimeMs}ms  sim ${config.hz}Hz ${s.simSteps}/s\n` +
      `draw ${s.drawCalls}  tri ${s.activeTriangles}  heap ${s.jsHeapMB ?? "n/a"}MB\n` +
      `pos ${character.x.toFixed(1)},${character.y.toFixed(1)},${character.z.toFixed(1)} ${character.grounded ? "ground" : "air"}  jumps ${character.jumps}\n` +
      `WebGL${engine.webGLVersion} ${String(env.glRenderer).slice(0, 48)}`;
  }, 1000);

  // ---- Frame loop
  scene.onAfterRenderObservable.addOnce(() => {
    metrics.mark("firstFrame");
    metrics.mark("interactive");
    void spike.loadProps().then(
      (n) => {
        propsLoaded = n;
        metrics.mark("propsLoaded");
      },
      (e) => metrics.event("props-load-failed", String(e)),
    );
  });

  engine.runRenderLoop(() => {
    const now = performance.now();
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

    loop.advance(frameDt);
    const a = loop.alpha;
    const x = prev.x + (character.x - prev.x) * a;
    const y = prev.y + (character.y - prev.y) * a;
    const z = prev.z + (character.z - prev.z) * a;
    let dyaw = character.yaw - prev.yaw;
    if (dyaw > Math.PI) dyaw -= 2 * Math.PI;
    if (dyaw < -Math.PI) dyaw += 2 * Math.PI;
    player.root.position.set(x, y, z);
    player.root.rotation.y = prev.yaw + dyaw * a;
    player.setLocomotion(Math.hypot(character.vx, character.vz), character.grounded);
    spike.followTarget(x, y, z, frameDt / 1000);
    scene.render();
  });

  // ---- Buttons
  const status = document.getElementById("hudStatus")!;
  const bind = (id: string, fn: () => Promise<unknown>) =>
    document.getElementById(id)?.addEventListener("click", async () => {
      status.textContent = "...";
      try {
        status.textContent = JSON.stringify(await fn()).slice(0, 300);
      } catch (e) {
        status.textContent = `error: ${String(e)}`;
      }
    });
  const report = () => ({
    env,
    storageInfo,
    config: { ...config, loop: loopCfg },
    marks: metrics.marks,
    loopStats: { ...loop.stats },
    inputStats: { ...input.stats },
    touchStats: { ...touch.stats },
    character: { ...character },
    maxPenetration,
    propsLoaded,
    events: metrics.events,
    samples: metrics.samples.slice(-900),
  });
  bind("btnSave", () => saveNow());
  bind("btnLoad", () => loadNow());
  bind("btnSelfTest", async () => {
    const r = await runStorageSelfTest();
    return `${r.filter((c) => c.pass).length}/${r.length} PASS` + r.filter((c) => !c.pass).map((c) => ` FAIL:${c.name}`).join("");
  });
  bind("btnReport", async () => {
    const blob = new Blob([JSON.stringify(report(), null, 2)], { type: "application/json" });
    const aEl = document.createElement("a");
    aEl.href = URL.createObjectURL(blob);
    aEl.download = `livingcore-step1-report-${Date.now()}.json`;
    aEl.click();
    setTimeout(() => URL.revokeObjectURL(aEl.href), 5000);
    return "report downloaded";
  });
  bind("btnHz", async () => {
    const u = new URL(location.href);
    u.searchParams.set("hz", config.hz === 60 ? "30" : "60");
    location.href = u.toString();
    return "reloading";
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
    get propsLoaded() {
      return propsLoaded;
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
    },
    cameraTarget: () => ({ x: spike.camera.target.x, y: spike.camera.target.y, z: spike.camera.target.z }),
    sceneInfo: () => ({
      meshes: scene.meshes.length,
      materials: scene.materials.map((m) => `${m.getClassName()}:${m.name}`),
      textures: scene.textures.map((t) => `${t.getClassName()}:${t.name || "(unnamed)"}`),
      animationGroups: scene.animationGroups.map((g) => g.name),
      playingAnimation: player.current,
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
    dispose() {
      window.clearInterval(sampleTimer);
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
