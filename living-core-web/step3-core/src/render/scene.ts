/**
 * Babylon.js adapter: test scene (terrain, obstacles, lights, shadows, GLB characters, quarter-view camera).
 */
import "@babylonjs/core/Animations/animatable";
import { ArcRotateCamera } from "@babylonjs/core/Cameras/arcRotateCamera";
import type { Engine } from "@babylonjs/core/Engines/engine";
import { DirectionalLight } from "@babylonjs/core/Lights/directionalLight";
import { HemisphericLight } from "@babylonjs/core/Lights/hemisphericLight";
import { ShadowGenerator } from "@babylonjs/core/Lights/Shadows/shadowGenerator";
import "@babylonjs/core/Lights/Shadows/shadowGeneratorSceneComponent";
import { LoadAssetContainerAsync } from "@babylonjs/core/Loading/sceneLoader";
import { PBRMaterial } from "@babylonjs/core/Materials/PBR/pbrMaterial";
import { DynamicTexture } from "@babylonjs/core/Materials/Textures/dynamicTexture";
import { Color3, Color4 } from "@babylonjs/core/Maths/math.color";
import { Vector3 } from "@babylonjs/core/Maths/math.vector";
import { CreateBox } from "@babylonjs/core/Meshes/Builders/boxBuilder";
import { CreateGround } from "@babylonjs/core/Meshes/Builders/groundBuilder";
import "@babylonjs/core/Meshes/instancedMesh";
import type { Mesh } from "@babylonjs/core/Meshes/mesh";
import { VertexData } from "@babylonjs/core/Meshes/mesh.vertexData";
import { VertexBuffer } from "@babylonjs/core/Buffers/buffer";
import { Scene } from "@babylonjs/core/scene";
import "@babylonjs/loaders/glTF";
import { OBSTACLES, WORLD_HALF_SIZE, terrainHeight } from "../core/world";
import { decodeBase64 } from "../core/base64";

export interface SceneOptions {
  shadowMapSize: number;
  modelBaseUrl: string;
  /**
   * "glb": fetch <name>.glb directly (normal static hosting).
   * "base64-txt": fetch <name>.glb.b64.txt and decode in the browser. Only for hosts that refuse to serve .glb.
   */
  modelEncoding: "glb" | "base64-txt";
}

export interface SpikeScene {
  scene: Scene;
  camera: ArcRotateCamera;
  sun: DirectionalLight;
  shadows: ShadowGenerator;
  /** World-space XZ forward of the camera (unit). */
  cameraForwardXZ: { x: number; z: number };
  /** Wall meshes by obstacle id (individual meshes so each can fade when it hides the player). */
  wallMeshes: Map<string, Mesh>;
  /**
   * Quarter-view follow. `focus` (optional) is the centroid of nearby enemies: the target shifts toward it
   * and the camera pulls back so both stay in view. `groundY` is the ground under the player (jump framing).
   */
  followTarget(x: number, y: number, z: number, frameDtSec: number, focus?: { x: number; z: number; spread: number } | null, groundY?: number): void;
  /** Camera shake impulse (metres), decays quickly. */
  shake(amount: number): void;
}

export async function fetchGlbBytes(opts: SceneOptions, file: string): Promise<Uint8Array> {
  if (opts.modelEncoding === "glb") {
    const res = await fetch(`${opts.modelBaseUrl}${file}`);
    if (!res.ok) throw new Error(`model fetch failed: ${res.status} ${file}`);
    return new Uint8Array(await res.arrayBuffer());
  }
  const res = await fetch(`${opts.modelBaseUrl}${file}.b64.txt`);
  if (!res.ok) throw new Error(`model fetch failed: ${res.status} ${file}`);
  // Decode in JS: the Artifact sandbox CSP blocks fetch() of data: URLs (issue I14).
  return decodeBase64(await res.text());
}

export async function loadGlbFromBytes(scene: Scene, bytes: Uint8Array) {
  return LoadAssetContainerAsync(bytes, scene, { pluginExtension: ".glb" });
}

