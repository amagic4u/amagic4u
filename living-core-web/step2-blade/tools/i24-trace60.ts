/** I24 evidence: full 60Hz trace (state per step + events without tickTime). Run on cd0e0ae and on STEP 2.5; outputs must be byte-identical.
 * Run: npx rolldown tools/i24-trace60.ts --platform node --format esm -o /tmp/t.mjs && node /tmp/t.mjs > trace.txt */
import { makeTestWorld, runScript } from "../src/game/testkit";
const G=1/30;
const scripts:any[]=[{ attackAt: [0, 0.15, 0.35, 0.6], heavyHold: [[1.6, 1.9]], skillAt: [3.0], dashAt: [4.8] },
 { attackAt: [0, 4*G, 10*G, 18*G], heavyHold: [[48*G, 57*G]], skillAt: [90*G], dashAt: [144*G], jumpAt:[150*G] }];
const out:string[]=[];
for (const s of scripts){ const w = makeTestWorld([["a","dummy",0,1.8],["b","dummy",1.6,0.8],["c","drone",-1.6,0.8]]);
 const r=runScript(w,60,8,(now)=>{out.push([now,w.player.ch.x,w.player.ch.z,...w.targets.flatMap(t=>[t.x,t.z,t.hp])].join(","));return s;});
 for(const e of r.events){const {tickTime:_t,...x}=e as any; out.push(JSON.stringify(x));}}
console.log(out.join("\n"));
