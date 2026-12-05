const { chromium, ARGS, boot, stats, VERSION } = require('./lib.cjs');
const OUT = process.argv[2]; const fs=require('fs');
const K = 0.7071067811865476;
const DIRS = { up:[K,K], down:[-K,-K], left:[-K,K], right:[K,-K], 'up+right':[1,0], 'up+left':[0,1], 'down+right':[0,-1], 'down+left':[-1,0] };
const P = [0,-5];
(async () => {
  const b = await chromium.launch({ args: ARGS }); const R = { version: VERSION, dirs: DIRS, P };
  for (const mode of ['design','asBooted']) for (const [w,h] of [[960,540],[320,180]]) {
    const key=`${mode}_${w}x${h}`; const p = await boot(b,w,h,{freeze:mode});
    const info = await p.evaluate(([P,DIRS])=>{
      const S=window.__spike, cam=S.scene.activeCamera, th=S.terrainHeight;
      const a0 = mode=>0; 
      const y0=th(P[0],P[1]);
      if (window.__aim) { const al=cam.alpha,be=cam.beta; window.__aim(P[0],y0+1,P[1],al,be,16); }
      return { alpha:cam.alpha, beta:cam.beta, radius:cam.radius, renderW:S.scene.getEngine().getRenderWidth(), renderH:S.scene.getEngine().getRenderHeight(), dpr:window.devicePixelRatio };
    }, [P,DIRS]);
    // E1 repeatability of the pure projection (static camera, static points), 60 frames
    const e1 = await p.evaluate(async ([P,DIRS])=>{
      const S=window.__spike, th=S.terrainHeight, out={}; const y=th(P[0],P[1]);
      const frames=60; const acc={}; for (const k in DIRS) acc[k]=[];
      for (let f=0; f<frames; f++){ await new Promise(r=>requestAnimationFrame(r)); for (const k in DIRS) acc[k].push(window.__ang({x:P[0],y,z:P[1]},{x:DIRS[k][0],z:DIRS[k][1]})); }
      return acc; }, [P,DIRS]);
    R[key] = { info, e1: Object.fromEntries(Object.entries(e1).map(([k,v])=>[k,stats(v)])) };
    // E2a numerical unproject check (inverse of the engine's own transformation matrix; checks projection convention and viewport mapping, NOT independent of the matrix)
    R[key].e2a = await p.evaluate(([P,DIRS,w,h])=>{
      const S=window.__spike, cam=S.scene.activeCamera, th=S.terrainHeight; const res={};
      const M=cam.getTransformationMatrix(); const inv=M.clone().invert().m;
      const un=(sx,sy,z)=>{ const nx=sx/w*2-1, ny=1-sy/h*2; const x=nx*inv[0]+ny*inv[4]+z*inv[8]+inv[12], y=nx*inv[1]+ny*inv[5]+z*inv[9]+inv[13], zz=nx*inv[2]+ny*inv[6]+z*inv[10]+inv[14], ww=nx*inv[3]+ny*inv[7]+z*inv[11]+inv[15]; return {x:x/ww,y:y/ww,z:zz/ww}; };
      for (const k in DIRS){ const out=[]; for (const dist of [0,3]) { const x=P[0]+DIRS[k][0]*dist, z=P[1]+DIRS[k][1]*dist, y=th(x,z); const s=window.__proj({x,y,z},M.m);
        const a=un(s.x,s.y,0), b=un(s.x,s.y,1); const t=(y-a.y)/(b.y-a.y); const hx=a.x+(b.x-a.x)*t, hz=a.z+(b.z-a.z)*t; out.push({sx:+s.x.toFixed(2),sy:+s.y.toFixed(2),errM:+Math.hypot(hx-x,hz-z).toFixed(6)}); }
        res[k]=out; } return res; }, [P,DIRS,w,h]);
    // E2b pixel centroid check
    const dir = `${OUT}/px_${key}`; fs.mkdirSync(dir,{recursive:true});
    await p.evaluate(()=>window.__spike.teleport(-38,-38)); await p.waitForTimeout(1500); await p.screenshot({path:`${dir}/bg.png`});
    const proj = {};
    for (const [k,d] of Object.entries(DIRS)) for (const [tag,dist] of [['A',0],['B',3]]) {
      const x=P[0]+d[0]*dist, z=P[1]+d[1]*dist;
      await p.evaluate(([x,z])=>window.__spike.teleport(x,z),[x,z]); await p.waitForTimeout(900);
      const pj = await p.evaluate(([x,z])=>{ const S=window.__spike, y=S.terrainHeight(x,z), m=S.scene.activeCamera.getTransformationMatrix().m; return { feet:window.__proj({x,y,z},m), mid:window.__proj({x,y:y+0.9,z},m) }; },[x,z]);
      proj[`${k}_${tag}`]=pj; await p.screenshot({path:`${dir}/${k}_${tag}.png`});
    }
    R[key].proj = proj;
    await p.context().close();
  }
  fs.writeFileSync(OUT+'/e2.json', JSON.stringify(R,null,1)); console.log('ok');
  await b.close();
})();
