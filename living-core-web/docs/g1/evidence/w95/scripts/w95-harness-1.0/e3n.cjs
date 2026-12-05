const { chromium, ARGS, boot, stats, wrap, VERSION } = require('./lib.cjs'); const fs=require('fs');
const [OUT,W,H,N]=[process.argv[2],+process.argv[3],+process.argv[4],+process.argv[5]||5];
const K=0.7071067811865476; const D={up:['KeyW',[K,K]],down:['KeyS',[-K,-K]],left:['KeyA',[-K,K]],right:['KeyD',[K,-K]]};
(async()=>{ const b=await chromium.launch({args:ARGS}); const R={version:VERSION,W,H,N,mode:'natural camera, fresh page load per repetition, no teleport, origin start',results:{}};
 for (const [k,[key,w]] of Object.entries(D)) { const rows=[];
  for (let i=0;i<N;i++){ const p=await boot(b,W,H,{}); await p.evaluate(()=>{window.__log.length=0;window.__rec=true;});
   await p.evaluate(c=>window.dispatchEvent(new KeyboardEvent('keydown',{code:c,key:c,bubbles:true})),key); await p.waitForTimeout(700);
   await p.evaluate(c=>window.dispatchEvent(new KeyboardEvent('keyup',{code:c,key:c,bubbles:true})),key); const L=await p.evaluate(()=>{window.__rec=false;return window.__log.slice();});
   const mv=L.filter(l=>l.ang!==null); if(!mv.length){rows.push({fail:1});await p.context().close();continue;} const mx=Math.max(...mv.map(l=>l.sp)); const st=mv.filter(l=>l.sp>=0.9*mx).slice(0,6);
   const m=a=>{const sx=a.reduce((s,v)=>s+Math.cos(v*Math.PI/180),0),sy=a.reduce((s,v)=>s+Math.sin(v*Math.PI/180),0);return Math.atan2(sy,sx)*180/Math.PI;}; rows.push({screenSteady:m(st.map(l=>l.ang)),alphaStart:L[0].a,alphaEnd:L[L.length-1].a,fps:L.length/((L[L.length-1].t-L[0].t)/1000)}); await p.context().close(); }
  const ok=rows.filter(r=>!r.fail); R.results[k]={fails:rows.length-ok.length,screenSteady:stats(ok.map(r=>r.screenSteady)),alphaEnd:stats(ok.map(r=>r.alphaEnd)),alphaStart:stats(ok.map(r=>r.alphaStart)),rows}; }
 fs.writeFileSync(`${OUT}/e3nr_${W}x${H}.json`,JSON.stringify(R,null,1)); console.log('done'); await b.close(); })();
