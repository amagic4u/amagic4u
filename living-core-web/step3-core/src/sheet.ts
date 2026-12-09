/**
 * STEP 2.6 — design-sheet renderer (dev tool, not part of the game build).
 * Renders one BLADE view per page load, with game lighting, and sets window.__sheetReady.
 *
 * Query: model=final|final-lod1|blockout  view=front|side|back|three4|top|cam  clip=<name>  t=<s>
 *        expr=Idle|Alert|Attack|Hit|Victory  drawn=0..1  bg=#rrggbb  zoom=<half-height m>  ground=1  sectors=<move id>
 *  ty / tz = camera target height / forward offset (m)
 *  view=cam uses the in-game quarter-view direction (camera alpha/beta as the game).
 */
import { Engine } from "@babylonjs/core/Engines/engine";
import { Scene } from "@babylonjs/core/scene";
import { ArcRotateCamera } from "@babylonjs/core/Cameras/arcRotateCamera";
import { Camera } from "@babylonjs/core/Cameras/camera";
import { HemisphericLight } from "@babylonjs/core/Lights/hemisphericLight";
import { DirectionalLight } from "@babylonjs/core/Lights/directionalLight";
import { ShadowGenerator } from "@babylonjs/core/Lights/Shadows/shadowGenerator";
import "@babylonjs/core/Lights/Shadows/shadowGeneratorSceneComponent";
import { Color3, Color4 } from "@babylonjs/core/Maths/math.color";
import { Vector3 } from "@babylonjs/core/Maths/math.vector";
import { CreateGround } from "@babylonjs/core/Meshes/Builders/groundBuilder";
import { Mesh } from "@babylonjs/core/Meshes/mesh";
import { VertexData } from "@babylonjs/core/Meshes/mesh.vertexData";
import { StandardMaterial } from "@babylonjs/core/Materials/standardMaterial";
import "@babylonjs/loaders/glTF";
import { LoadAssetContainerAsync } from "@babylonjs/core/Loading/sceneLoader";
import { createBladeVisual, readGlbJson } from "./render/blade";
import { createBladeExtras } from "./render/bladeExtras";
import { EXPRESSIONS } from "./render/bladePresentation";
import { resolveBladeModel } from "./blade/asset";
import { MOVES, type MoveId } from "./game/moves";

const q = new URLSearchParams(location.search);
const num = (k: string, d: number) => (q.get(k) !== null && q.get(k) !== "" ? Number(q.get(k)) : d);