export const CAMERA_ALPHA = (-3 * Math.PI) / 4;
export const CAMERA_BETA = 0.95;

function makeGridTexture(scene: Scene): DynamicTexture {
  const size = 512;
  const tex = new DynamicTexture("terrainGrid", { width: size, height: size }, scene, true);
  const ctx = tex.getContext();
  ctx.fillStyle = "#7aa060";
  ctx.fillRect(0, 0, size, size);
  ctx.fillStyle = "#5b7d45";
  for (let i = 0; i < 8; i++) for (let j = 0; j < 8; j++) if ((i + j) % 2 === 0) ctx.fillRect(i * 64, j * 64, 64, 64);
  ctx.strokeStyle = "#4e6a3d";
  ctx.lineWidth = 3;
  ctx.strokeRect(0, 0, size, size);
  tex.update(true);
  tex.uScale = 20;
  tex.vScale = 20;
  return tex;
}

function buildTerrain(scene: Scene): Mesh {
  const size = WORLD_HALF_SIZE * 2;
  const ground = CreateGround("terrain", { width: size, height: size, subdivisions: 80, updatable: true }, scene);
  const positions = ground.getVerticesData(VertexBuffer.PositionKind);
  const indices = ground.getIndices();
  if (!positions || !indices) throw new Error("terrain vertex data missing");
  for (let i = 0; i < positions.length; i += 3) positions[i + 1] = terrainHeight(positions[i]!, positions[i + 2]!);
  const normals: number[] = [];
  VertexData.ComputeNormals(positions, indices, normals);
  ground.updateVerticesData(VertexBuffer.PositionKind, positions);
  ground.updateVerticesData(VertexBuffer.NormalKind, normals);
  ground.refreshBoundingInfo();
  const mat = new PBRMaterial("terrainMat", scene);
  mat.albedoTexture = makeGridTexture(scene);
  mat.metallic = 0;
  mat.roughness = 0.95;
  ground.material = mat;
  ground.receiveShadows = true;
  ground.freezeWorldMatrix();
  return ground;
}

function buildObstacles(scene: Scene, shadows: ShadowGenerator): Map<string, Mesh> {
  const wallMat = new PBRMaterial("wallMat", scene);
  wallMat.albedoColor = new Color3(0.55, 0.56, 0.6);
  wallMat.metallic = 0.05;
  wallMat.roughness = 0.7;
  const platMat = new PBRMaterial("platformMat", scene);
  platMat.albedoColor = new Color3(0.85, 0.5, 0.2);
  platMat.metallic = 0.3;
  platMat.roughness = 0.45;

  const platSrc = CreateBox("platSrc", { size: 1 }, scene);
  platSrc.material = platMat;
  platSrc.receiveShadows = true;
  platSrc.isVisible = false; // only instances are drawn
  shadows.addShadowCaster(platSrc, true);
  const walls = new Map<string, Mesh>();
  for (const o of OBSTACLES) {
    const isPlatform = o.topY - terrainHeight((o.minX + o.maxX) / 2, (o.minZ + o.maxZ) / 2) < 2;
    const sx = o.maxX - o.minX;
    const sy = o.topY - o.bottomY;
    const sz = o.maxZ - o.minZ;
    const px = (o.minX + o.maxX) / 2;
    const py = (o.topY + o.bottomY) / 2;
    const pz = (o.minZ + o.maxZ) / 2;
    if (isPlatform) {
      const inst = platSrc.createInstance(`obs_${o.id}`);
      inst.scaling.set(sx, sy, sz);
      inst.position.set(px, py, pz);
      inst.freezeWorldMatrix();
    } else {
      // Tall walls are separate meshes so a wall hiding the player can be faded on its own (STEP 2 camera).
      const m = CreateBox(`obs_${o.id}`, { width: sx, height: sy, depth: sz }, scene);
      m.position.set(px, py, pz);
      m.material = wallMat;
      m.receiveShadows = true;
      shadows.addShadowCaster(m, false);
      m.freezeWorldMatrix();
      walls.set(o.id, m);
    }
  }
  return walls;
}

