/**
 * BLADE visual: loads BLADE_blockout_v0.glb and drives its glTF animation clips from simulation state.
 *
 * Animation groups are never "played". Each rendered frame evaluates the clip the simulation asks for
 * at the simulation's clip-local time (Animation.evaluate), so pose and hit windows cannot drift apart.
 * Clip changes cross-fade (slerp) over a short time; attack clips use a fade shorter than any startup.
 */
import type { AnimationGroup } from "@babylonjs/core/Animations/animationGroup";
import type { Animation } from "@babylonjs/core/Animations/animation";
import type { AssetContainer } from "@babylonjs/core/assetContainer";
import { Color3 } from "@babylonjs/core/Maths/math.color";
import { Quaternion, Vector3 } from "@babylonjs/core/Maths/math.vector";
import type { AbstractMesh } from "@babylonjs/core/Meshes/abstractMesh";
import { TransformNode } from "@babylonjs/core/Meshes/transformNode";
import type { PBRMaterial } from "@babylonjs/core/Materials/PBR/pbrMaterial";
import type { Scene } from "@babylonjs/core/scene";
import type { ShadowGenerator } from "@babylonjs/core/Lights/Shadows/shadowGenerator";
import { BLADE_TIP } from "../blade/rig";

type Prop = "rotationQuaternion" | "position" | "scaling";

interface Track {
  node: TransformNode;
  prop: Prop;
  anim: Animation;
}

interface ClipRuntime {
  name: string;
  duration: number;
  tracks: Track[];
}

export interface BladeVisual {
  /** Positioned and yawed by the simulation. */
  root: TransformNode;
  nodes: Map<string, TransformNode>;
  clipNames: string[];
  current: string;
  /** Evaluate `clip` at clip-local time `t` (seconds); `dtSec` advances the cross-fade. */
  apply(clip: string, t: number, dtSec: number): void;
  /** World-space blade tip (after the last apply + computeWorldMatrix). */
  tipWorld(side: "right" | "left"): Vector3;
  /** 0..1 glow boost on blades / core (charge, Storm Breaker). */
  setEnergy(k: number): void;
  assetStatus: string;
}

const ATTACK_FADE = 0.05;
const DEFAULT_FADE = 0.12;
const ATTACK_CLIPS = new Set(["Attack1", "Attack2", "Attack3", "Attack4", "HeavySlash", "StormBreaker", "Dash", "Hurt"]);

