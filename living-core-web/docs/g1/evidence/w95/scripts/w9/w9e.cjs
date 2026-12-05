const { chromium } = require('playwright');
const OUT = process.argv[2];
const COMBOS = { up:['KeyW'], down:['KeyS'], left:['KeyA'], right:['KeyD'], 'up+right':['KeyW','KeyD'], 'up+left':['KeyW','KeyA'], 'down+right':['KeyS','KeyD'], 'down+left':['KeyS','KeyA'] };
const EXPECT = { up:90, down:-90, left:180, right:0, 'up+right':45, 'up+left':135, 'down+right':-45, 'down+left':-135 };
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'] });
  const res=[];
  for (const [k,codes] of Object.entries(COMBOS)) {
    const p = await b.newPage({ viewport: { width: 480, height: 270 } });
    await p.goto('http://localhost:4173/');
    await p.waitForFunction(() => window.__spike && window.__spike.ready, null, { timeout: 90000 });
    await p.waitForTimeout(3000);
    await p.evaluate(() => { const S=window.__spike; window.__log=[]; window.__rec=false;
      const proj=(pt,m)=>{const x=pt.x*m[0]+pt.y*m[4]+pt.z*m[8]+m[12],y=pt.x*m[1]+pt.y*m[5]+pt.z*m[9]+m[13],w=pt.x*m[3]+pt.y*m[7]+pt.z*m[11]+m[15];return{x:(x/w*0.5+0.5)*480,y:(1-(y/w*0.5+0.5))*270};};
      S.scene.onAfterRenderObservable.add(()=>{ if(!window.__rec) return; const c=S.scene.activeCamera,ch=S.character,m=c.getTransformationMatrix().m; const sp=Math.hypot(ch.vx,ch.vz); let ang=null; if(sp>0.3){const a=proj({x:ch.x,y:ch.y,z:ch.z},m),bb=proj({x:ch.x+ch.vx/sp,y:ch.y,z:ch.z+ch.vz/sp},m);ang=Math.atan2(-(bb.y-a.y),bb.x-a.x)*180/Math.PI;} window.__log.push({a:c.alpha,x:ch.x,z:ch.z,vx:ch.vx,vz:ch.vz,yaw:ch.yaw,ang}); }); });
    await p.screenshot({ path: `${OUT}/e_${k}_0.png` });
    await p.evaluate(()=>{window.__log.length=0;window.__rec=true;});
    for (const c of codes) await p.keyboard.down(c);
    await p.waitForTimeout(450);
    await p.screenshot({ path: `${OUT}/e_${k}_1.png` });
    for (const c of codes) await p.keyboard.up(c);
    await p.evaluate(()=>{window.__rec=false;});
    const log=await p.evaluate(()=>window.__log.slice());
    const mv=log.filter(l=>l.ang!==null);
    const last=mv[mv.length-1]; 
    res.push({k, expected:EXPECT[k], n:log.length, moving:mv.length, screenAngLast: last&&+last.ang.toFixed(1), screenAngFirst: mv[0]&&+mv[0].ang.toFixed(1), v: last&&[+last.vx.toFixed(2),+last.vz.toFixed(2)], yaw:last&&+last.yaw.toFixed(3), alpha:+log[log.length-1].a.toFixed(3), dpos:[+(log[log.length-1].x).toFixed(2),+(log[log.length-1].z).toFixed(2)]});
    await p.close();
  }
  require('fs').writeFileSync(OUT+'/w9e.json', JSON.stringify(res)); console.log(res.map(r=>JSON.stringify(r)).join('\n'));
  await b.close();
})();