async function main() {
  const canvas = document.getElementById("c") as HTMLCanvasElement;
  const engine = new Engine(canvas, true, { preserveDrawingBuffer: true, stencil: true });
  engine.setHardwareScalingLevel(1 / Math.max(1, num("dpr", 1)));
  const scene = new Scene(engine);
  const bg = Color3.FromHexString(q.get("bg") ?? "#1b2230");
  scene.clearColor = new Color4(bg.r, bg.g, bg.b, 1);
  const hemi = new HemisphericLight("hemi", new Vector3(0.2, 1, 0.1), scene);
  hemi.intensity = 0.7;
  hemi.groundColor = new Color3(0.3, 0.32, 0.28);
  const sun = new DirectionalLight("sun", new Vector3(-0.5, -1, -0.35).normalize(), scene);
  sun.intensity = 3;
  sun.position = new Vector3(5, 10, 3.5);
  const shadows = new ShadowGenerator(1024, sun);
  shadows.usePercentageCloserFiltering = true;

  const model = resolveBladeModel(q.get("model"));
  const res = await fetch(`./assets/models/${model.file}`);
  const bytes = new Uint8Array(await res.arrayBuffer());
  const json = readGlbJson(bytes);
  const container = await LoadAssetContainerAsync(bytes, scene, { pluginExtension: ".glb" });
  const blade = createBladeVisual(scene, container, shadows, json);
  const extras = createBladeExtras(container, blade);
  const clip = q.get("clip") ?? "Idle";
  const t = num("t", 0);
  // First apply starts a cross-fade from Idle (weight 0); the second completes it.
  blade.apply(clip, t, 1);
  blade.apply(clip, t, 1);
  const expr = q.get("expr") ?? "Idle";
  extras.setExpression(EXPRESSIONS.map((e) => (e === expr ? 1 : 0)));
  extras.setDrawn(num("drawn", 1));
  blade.setEnergy(num("energy", 0));

  if (q.get("ground") === "1") {
    const g = CreateGround("g", { width: 8, height: 8 }, scene);
    const gm = new StandardMaterial("gm", scene);
    gm.diffuseColor = new Color3(0.16, 0.2, 0.17);
    gm.specularColor = Color3.Black();
    g.material = gm;
    g.receiveShadows = true;
  }
  const sec = q.get("sectors") as MoveId | null;
  if (sec && MOVES[sec]) {
    // Hit range on the ground (moves.ts shape): sector of radius `range` and half-angle `halfAngleDeg` around +Z.
    const m = MOVES[sec].shape;
    const half = m.arcDeg / 2;
    // Fan in world XZ, centred on character forward (+Z), angle measured toward +X.
    const pos: number[] = [0, 0.012, 0];
    const idx: number[] = [];
    const n = 48;
    for (let i = 0; i <= n; i++) {
      const a = ((-half + (2 * half * i) / n) * Math.PI) / 180;
      pos.push(Math.sin(a) * m.range, 0.012, Math.cos(a) * m.range);
      if (i > 0) idx.push(0, i, i + 1);
    }
    const disc = new Mesh("hit", scene);
    const vd = new VertexData();
    vd.positions = pos;
    vd.indices = idx;
    vd.applyToMesh(disc);
    disc.material = null;
    const dm = new StandardMaterial("hm", scene);
    dm.emissiveColor = new Color3(1, 0.35, 0.2);
    dm.disableLighting = true;
    dm.alpha = 0.3;
    dm.backFaceCulling = false;
    disc.material = dm;
  }

  // Character space: +Z forward. glTF loader root converts handedness; the game yaws the root, so view
  // angles are measured around the root. alpha = camera position angle in Babylon world.
  const view = q.get("view") ?? "front";
  const alphas: Record<string, number> = { front: Math.PI / 2, back: -Math.PI / 2, side: 0, sideL: Math.PI, three4: Math.PI / 4, top: Math.PI / 2 };
  const cam = new ArcRotateCamera("cam", alphas[view] ?? Math.PI / 2, view === "top" ? 0.01 : Math.PI / 2, 10, new Vector3(0, num("ty", 0.8), num("tz", 0)), scene);
  if (view === "three4") {
    cam.alpha = num("alpha", Math.PI / 4);
    cam.beta = num("beta", 1.25);
  }
  if (view === "cam") {
    cam.alpha = num("alpha", -Math.PI / 2 + 0.6);
    cam.beta = num("beta", 0.95);
  }
  if (q.get("alpha") !== null) cam.alpha = num("alpha", cam.alpha);
  if (q.get("beta") !== null) cam.beta = num("beta", cam.beta);
  cam.minZ = 0.01;
  const persp = q.get("persp") === "1";
  if (!persp) {
    cam.mode = Camera.ORTHOGRAPHIC_CAMERA;
    const h = num("zoom", 0.95);
    const aspect = engine.getRenderWidth() / engine.getRenderHeight();
    cam.orthoTop = h;
    cam.orthoBottom = -h;
    cam.orthoLeft = -h * aspect;
    cam.orthoRight = h * aspect;
  } else {
    cam.radius = num("radius", 4);
    cam.fov = num("fov", 0.6);
  }
  await scene.whenReadyAsync();
  for (let i = 0; i < 3; i++) scene.render();
  (window as unknown as { __sheetReady: unknown }).__sheetReady = { model: model.id, clips: blade.clipNames, extras: extras.info(), status: blade.assetStatus };
}
main().catch((e) => {
  (window as unknown as { __sheetReady: unknown }).__sheetReady = { error: String(e) };
});