export function createBladeVisual(scene: Scene, container: AssetContainer, shadows: ShadowGenerator, json: { asset?: { extras?: { assetStatus?: string } } } | null): BladeVisual {
  container.addAllToScene();
  const gltfRoot = container.meshes[0] as AbstractMesh; // "__root__" (handedness conversion)
  const root = new TransformNode("bladePlayer", scene);
  gltfRoot.parent = root;
  const nodes = new Map<string, TransformNode>();
  for (const n of container.transformNodes) nodes.set(n.name, n);
  for (const m of container.meshes) {
    if (m !== gltfRoot) nodes.set(m.name, m);
    shadows.addShadowCaster(m, false);
    m.receiveShadows = true;
  }
  // Tip markers (follow the blade nodes; used for trails and verification).
  const tips = { right: new TransformNode("RightBladeTip", scene), left: new TransformNode("LeftBladeTip", scene) };
  const rb = nodes.get("RightBlade");
  const lb = nodes.get("LeftBlade");
  if (!rb || !lb) throw new Error("BLADE GLB is missing RightBlade/LeftBlade nodes");
  // Node-local tip in glTF space: mirror X of the character-space tip (it is on the Y axis, so equal).
  tips.right.parent = rb;
  tips.left.parent = lb;
  tips.right.position.set(-BLADE_TIP[0], BLADE_TIP[1], BLADE_TIP[2]);
  tips.left.position.set(-BLADE_TIP[0], BLADE_TIP[1], BLADE_TIP[2]);

  const clips = new Map<string, ClipRuntime>();
  for (const g of container.animationGroups as AnimationGroup[]) {
    g.stop();
    const tracks: Track[] = [];
    let maxFrame = 0;
    let fps = 60;
    for (const ta of g.targetedAnimations) {
      const prop = ta.animation.targetProperty as Prop;
      if (prop !== "rotationQuaternion" && prop !== "position" && prop !== "scaling") continue;
      tracks.push({ node: ta.target as TransformNode, prop, anim: ta.animation });
      const keys = ta.animation.getKeys();
      maxFrame = Math.max(maxFrame, keys[keys.length - 1]?.frame ?? 0);
      fps = ta.animation.framePerSecond;
    }
    clips.set(g.name, { name: g.name, duration: maxFrame / fps, tracks });
  }

  // Energy materials (glTF material name BLADE_Energy).
  const energyMats = container.materials.filter((m) => m.name === "BLADE_Energy") as PBRMaterial[];
  const baseEmissive = energyMats.map((m) => m.emissiveColor.clone());

  let current = "Idle";
  let prevClip: string | null = null;
  let prevT = 0;
  let fade = 1;
  let fadeDur = DEFAULT_FADE;

  const qa = new Quaternion();
  const qb = new Quaternion();
  const va = new Vector3();
  const vb = new Vector3();

  const valueAt = (tr: Track, t: number): Quaternion | Vector3 => tr.anim.evaluate(t * tr.anim.framePerSecond) as Quaternion | Vector3;

  const visual: BladeVisual = {
    root,
    nodes,
    clipNames: [...clips.keys()],
    get current() {
      return current;
    },
    set current(v: string) {
      current = v;
    },
    assetStatus: json?.asset?.extras?.assetStatus ?? "unknown",
    apply(clip, t, dtSec) {
      const c = clips.get(clip);
      if (!c) return;
      if (clip !== current) {
        prevClip = current;
        fade = 0;
        fadeDur = ATTACK_CLIPS.has(clip) ? ATTACK_FADE : DEFAULT_FADE;
      } else if (prevClip) {
        fade = Math.min(1, fade + dtSec / fadeDur);
        if (fade >= 1) prevClip = null;
      }
      current = clip;
      const tc = Math.max(0, Math.min(c.duration, t));
      // Attack clips fade on the clip clock, not the frame clock: the blend is complete at clip time
      // ATTACK_FADE (< every startup), so the rendered pose equals the hit data in every active window
      // even when frames are slow (one long frame would otherwise show the old pose mid-swing).
      if (prevClip && ATTACK_CLIPS.has(clip)) {
        fade = Math.max(fade, Math.min(1, tc / ATTACK_FADE));
        if (fade >= 1) prevClip = null;
      }
      const p = prevClip ? clips.get(prevClip) : undefined;
      const w = p ? fade : 1;
      // Keep sampling the outgoing clip at the time it was left (frozen pose cross-fade).
      if (!p) prevT = tc;
      for (const tr of c.tracks) {
        const vCur = valueAt(tr, tc);
        let vPrev: Quaternion | Vector3 | null = null;
        if (p) {
          const ptr = p.tracks.find((x) => x.node === tr.node && x.prop === tr.prop);
          if (ptr) vPrev = valueAt(ptr, Math.min(prevT, p.duration));
        }
        if (tr.prop === "rotationQuaternion") {
          const cq = vCur as Quaternion;
          if (vPrev && w < 1) {
            qa.copyFrom(vPrev as Quaternion);
            qb.copyFrom(cq);
            Quaternion.SlerpToRef(qa, qb, w, tr.node.rotationQuaternion ?? (tr.node.rotationQuaternion = new Quaternion()));
          } else {
            (tr.node.rotationQuaternion ?? (tr.node.rotationQuaternion = new Quaternion())).copyFrom(cq);
          }
        } else {
          const cv = vCur as Vector3;
          const dst = tr.prop === "position" ? tr.node.position : tr.node.scaling;
          if (vPrev && w < 1) {
            va.copyFrom(vPrev as Vector3);
            vb.copyFrom(cv);
            Vector3.LerpToRef(va, vb, w, dst);
          } else dst.copyFrom(cv);
        }
      }
    },
    tipWorld(side) {
      const n = side === "right" ? tips.right : tips.left;
      n.computeWorldMatrix(true);
      return n.getAbsolutePosition().clone();
    },
    setEnergy(k) {
      const boost = 1 + 1.6 * Math.max(0, Math.min(1, k));
      energyMats.forEach((m, i) => {
        const b = baseEmissive[i]!;
        m.emissiveColor = new Color3(b.r * boost, b.g * boost, b.b * boost);
      });
    },
  };
  visual.apply("Idle", 0, 1);
  return visual;
}

/** Read the GLB JSON chunk (asset metadata) without a second parse by the loader. */
export function readGlbJson(bytes: ArrayBufferView): { asset?: { extras?: { assetStatus?: string } } } | null {
  try {
    const dv = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
    if (dv.getUint32(0, true) !== 0x46546c67) return null;
    const len = dv.getUint32(12, true);
    const txt = new TextDecoder().decode(new Uint8Array(bytes.buffer, bytes.byteOffset + 20, len));
    return JSON.parse(txt);
  } catch {
    return null;
  }
}
