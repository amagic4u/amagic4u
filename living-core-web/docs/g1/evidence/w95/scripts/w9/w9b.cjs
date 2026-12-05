const { chromium } = require('playwright');
const OUT = process.argv[2];
const COMBOS = { up:['KeyW'], down:['KeyS'], left:['KeyA'], right:['KeyD'], 'up+right':['KeyW','KeyD'], 'up+left':['KeyW','KeyA'], 'down+right':['KeyS','KeyD'], 'down+left':['KeyS','KeyA'] };
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: 960, height: 540 } });
  await p.goto('http://localhost:4173/');
  await p.waitForFunction(() => window.__spike && window.__spike.ready, null, { timeout: 90000 });
  await p.waitForTimeout(1500);
  await p.evaluate(() => {
    const S = window.__spike; window.__log = []; window.__rec = false;
    const proj = (pt, m) => { const x=pt.x*m[0]+pt.y*m[4]+pt.z*m[8]+m[12], y=pt.x*m[1]+pt.y*m[5]+pt.z*m[9]+m[13], w=pt.x*m[3]+pt.y*m[7]+pt.z*m[11]+m[15]; return { x:(x/w*0.5+0.5)*960, y:(1-(y/w*0.5+0.5))*540 }; };
    S.scene.onAfterRenderObservable.add(() => { if(!window.__rec) return; const c=S.scene.activeCamera, ch=S.character; const m=c.getTransformationMatrix().m;
      const sp=Math.hypot(ch.vx,ch.vz); let ang=null; if(sp>0.3){ const a=proj({x:ch.x,y:ch.y,z:ch.z},m), b=proj({x:ch.x+ch.vx/sp,y:ch.y,z:ch.z+ch.vz/sp},m); ang=Math.atan2(-(b.y-a.y), b.x-a.x)*180/Math.PI; }
      window.__log.push({ t:performance.now(), a:c.alpha, b:c.beta, r:c.radius, vx:ch.vx, vz:ch.vz, yaw:ch.yaw, ang, sx:proj({x:ch.x,y:ch.y,z:ch.z},m).x, sy:proj({x:ch.x,y:ch.y,z:ch.z},m).y }); });
  });
  // fps
  const fps = await p.evaluate(() => new Promise(r => { let n=0; const t0=performance.now(); const f=()=>{ n++; if(performance.now()-t0>2000) r(n/2); else requestAnimationFrame(f); }; f(); }));
  console.log('fps', fps);
  const out = [];
  async function run(label, codes, pos, hold) {
    await p.evaluate(([x,z]) => window.__spike.teleport(x,z), pos);
    await p.waitForTimeout(2500);
    await p.evaluate(() => { window.__log.length=0; window.__rec=true; });
    for (const c of codes) await p.keyboard.down(c);
    await p.waitForTimeout(hold);
    await p.screenshot({ path: `${OUT}/b_${label.replace(/[^a-z0-9+_-]/gi,'_')}.png` });
    for (const c of codes) await p.keyboard.up(c);
    await p.evaluate(() => { window.__rec=false; });
    const log = await p.evaluate(() => window.__log.slice());
    const tail = log.slice(-Math.max(3, Math.floor(log.length/3))).filter(l=>l.ang!==null);
    const first = log[0], last = log[log.length-1];
    const angs = tail.map(l=>l.ang);
    out.push({ label, pos, frames: log.length, screenAngDeg: angs.length? +(angs.reduce((a,b)=>a+b,0)/angs.length).toFixed(1):null, screenAngMin: Math.min(...angs).toFixed(1), screenAngMax: Math.max(...angs).toFixed(1),
      alpha:{ min:+Math.min(...log.map(l=>l.a)).toFixed(4), max:+Math.max(...log.map(l=>l.a)).toFixed(4) }, beta:{ min:+Math.min(...log.map(l=>l.b)).toFixed(4), max:+Math.max(...log.map(l=>l.b)).toFixed(4)}, radius:{min:+Math.min(...log.map(l=>l.r)).toFixed(2), max:+Math.max(...log.map(l=>l.r)).toFixed(2)},
      vel:{ vx:+last.vx.toFixed(3), vz:+last.vz.toFixed(3) }, yaw:+last.yaw.toFixed(3), yawFromVel:+Math.atan2(last.vx,last.vz).toFixed(3) });
    await p.waitForTimeout(400);
  }
  for (const [k,c] of Object.entries(COMBOS)) await run('center_'+k, c, [0,0], 1500);
  for (const pos of [[-30,-30],[30,30],[-30,30],[30,-30]]) for (const k of ['up','right']) await run(`far_${pos.join('_')}_${k}`, COMBOS[k], pos, 1500);
  require('fs').writeFileSync(OUT+'/w9b.json', JSON.stringify({fps,out}));
  await b.close();
})();