export function createSpikeScene(engine: Engine, opts: SceneOptions): SpikeScene {
  const scene = new Scene(engine);
  scene.clearColor = new Color4(0.62, 0.75, 0.88, 1);
  scene.ambientColor = new Color3(0.2, 0.2, 0.2);

  const camera = new ArcRotateCamera("quarterCam", CAMERA_ALPHA, CAMERA_BETA, 16, new Vector3(0, 1, 0), scene);
  camera.minZ = 0.1;
  camera.maxZ = 200;
  camera.fov = 0.8;
  // Fixed quarter view direction (kept from STEP 1): no orbit control, keeps touch input unambiguous.

  const hemi = new HemisphericLight("hemi", new Vector3(0.2, 1, 0.1), scene);
  hemi.intensity = 0.7;
  hemi.groundColor = new Color3(0.3, 0.32, 0.28);
  const sun = new DirectionalLight("sun", new Vector3(-0.5, -1, -0.35).normalize(), scene);
  sun.intensity = 3;
  sun.shadowFrustumSize = 36;
  sun.shadowMinZ = 1;
  sun.shadowMaxZ = 120;

  const shadows = new ShadowGenerator(opts.shadowMapSize, sun);
  shadows.usePercentageCloserFiltering = true;
  shadows.filteringQuality = ShadowGenerator.QUALITY_MEDIUM;
  shadows.bias = 0.002;
  shadows.normalBias = 0.02;

  buildTerrain(scene);
  const wallMeshes = buildObstacles(scene, shadows);

  const fwd = { x: -Math.cos(CAMERA_ALPHA), z: -Math.sin(CAMERA_ALPHA) };
  const fl = Math.hypot(fwd.x, fwd.z);
  const cameraForwardXZ = { x: fwd.x / fl, z: fwd.z / fl };

  let shakeAmp = 0;
  let shakeT = 0;
  let radius = 16;
  const followTarget = (x: number, y: number, z: number, dt: number, focus?: { x: number; z: number; spread: number } | null, groundY?: number) => {
    const k = 1 - Math.exp(-10 * Math.min(dt, 0.1));
    const kSlow = 1 - Math.exp(-4 * Math.min(dt, 0.1));
    // Combat framing: shift toward the enemies' centroid (max 35%) and pull back with their spread.
    let tx = x;
    let tz = z;
    let wantR = 16;
    if (focus) {
      tx = x + (focus.x - x) * 0.35;
      tz = z + (focus.z - z) * 0.35;
      wantR = Math.min(21, 16 + focus.spread * 0.5);
    }
    // Jump framing: aim between the player and the ground below so both apex and landing spot stay visible.
    const gy = groundY ?? y;
    const ty = Math.max(gy, y - (y - gy) * 0.45) + 0.8;
    radius += (wantR - radius) * kSlow;
    camera.radius = radius;
    const t = camera.target;
    shakeT += dt;
    shakeAmp *= Math.exp(-14 * Math.min(dt, 0.1));
    const sx = shakeAmp * Math.sin(shakeT * 91);
    const sy = shakeAmp * Math.sin(shakeT * 77 + 1.3);
    // STEP 3-A: translate only. cloneAlphaBetaRadius=true keeps alpha/beta/radius (default false rebuilt them
    // from the old position every frame, which drifted alpha: W9 FAIL). allowSamePosition=true keeps behavior identical.
    camera.setTarget(new Vector3(t.x + (tx - t.x) * k + sx, t.y + (ty - t.y) * k + sy, t.z + (tz - t.z) * k), false, true, true);
    camera.alpha = CAMERA_ALPHA;
    camera.beta = CAMERA_BETA;
    // Keep the shadow frustum centred on the player.
    sun.position.set(x - sun.direction.x * 40, y - sun.direction.y * 40, z - sun.direction.z * 40);
  };
  const shake = (amount: number) => {
    shakeAmp = Math.min(0.35, shakeAmp + amount);
  };

  return { scene, camera, sun, shadows, cameraForwardXZ, wallMeshes, followTarget, shake };
}
