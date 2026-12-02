/**
 * Babylon.js adapter: test scene (terrain, obstacles, lights, shadows, GLB characters, quarter-view camera).
 */
import type { AnimationGroup } from "@babylonjs/core/Animations/animationGroup";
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
import type { AbstractMesh } from "@babylonjs/core/Meshes/abstractMesh";
import { CreateBox } from "@babylonjs/core/Meshes/Builders/boxBuilder";
import { CreateGround } from "@babylonjs/core/Meshes/Builders/groundBuilder";
import "@babylonjs/core/Meshes/instancedMesh";
import type { Mesh } from "@babylonjs/core/Meshes/mesh";
import { VertexData } from "@babylonjs/core/Meshes/mesh.vertexData";
import { TransformNode } from "@babylonjs/core/Meshes/transformNode";
import { VertexBuffer } from "@babylonjs/core/Buffers/buffer";
import { Scene } from "@babylonjs/core/scene";
import "@babylonjs/loaders/glTF";
import { OBSTACLES, WORLD_HALF_SIZE, terrainHeight } from "../core/world";

export interface SceneOptions {
  shadowMapSize: number;
  modelBaseUrl: string;
  /**
   * "glb": fetch <name>.glb directly (normal static hosting).
   * "base64-txt": fetch <name>.glb.b64.txt and decode in the browser. Only for hosts that refuse to serve .glb.
   */
  modelEncoding: "glb" | "base64-txt";
}

export interface CharacterVisual {
  root: TransformNode;
  groups: Record<string, AnimationGroup>;
  current: string | null;
  setLocomotion(horizontalSpeed: number, grounded: boolean): void;
}

export interface SpikeScene {
  scene: Scene;
  camera: ArcRotateCamera;
  sun: DirectionalLight;
  shadows: ShadowGenerator;
  /** World-space XZ forward of the camera (unit). */
  cameraForwardXZ: { x: number; z: number };
  loadPlayer(): Promise<CharacterVisual>;
  loadProps(): Promise<number>;
  followTarget(x: number, y: number, z: number, frameDtSec: number): void;
}

