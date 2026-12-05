const { chromium, ARGS, boot, VERSION } = require('./lib.cjs'); const fs=require('fs'); const OUT=process.argv[2];
const K=0.7071067811865476;
const DIRS = { up:[K,K], down:[-K,-K], left:[-K,K], right:[K,-K], 'up+right':[1,0], 'up+left':[0,1], 'down+right':[0,-1], 'down+left':[-1,0] };
const P=[0,-5];
(async()=>{ const b=await chromium.launch({args:ARGS}); const R={version:VERSION,P,configs:{}};
 for (const mode of ['design','asBooted']) for (const [w,h] of [[960,540],[640,360]]) {
  const key=`${mode}_${w}x${h}`, p=await boot(b,w,h,{freeze:mode}); const dir=`${OUT}/px2_${key}`; fs.mkdirSync(dir,{recursive:true});
  await p.evaluate(([P])=>{ const S=window.__spike, y=S.terrainHeight(P[0],P[1]); if(window.__aim){ const c=S.scene.activeCamera; const al=c.alpha,be=c.beta; window.__aim(P[0],y+1,P[1],al,be,16);} },[P]);
  // hide HUD panels via DOM (runtime UI only)
  await p.evaluate(()=>{ for (const el of document.querySelectorAll('body > *:not(canvas)')) { if (el.tagName!=='CANVAS' && !el.querySelector('canvas')) el.style.visibility='hidden'; } });
  const info = await p.evaluate(()=>{const c=window.__spike.scene.activeCamera; return {alpha:c.alpha,beta:c.beta,radius:c.radius};});
  await p.evaluate(()=>window.__spike.teleport(-38,-38)); await p.waitForTimeout(1500); await p.screenshot({path:`${dir}/bg.png`});
  const proj={};
  for (const [k,d] of Object.entries(DIRS)) for (const [t,dist] of [['A',0],['B',3]]) { const x=P[0]+d[0]*dist, z=P[1]+d[1]*dist;
    await p.evaluate(([x,z])=>window.__spike.teleport(x,z),[x,z]); await p.waitForTimeout(900);
    proj[`${k}_${t}`]=await p.evaluate(([x,z])=>{const S=window.__spike,y=S.terrainHeight(x,z),m=S.scene.activeCamera.getTransformationMatrix().m;return{feet:window.__proj({x,y,z},m),mid:window.__proj({x,y:y+0.9,z},m)};},[x,z]);
    await p.screenshot({path:`${dir}/${k}_${t}.png`}); }
  R.configs[key]={info,proj,w,h}; await p.context().close(); }
 fs.writeFileSync(OUT+'/e2b_raw.json',JSON.stringify(R,null,1)); console.log('ok'); await b.close(); })();
