/**
 * Procedural combat sound effects (Web Audio API). No audio files: every sound is synthesised,
 * so there is no third-party licence involved. The context starts suspended and is resumed on the
 * first user gesture (browser autoplay policy).
 */
import type { CombatEvent } from "../game/combat";

export interface Sfx {
  unlock(): void;
  onEvents(events: CombatEvent[]): void;
  readonly state: string;
  readonly played: number;
  muted: boolean;
}

export function createSfx(): Sfx {
  type Ctor = typeof AudioContext;
  const AC: Ctor | undefined = (window as unknown as { AudioContext?: Ctor; webkitAudioContext?: Ctor }).AudioContext ??
    (window as unknown as { webkitAudioContext?: Ctor }).webkitAudioContext;
  let ctx: AudioContext | null = null;
  let master: GainNode | null = null;
  let noise: AudioBuffer | null = null;
  let played = 0;

  const ensure = (): AudioContext | null => {
    if (!AC) return null;
    if (!ctx) {
      try {
        ctx = new AC();
        master = ctx.createGain();
        master.gain.value = 0.5;
        master.connect(ctx.destination);
        noise = ctx.createBuffer(1, ctx.sampleRate * 0.5, ctx.sampleRate);
        const d = noise.getChannelData(0);
        let seed = 12345;
        for (let i = 0; i < d.length; i++) {
          seed = (seed * 1103515245 + 12345) >>> 0;
          d[i] = (seed / 0xffffffff) * 2 - 1;
        }
      } catch {
        ctx = null;
      }
    }
    return ctx;
  };

  const whoosh = (dur: number, f0: number, f1: number, gain: number) => {
    const c = ensure();
    if (!c || !noise || !master || c.state !== "running") return;
    const src = c.createBufferSource();
    src.buffer = noise;
    const bp = c.createBiquadFilter();
    bp.type = "bandpass";
    bp.Q.value = 1.2;
    const t = c.currentTime;
    bp.frequency.setValueAtTime(f0, t);
    bp.frequency.exponentialRampToValueAtTime(f1, t + dur);
    const g = c.createGain();
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(gain, t + dur * 0.25);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    src.connect(bp).connect(g).connect(master);
    src.start(t);
    src.stop(t + dur + 0.02);
    played++;
  };

  const thump = (f: number, dur: number, gain: number, type: OscillatorType = "triangle") => {
    const c = ensure();
    if (!c || !master || c.state !== "running") return;
    const o = c.createOscillator();
    o.type = type;
    const t = c.currentTime;
    o.frequency.setValueAtTime(f, t);
    o.frequency.exponentialRampToValueAtTime(Math.max(30, f * 0.4), t + dur);
    const g = c.createGain();
    g.gain.setValueAtTime(gain, t);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    o.connect(g).connect(master);
    o.start(t);
    o.stop(t + dur + 0.02);
    played++;
  };

  const api: Sfx = {
    muted: false,
    get state() {
      return ctx ? ctx.state : AC ? "not-started" : "unsupported";
    },
    get played() {
      return played;
    },
    unlock() {
      const c = ensure();
      if (c && c.state === "suspended") void c.resume().catch(() => undefined);
    },
    onEvents(events) {
      if (api.muted) return;
      for (const e of events) {
        switch (e.type) {
          case "swing":
            if (e.move === "HEAVY") whoosh(0.28, 500, 1800, 0.6);
            else whoosh(0.16, 1400, 4200, 0.35);
            break;
          case "hit":
            if (e.heavy) {
              thump(140, 0.28, 0.9, "sine");
              whoosh(0.12, 3000, 800, 0.4);
            } else thump(320, 0.09, 0.5);
            break;
          case "stormStart":
            whoosh(1.2, 300, 2600, 0.45);
            break;
          case "dash":
            whoosh(0.18, 800, 2400, 0.3);
            break;
          case "heavyCharge":
            thump(220, 0.35, 0.15, "sawtooth");
            break;
          case "kill":
            thump(90, 0.4, 0.8, "sine");
            break;
          case "pulseWarn":
            thump(660, 0.25, 0.2, "square");
            break;
          case "playerHurt":
            thump(180, 0.2, 0.6, "square");
            break;
          case "miss":
            break;
          default:
            break;
        }
      }
    },
  };
  return api;
}
