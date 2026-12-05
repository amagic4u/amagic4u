const { chromium, ARGS, boot, VERSION } = require('./lib.cjs'); const fs=require('fs'); const OUT=process.argv[2];
const OBS=[['pillar_1',-8,-6,2,2,4.0],['platform_1',-6,6,4,4,1.0],['wall_n',0,12,14,1.5,3.0],['wall_e',14,0,1.5,12,3.0]];
(async()=>{ const b=await chromium.launch({args:ARGS}); const R={version:VERSION,items:[]}; fs.mkdirSync(OUT+'/px3',{recursive:true});
 for (const mode of ['design','asBooted']) { const [w,h]=[960,540]; const p=await boot(b,w,h,{freeze:mode});
  const base=await p.evaluate(()=>{const c=window.__spike.scene.activeCamera;return{alpha:c.alpha,beta:c.beta};});
  await p.evaluate(()=>{ for (const el of document.querySelectorAll('body > *:not(canvas)')) { if (!el.querySelector('canvas')) el.style.visibility='hidden'; } });
  for (const [id,cx,cz,sx,sz,top] of OBS) {
   await p.evaluate(([cx,cz,top,al,be])=>{ window.__aim(cx,top*0.5,cz,al,be,16); window.__spike.teleport(-38,-38); },[cx,cz,top,base.alpha,base.beta]); await p.waitForTimeout(1500);
   const corners=[[cx-sx/2,cz-sz/2],[cx+sx/2,cz-sz/2],[cx+sx/2,cz+sz/2],[cx-sx/2,cz+sz/2]];
   const pr=await p.evaluate(([cs,top])=>{const m=window.__spike.scene.activeCamera.getTransformationMatrix().m;return cs.map(c=>window.__proj({x:c[0],y:top,z:c[1]},m));},[corners,top]);
   await p.screenshot({path:`${OUT}/px3/${mode}_${id}.png`}); R.items.push({mode,id,corners,top,predicted:pr}); }
  await p.context().close(); }
 fs.writeFileSync(OUT+'/e2c_raw.json',JSON.stringify(R,null,1)); console.log('ok'); await b.close(); })();
