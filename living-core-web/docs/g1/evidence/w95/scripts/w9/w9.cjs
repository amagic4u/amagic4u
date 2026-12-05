const { chromium } = require('playwright');
const OUT = process.argv[2];
const KEYS = { up:'KeyW', down:'KeyS', left:'KeyA', right:'KeyD' };
const COMBOS = { up:['KeyW'], down:['KeyS'], left:['KeyA'], right:['KeyD'], 'up+right':['KeyW','KeyD'], 'up+left':['KeyW','KeyA'], 'down+right':['KeyS','KeyD'], 'down+left':['KeyS','KeyA'] };
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: 1280, height: 720 } });
  await p.goto('http://localhost:4173/');
  await p.waitForFunction(() => window.__spike && window.__spike.ready, null, { timeout: 90000 });
  await p.waitForTimeout(1500);
  await p.evaluate(() => { window.__proj = (pt, M) => { const m=M.m; const x=pt.x*m[0]+pt.y*m[4]+pt.z*m[8]+m[12], y=pt.x*m[1]+pt.y*m[5]+pt.z*m[9]+m[13], w=pt.x*m[3]+pt.y*m[7]+pt.z*m[11]+m[15]; return { sx:(x/w*0.5+0.5)*1280, sy:(1-(y/w*0.5+0.5))*720 }; };
    window.__cam = () => { const c=window.__spike.scene.activeCamera; return { alpha:c.alpha, beta:c.beta, radius:c.radius, tx:c.target.x, tz:c.target.z }; };
    window.__ch = () => { const c=window.__spike.character; return { x:c.x, y:c.y, z:c.z, yaw:c.yaw }; }; });
  const results = [];
  async function run(label, codes, pos, holdMs) {
    await p.evaluate(([x,z]) => window.__spike.teleport(x,z), pos);
    await p.waitForTimeout(900); // camera settles
    const cam0 = await p.evaluate(() => window.__cam());
    const M = await p.evaluate(() => { const m=window.__spike.scene.activeCamera.getTransformationMatrix(); return { m: Array.from(m.m) }; });
    const a = await p.evaluate(() => window.__ch());
    for (const c of codes) await p.keyboard.down(c);
    await p.waitForTimeout(holdMs);
    const mid = await p.evaluate(() => window.__ch());
    await p.screenshot({ path: `${OUT}/${label.replace(/[^a-z0-9+]/gi,'_')}.png` });
    for (const c of codes) await p.keyboard.up(c);
    await p.waitForTimeout(250);
    const cam1 = await p.evaluate(() => window.__cam());
    const s0 = await p.evaluate(([pt,M]) => window.__proj(pt,M), [{x:a.x,y:a.y,z:a.z}, M]);
    const s1 = await p.evaluate(([pt,M]) => window.__proj(pt,M), [{x:mid.x,y:mid.y,z:mid.z}, M]);
    const dx=mid.x-a.x, dz=mid.z-a.z;
    const r = { label, pos, world:{dx:+dx.toFixed(3),dz:+dz.toFixed(3),n:+Math.hypot(dx,dz).toFixed(3)}, screen:{dx:+(s1.sx-s0.sx).toFixed(1),dy:+(s1.sy-s0.sy).toFixed(1)}, yaw:+mid.yaw.toFixed(3), yawFromMove:+Math.atan2(dx,dz).toFixed(3), cam0, cam1 };
    results.push(r); return r;
  }
  for (const [k,c] of Object.entries(COMBOS)) await run('center_'+k, c, [0,0], 500);
  for (const pos of [[-30,-30],[30,30],[-30,30],[30,-30]]) for (const k of ['up','right']) await run(`far_${pos.join('_')}_${k}`, COMBOS[k], pos, 500);
  console.log(JSON.stringify(results));
  await b.close();
})();
