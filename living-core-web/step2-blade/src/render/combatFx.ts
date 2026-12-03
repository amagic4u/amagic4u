/**
 * Training targets, combat effects and floating damage numbers (Babylon adapter).
 * All visuals here are verification placeholders built from primitives (no external assets).
 */
import { StandardMaterial } from "@babylonjs/core/Materials/standardMaterial";
import { Color3 } from "@babylonjs/core/Maths/math.color";
import { Matrix, Vector3 } from "@babylonjs/core/Maths/math.vector";
import { Viewport } from "@babylonjs/core/Maths/math.viewport";
import { CreateCylinder } from "@babylonjs/core/Meshes/Builders/cylinderBuilder";
import { CreateDisc } from "@babylonjs/core/Meshes/Builders/discBuilder";
import { CreatePlane } from "@babylonjs/core/Meshes/Builders/planeBuilder";
import { CreateSphere } from "@babylonjs/core/Meshes/Builders/sphereBuilder";
import { CreateTorus } from "@babylonjs/core/Meshes/Builders/torusBuilder";
import { Mesh } from "@babylonjs/core/Meshes/mesh";
import { TrailMesh } from "@babylonjs/core/Meshes/trailMesh";
import { TransformNode } from "@babylonjs/core/Meshes/transformNode";
import type { Scene } from "@babylonjs/core/scene";
import type { Camera } from "@babylonjs/core/Cameras/camera";
import type { ShadowGenerator } from "@babylonjs/core/Lights/Shadows/shadowGenerator";
import type { CombatEvent, CombatWorld, Target } from "../game/combat";
import { DRONE } from "../game/combat";
import { HEAVY, MOVES } from "../game/moves";

/** A killed target shrinks away during its first 0.6 s, then stays hidden until it respawns. */
const TARGET_FADE_SEC = 2.4;

function emissiveMat(scene: Scene, name: string, c: Color3, alpha = 1): StandardMaterial {
  const m = new StandardMaterial(name, scene);
  m.disableLighting = true;
  m.emissiveColor = c;
  m.diffuseColor = Color3.Black();
  m.specularColor = Color3.Black();
  m.alpha = alpha;
  m.backFaceCulling = false;
  return m;
}

interface TargetVisual {
  root: TransformNode;
  tilt: TransformNode;
  body: Mesh;
  mat: StandardMaterial;
  baseColor: Color3;
  hpFill: Mesh;
  hpRoot: TransformNode;
  telegraph: Mesh | null;
}

export interface CombatFx {
  sync(w: CombatWorld, alpha: number, prevTargets: Map<string, { x: number; y: number; z: number }>, frameDt: number): void;
  onEvents(events: CombatEvent[], w: CombatWorld): void;
  setTrails(on: boolean): void;
  updatePlayerFx(w: CombatWorld, px: number, py: number, pz: number, groundY: number, frameDt: number): void;
  updateDamageNumbers(camera: Camera, frameDt: number): void;
  targetVisualCount(): number;
}

