const { chromium, ARGS, boot, stats, VERSION } = require('./lib.cjs');
const OUT = process.argv[2];
(async () => {
  const b = await chromium.launch({ args: ARGS }); const R = { version: VERSION };
  // E0a: natural camera, idle (no input), 120+ frames
  for (const [w,h] of [[960,540],[320,180]]) {
    const p = await boot(b,w,h,{});
    await p.evaluate(()=>{window.__log.length=0;window.__rec=true;}); await p.waitForTimeout(4000);
    const L = await p.evaluate(()=>{window.__rec=false;return window.__log.slice();});
    const fps = L.length/((L[L.length-1].t-L[0].t)/1000);
    R[`E0a_natural_idle_${w}x${h}`] = { frames:L.length, fps:+fps.toFixed(1), alpha:stats(L.map(l=>l.a)), beta:stats(L.map(l=>l.b)), radius:stats(L.map(l=>l.r)) };
    await p.context().close();
  }
  // E0b: frozen camera (runtime setTarget no-op + radius lock), walk + teleport, verify frame-by-frame constancy
  for (const mode of ['asBooted','design']) for (const [w,h] of [[960,540],[320,180]]) {
    const p = await boot(b,w,h,{freeze:mode});
    await p.evaluate(()=>{window.__log.length=0;window.__rec=true;});
    await p.evaluate(()=>window.__spike.teleport(0,-5)); await p.waitForTimeout(1500);
    await p.keyboard.down('KeyW'); await p.waitForTimeout(1500); await p.keyboard.up('KeyW'); await p.waitForTimeout(500);
    await p.evaluate(()=>window.__spike.teleport(-4,-4)); await p.waitForTimeout(800);
    const L = await p.evaluate(()=>{window.__rec=false;return window.__log.slice();});
    const fps = L.length/((L[L.length-1].t-L[0].t)/1000);
    R[`E0b_frozen_${mode}_${w}x${h}`] = { frames:L.length, fps:+fps.toFixed(1), alpha:stats(L.map(l=>l.a)), beta:stats(L.map(l=>l.b)), radius:stats(L.map(l=>l.r)), targetX:stats(L.map(l=>l.tx)), targetZ:stats(L.map(l=>l.tz)), playerTravel:+Math.hypot(L[L.length-1].x-L[0].x,L[L.length-1].z-L[0].z).toFixed(2) };
    await p.context().close();
  }
  require('fs').writeFileSync(OUT+'/e01.json', JSON.stringify(R,null,1)); console.log(JSON.stringify(R,null,1));
  await b.close();
})();
