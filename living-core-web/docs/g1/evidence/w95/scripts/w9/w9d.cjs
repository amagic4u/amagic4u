const { chromium } = require('playwright');
const OUT = process.argv[2];
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: 320, height: 180 } });
  await p.goto('http://localhost:4173/');
  await p.waitForFunction(() => window.__spike && window.__spike.ready, null, { timeout: 90000 });
  await p.waitForTimeout(3000);
  await p.evaluate(() => { const S=window.__spike; window.__log=[]; window.__rec=false;
    const proj=(pt,m)=>{const x=pt.x*m[0]+pt.y*m[4]+pt.z*m[8]+m[12],y=pt.x*m[1]+pt.y*m[5]+pt.z*m[9]+m[13],w=pt.x*m[3]+pt.y*m[7]+pt.z*m[11]+m[15];return{x:(x/w*0.5+0.5)*960,y:(1-(y/w*0.5+0.5))*540};};
    S.scene.onAfterRenderObservable.add(()=>{ if(!window.__rec) return; const c=S.scene.activeCamera,ch=S.character,m=c.getTransformationMatrix().m; const sp=Math.hypot(ch.vx,ch.vz); let ang=null; if(sp>0.3){const a=proj({x:ch.x,y:ch.y,z:ch.z},m),bb=proj({x:ch.x+ch.vx/sp,y:ch.y,z:ch.z+ch.vz/sp},m);ang=Math.atan2(-(bb.y-a.y),bb.x-a.x)*180/Math.PI;} window.__log.push({t:Math.round(performance.now()),a:c.alpha,x:ch.x,z:ch.z,vx:ch.vx,vz:ch.vz,ang}); }); });
  const start = await p.evaluate(()=>({a:window.__spike.scene.activeCamera.alpha,x:window.__spike.character.x,z:window.__spike.character.z}));
  console.log('idle start', JSON.stringify(start), 'CAMERA_ALPHA(-3pi/4)=', -3*Math.PI/4);
  await p.screenshot({ path: OUT+'/d_start.png' });
  await p.evaluate(()=>{window.__log.length=0;window.__rec=true;});
  // natural play, no teleport: walk down+right path
  const legs = [['KeyD',2500],['KeyS',2000],['KeyD',2500],['KeyW',1200]];
  const marks=[];
  for (const [k,ms] of legs){ await p.keyboard.down(k); await p.waitForTimeout(ms); await p.screenshot({path:`${OUT}/d_${k}_${marks.length}.png`}); await p.keyboard.up(k); const l=await p.evaluate(()=>window.__log[window.__log.length-1]); marks.push({k,ms,...l}); await p.waitForTimeout(300); }
  const log = await p.evaluate(()=>window.__log.slice());
  require('fs').writeFileSync(OUT+'/w9d.json', JSON.stringify({start,marks,log}));
  console.log(marks.map(m=>`${m.k} end α=${m.a.toFixed(3)} pos=(${m.x.toFixed(1)},${m.z.toFixed(1)}) screenAng=${m.ang&&m.ang.toFixed(1)}`).join('\n'));
  await b.close();
})();