export function createCombatFx(
  scene: Scene,
  shadows: ShadowGenerator,
  world: CombatWorld,
  tips: { right: TransformNode; left: TransformNode },
  overlay: HTMLElement,
): CombatFx {
  const cyan = new Color3(0.1, 0.85, 1);

  // ---- Targets
  const visuals = new Map<string, TargetVisual>();
  const hpBgMat = emissiveMat(scene, "hpBg", new Color3(0.08, 0.08, 0.1), 0.85);
  const hpFillMat = emissiveMat(scene, "hpFill", new Color3(0.95, 0.35, 0.3));
  for (const t of world.targets) {
    const root = new TransformNode(`target_${t.id}`, scene);
    const tilt = new TransformNode(`targetTilt_${t.id}`, scene);
    tilt.parent = root;
    const mat = new StandardMaterial(`targetMat_${t.id}`, scene);
    const baseColor = t.kind === "drone" ? new Color3(0.45, 0.42, 0.62) : new Color3(0.78, 0.62, 0.42);
    mat.diffuseColor = baseColor;
    mat.specularColor = new Color3(0.15, 0.15, 0.15);
    let body: Mesh;
    let telegraph: Mesh | null = null;
    if (t.kind === "dummy") {
      body = CreateCylinder(`targetBody_${t.id}`, { height: t.height - 0.35, diameterTop: t.radius * 1.6, diameterBottom: t.radius * 2, tessellation: 14 }, scene);
      body.position.y = (t.height - 0.35) / 2;
      const head = CreateSphere(`targetHead_${t.id}`, { diameter: 0.5, segments: 8 }, scene);
      head.parent = body;
      head.position.y = (t.height - 0.35) / 2 + 0.2;
      head.material = mat;
      shadows.addShadowCaster(head, false);
      const band = CreateTorus(`targetBand_${t.id}`, { diameter: t.radius * 1.85, thickness: 0.06, tessellation: 18 }, scene);
      band.parent = body;
      band.position.y = 0.15;
      band.material = emissiveMat(scene, `targetBandMat_${t.id}`, new Color3(0.9, 0.25, 0.2));
    } else {
      body = CreateSphere(`targetBody_${t.id}`, { diameter: t.radius * 2, segments: 12 }, scene);
      body.position.y = 0.9;
      const ring = CreateTorus(`droneRing_${t.id}`, { diameter: t.radius * 2.6, thickness: 0.08, tessellation: 24 }, scene);
      ring.parent = body;
      ring.material = emissiveMat(scene, `droneRingMat_${t.id}`, new Color3(0.8, 0.3, 1));
      telegraph = CreateTorus(`droneTelegraph_${t.id}`, { diameter: (DRONE.radius + 0.45) * 2, thickness: 0.12, tessellation: 48 }, scene);
      telegraph.material = emissiveMat(scene, `droneTelegraphMat_${t.id}`, new Color3(1, 0.2, 0.25), 0.6);
      telegraph.parent = root;
      telegraph.position.y = 0.06;
      telegraph.isVisible = false;
    }
    body.parent = tilt;
    body.material = mat;
    shadows.addShadowCaster(body, false);
    body.receiveShadows = true;
    const hpRoot = new TransformNode(`hpRoot_${t.id}`, scene);
    hpRoot.parent = root;
    hpRoot.position.y = t.height + 0.45;
    hpRoot.billboardMode = TransformNode.BILLBOARDMODE_ALL;
    const hpBg = CreatePlane(`hpBg_${t.id}`, { width: 1.1, height: 0.13 }, scene);
    hpBg.parent = hpRoot;
    hpBg.material = hpBgMat;
    const hpFill = CreatePlane(`hpFill_${t.id}`, { width: 1.04, height: 0.08 }, scene);
    hpFill.parent = hpRoot;
    hpFill.position.z = -0.01;
    hpFill.material = hpFillMat;
    visuals.set(t.id, { root, tilt, body, mat, baseColor, hpFill, hpRoot, telegraph });
  }

  // ---- Blade trails
  const trailMat = emissiveMat(scene, "bladeTrailMat", cyan, 0.55);
  const trails = [tips.right, tips.left].map((n, i) => {
    const tr = new TrailMesh(`bladeTrail_${i}`, n, scene, { diameter: 0.14, length: 16, autoStart: false });
    tr.material = trailMat;
    tr.isVisible = false;
    tr.isPickable = false;
    return tr;
  });
  let trailsOn = false;

  // ---- Sparks (pooled billboards)
  const sparkMat = emissiveMat(scene, "sparkMat", new Color3(1, 0.95, 0.7));
  const heavySparkMat = emissiveMat(scene, "heavySparkMat", new Color3(0.4, 1, 1));
  const sparks = Array.from({ length: 32 }, (_, i) => {
    const m = CreateDisc(`spark_${i}`, { radius: 0.09, tessellation: 6 }, scene);
    m.billboardMode = Mesh.BILLBOARDMODE_ALL;
    m.material = sparkMat;
    m.isVisible = false;
    m.isPickable = false;
    return { m, vx: 0, vy: 0, vz: 0, life: 0, max: 0.25 };
  });
  let sparkNext = 0;
  const burst = (x: number, y: number, z: number, n: number, heavy: boolean) => {
    for (let i = 0; i < n; i++) {
      const s = sparks[sparkNext]!;
      sparkNext = (sparkNext + 1) % sparks.length;
      const a = (i / n) * Math.PI * 2 + Math.random() * 0.5;
      const sp = heavy ? 6 : 4;
      s.m.position.set(x, y, z);
      s.vx = Math.cos(a) * sp;
      s.vz = Math.sin(a) * sp;
      s.vy = 2 + Math.random() * 2;
      s.life = s.max = heavy ? 0.35 : 0.22;
      s.m.material = heavy ? heavySparkMat : sparkMat;
      s.m.scaling.setAll(heavy ? 1.6 : 1);
      s.m.isVisible = true;
    }
  };

  // ---- Storm Breaker vortex (character-unique cyan energy: two counter-rotating rings + floor disc)
  const stormRoot = new TransformNode("stormFx", scene);
  const stormMat = emissiveMat(scene, "stormMat", cyan, 0.5);
  const stormRingA = CreateTorus("stormRingA", { diameter: MOVES.STORM.shape.range * 2, thickness: 0.1, tessellation: 64 }, scene);
  const stormRingB = CreateTorus("stormRingB", { diameter: MOVES.STORM.shape.range * 1.4, thickness: 0.08, tessellation: 48 }, scene);
  const stormFloor = CreateDisc("stormFloor", { radius: MOVES.STORM.shape.range, tessellation: 48 }, scene);
  stormFloor.rotation.x = Math.PI / 2;
  stormFloor.material = emissiveMat(scene, "stormFloorMat", new Color3(0.05, 0.45, 0.6), 0.22);
  for (const m of [stormRingA, stormRingB]) m.material = stormMat;
  for (const m of [stormRingA, stormRingB, stormFloor]) {
    m.parent = stormRoot;
    m.isPickable = false;
  }
  stormRoot.setEnabled(false);
  let stormFlash = 0;

  // ---- Heavy charge ring, landing marker
  const chargeRing = CreateTorus("chargeRing", { diameter: 1.6, thickness: 0.06, tessellation: 40 }, scene);
  chargeRing.material = emissiveMat(scene, "chargeRingMat", cyan, 0.8);
  chargeRing.isVisible = false;
  const landMark = CreateDisc("landingMarker", { radius: 0.45, tessellation: 24 }, scene);
  landMark.rotation.x = Math.PI / 2;
  landMark.material = emissiveMat(scene, "landingMarkerMat", new Color3(0.1, 0.7, 0.9), 0.45);
  landMark.isVisible = false;

  // ---- Floating damage numbers (DOM, pooled)
  const numLayer = document.createElement("div");
  numLayer.className = "dmg-layer";
  overlay.appendChild(numLayer);
  const nums = Array.from({ length: 16 }, () => {
    const el = document.createElement("div");
    el.className = "dmg";
    el.style.display = "none";
    numLayer.appendChild(el);
    return { el, x: 0, y: 0, z: 0, life: 0 };
  });
  let numNext = 0;
  const vp = new Viewport(0, 0, 1, 1);
  const tmp = new Vector3();

  const fx: CombatFx = {
    sync(w, alpha, prevT) {
      for (const t of w.targets) {
        const v = visuals.get(t.id)!;
        const p = prevT.get(t.id) ?? t;
        v.root.position.set(p.x + (t.x - p.x) * alpha, p.y + (t.y - p.y) * alpha, p.z + (t.z - p.z) * alpha);
        v.root.setEnabled(t.alive || t.respawnT > TARGET_FADE_SEC);
        if (!t.alive) {
          const k = Math.max(0, (t.respawnT - TARGET_FADE_SEC) / (3 - TARGET_FADE_SEC));
          v.tilt.scaling.setAll(Math.max(0.01, k));
        } else v.tilt.scaling.setAll(1);
        // Hit reaction: recoil away from the hit direction, decaying; heavy hits recoil harder.
        const rec = Math.exp(-t.sinceHit * 7) * (t.lastHitHeavy ? 0.75 : 0.38) + (t.hitstun > 0 ? 0.08 : 0);
        v.tilt.rotation.x = t.lastHitDirZ * rec;
        v.tilt.rotation.z = -t.lastHitDirX * rec;
        const flash = Math.max(0, 1 - t.sinceHit / 0.12);
        v.mat.emissiveColor = new Color3(flash, flash, flash);
        v.mat.diffuseColor = t.hitstun > 0 ? Color3.Lerp(v.baseColor, new Color3(1, 0.4, 0.35), 0.4) : v.baseColor;
        v.hpFill.scaling.x = Math.max(0.001, t.hp / t.maxHp);
        v.hpFill.position.x = -(1 - Math.max(0, t.hp / t.maxHp)) * 0.52;
        v.hpRoot.setEnabled(t.alive && t.hp < t.maxHp);
        if (t.kind === "drone") v.body.position.y = 0.9 + Math.sin(w.time * 3) * 0.08;
        if (v.telegraph) {
          const charging = t.alive && t.pulseT >= DRONE.chargeSec;
          v.telegraph.isVisible = charging;
          if (charging) {
            const k = (t.pulseT - DRONE.chargeSec) / DRONE.warnSec;
            (v.telegraph.material as StandardMaterial).alpha = 0.25 + 0.6 * k;
            v.telegraph.scaling.setAll(0.6 + 0.4 * k);
          }
        }
      }
    },
    onEvents(events, w) {
      for (const e of events) {
        if (e.type === "hit") {
          burst(e.x, e.y, e.z, e.heavy ? 10 : 5, e.heavy);
          const n = nums[numNext]!;
          numNext = (numNext + 1) % nums.length;
          n.x = e.x;
          n.y = e.y + 0.4;
          n.z = e.z;
          n.life = 0.8;
          n.el.textContent = String(e.damage);
          n.el.className = e.heavy ? "dmg heavy" : "dmg";
          n.el.style.display = "block";
          if (e.move === "STORM") stormFlash = 1;
        } else if (e.type === "pulse" && e.hitPlayer) {
          burst(w.player.ch.x, w.player.ch.y + 1, w.player.ch.z, 6, false);
        }
      }
    },
    setTrails(on) {
      if (on === trailsOn) return;
      trailsOn = on;
      for (const t of trails) {
        if (on) {
          t.reset();
          t.start();
        } else t.stop();
        t.isVisible = on;
      }
    },
    updatePlayerFx(w, px, py, pz, groundY, frameDt) {
      const p = w.player;
      // Storm Breaker vortex
      const storm = p.action === "storm";
      stormRoot.setEnabled(storm);
      if (storm) {
        stormRoot.position.set(px, py + 0.05, pz);
        stormRingA.position.y = 0.85;
        stormRingB.position.y = 0.5 + 0.3 * Math.sin(p.t * 12);
        stormRingA.rotation.y = p.t * 9;
        stormRingB.rotation.y = -p.t * 13;
        const grow = Math.min(1, p.t / MOVES.STORM.startup);
        stormRingA.scaling.setAll(0.3 + 0.7 * grow);
        stormFlash = Math.max(0, stormFlash - frameDt * 6);
        stormMat.alpha = 0.45 + 0.4 * stormFlash;
      }
      // Heavy charge ring
      const charging = p.action === "heavyCharge";
      chargeRing.isVisible = charging;
      if (charging) {
        const k = Math.min(1, p.chargeT / HEAVY.maxCharge);
        chargeRing.position.set(px, py + 0.05, pz);
        chargeRing.scaling.setAll(1.6 - 0.9 * k);
        (chargeRing.material as StandardMaterial).alpha = p.chargeT >= HEAVY.minCharge ? 0.95 : 0.4;
      }
      // Landing marker: ground point under an airborne player
      const airH = py - groundY;
      landMark.isVisible = !p.ch.grounded && airH > 0.2;
      if (landMark.isVisible) {
        landMark.position.set(px, groundY + 0.04, pz);
        landMark.scaling.setAll(Math.max(0.5, 1.2 - airH * 0.2));
      }
      // Sparks
      for (const s of sparks) {
        if (s.life <= 0) continue;
        s.life -= frameDt;
        if (s.life <= 0) {
          s.m.isVisible = false;
          continue;
        }
        s.vy -= 12 * frameDt;
        s.m.position.addInPlaceFromFloats(s.vx * frameDt, s.vy * frameDt, s.vz * frameDt);
        s.m.scaling.scaleInPlace(0.96);
      }
    },
    updateDamageNumbers(camera, frameDt) {
      const eng = scene.getEngine();
      const w = eng.getRenderWidth();
      const h = eng.getRenderHeight();
      const cw = (eng.getRenderingCanvas()?.clientWidth ?? w) / w;
      const ch = (eng.getRenderingCanvas()?.clientHeight ?? h) / h;
      const vm = camera.getViewMatrix();
      const pm = camera.getProjectionMatrix();
      const tm = vm.multiply(pm);
      for (const n of nums) {
        if (n.life <= 0) continue;
        n.life -= frameDt;
        if (n.life <= 0) {
          n.el.style.display = "none";
          continue;
        }
        n.y += frameDt * 1.2;
        Vector3.ProjectToRef(new Vector3(n.x, n.y, n.z), Matrix.IdentityReadOnly, tm, vp.toGlobal(w, h), tmp);
        n.el.style.transform = `translate(${(tmp.x * cw).toFixed(1)}px, ${(tmp.y * ch).toFixed(1)}px) translate(-50%, -50%)`;
        n.el.style.opacity = String(Math.min(1, n.life / 0.3));
      }
    },
    targetVisualCount: () => visuals.size,
  };
  return fx;
}

export type { Target };