async function loadGlbContainer(scene: Scene, opts: SceneOptions, file: string) {
  if (opts.modelEncoding === "glb") return LoadAssetContainerAsync(`${opts.modelBaseUrl}${file}`, scene);
  const res = await fetch(`${opts.modelBaseUrl}${file}.b64.txt`);
  if (!res.ok) throw new Error(`model fetch failed: ${res.status} ${file}`);
  const b64 = (await res.text()).trim();
  // Native base64 decode through a data: URL (no large JS string loops).
  const bytes = new Uint8Array(await (await fetch(`data:application/octet-stream;base64,${b64}`)).arrayBuffer());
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

function buildObstacles(scene: Scene, shadows: ShadowGenerator): void {
  const wallMat = new PBRMaterial("wallMat", scene);
  wallMat.albedoColor = new Color3(0.55, 0.56, 0.6);
  wallMat.metallic = 0.05;
  wallMat.roughness = 0.7;
  const platMat = new PBRMaterial("platformMat", scene);
  platMat.albedoColor = new Color3(0.85, 0.5, 0.2);
  platMat.metallic = 0.3;
  platMat.roughness = 0.45;

  const wallSrc = CreateBox("wallSrc", { size: 1 }, scene);
  wallSrc.material = wallMat;
  const platSrc = CreateBox("platSrc", { size: 1 }, scene);
  platSrc.material = platMat;
  for (const src of [wallSrc, platSrc]) {
    src.receiveShadows = true;
    src.isVisible = false; // only instances are drawn
    shadows.addShadowCaster(src, true);
  }
  for (const o of OBSTACLES) {
    const isPlatform = o.topY - terrainHeight((o.minX + o.maxX) / 2, (o.minZ + o.maxZ) / 2) < 2;
    const inst = (isPlatform ? platSrc : wallSrc).createInstance(`obs_${o.id}`);
    inst.scaling.set(o.maxX - o.minX, o.topY - o.bottomY, o.maxZ - o.minZ);
    inst.position.set((o.minX + o.maxX) / 2, (o.topY + o.bottomY) / 2, (o.minZ + o.maxZ) / 2);
    inst.freezeWorldMatrix();
  }
}

/** Scale a loaded hierarchy so its bounding height equals targetHeight and its feet sit at y=0. */
function normalizeHeight(root: TransformNode, targetHeight: number): void {
  const { min, max } = root.getHierarchyBoundingVectors(true);
  const h = max.y - min.y;
  if (h > 0) {
    const k = targetHeight / h;
    root.scaling.scaleInPlace(k);
    root.computeWorldMatrix(true);
    const b = root.getHierarchyBoundingVectors(true);
    root.position.y -= b.min.y;
  }
}

export function createSpikeScene(engine: Engine, opts: SceneOptions): SpikeScene {
  const scene = new Scene(engine);
  scene.clearColor = new Color4(0.62, 0.75, 0.88, 1);
  scene.ambientColor = new Color3(0.2, 0.2, 0.2);

  const camera = new ArcRotateCamera("quarterCam", CAMERA_ALPHA, CAMERA_BETA, 16, new Vector3(0, 1, 0), scene);
  camera.minZ = 0.1;
  camera.maxZ = 200;
  camera.fov = 0.8;
  // Fixed quarter view: no orbit control in STEP 1 (keeps touch input unambiguous).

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
  buildObstacles(scene, shadows);

  const fwd = { x: -Math.cos(CAMERA_ALPHA), z: -Math.sin(CAMERA_ALPHA) };
  const fl = Math.hypot(fwd.x, fwd.z);
  const cameraForwardXZ = { x: fwd.x / fl, z: fwd.z / fl };

  const followTarget = (x: number, y: number, z: number, dt: number) => {
    const k = 1 - Math.exp(-10 * Math.min(dt, 0.1));
    const t = camera.target;
    camera.setTarget(new Vector3(t.x + (x - t.x) * k, t.y + (y + 0.8 - t.y) * k, t.z + (z - t.z) * k));
    // Keep the shadow frustum centred on the player.
    sun.position.set(x - sun.direction.x * 40, y - sun.direction.y * 40, z - sun.direction.z * 40);
  };

  const loadPlayer = async (): Promise<CharacterVisual> => {
    const container = await loadGlbContainer(scene, opts, "Fox.glb");
    container.addAllToScene();
    const gltfRoot = container.meshes[0] as AbstractMesh;
    const root = new TransformNode("player", scene);
    const pivot = new TransformNode("playerPivot", scene);
    pivot.parent = root;
    gltfRoot.parent = pivot;
    normalizeHeight(pivot, 1.0);
    for (const m of container.meshes) {
      shadows.addShadowCaster(m, false);
      m.receiveShadows = true;
    }
    const groups: Record<string, AnimationGroup> = {};
    for (const g of container.animationGroups) {
      g.stop();
      g.enableBlending = true;
      g.blendingSpeed = 0.1;
      groups[g.name] = g;
    }
    const visual: CharacterVisual = {
      root,
      groups,
      current: null,
      setLocomotion(speed: number, grounded: boolean) {
        const want = !grounded ? "Run" : speed < 0.3 ? "Survey" : speed < 3.5 ? "Walk" : "Run";
        const g = groups[want];
        if (!g) return;
        if (visual.current !== want) {
          for (const [n, other] of Object.entries(groups)) if (n !== want) other.stop();
          g.start(true, 1);
          visual.current = want;
        }
        if (want === "Walk") g.speedRatio = Math.max(0.6, speed / 2.2);
        else if (want === "Run") g.speedRatio = grounded ? Math.max(0.8, speed / 5.5) : 0.6;
        else g.speedRatio = 1;
      },
    };
    visual.setLocomotion(0, true);
    return visual;
  };

  const loadProps = async (): Promise<number> => {
    const container = await loadGlbContainer(scene, opts, "Avocado.glb");
    const spots: [number, number][] = [
      [3, -4],
      [-3, -9],
      [10, 6],
      [-16, 10],
      [18, -18],
      [-4, 18],
    ];
    let n = 0;
    for (const [x, z] of spots) {
      const inst = container.instantiateModelsToScene((s) => `avocado_${n}_${s}`, false);
      const root = inst.rootNodes[0] as TransformNode;
      const holder = new TransformNode(`avocadoHolder_${n}`, scene);
      root.parent = holder;
      normalizeHeight(holder, 0.9);
      holder.position.set(x, terrainHeight(x, z), z);
      holder.rotation.y = n * 1.1;
      for (const m of holder.getChildMeshes()) {
        shadows.addShadowCaster(m, false);
        m.receiveShadows = true;
      }
      n++;
    }
    return n;
  };

  return { scene, camera, sun, shadows, cameraForwardXZ, loadPlayer, loadProps, followTarget };
}
