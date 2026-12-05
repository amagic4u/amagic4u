const { chromium } = require('playwright');
const OUT = process.argv[2];
const DIAG = { 'up+right':['KeyW','KeyD',45], 'up+left':['KeyW','KeyA',135], 'down+right':['KeyS','KeyD',-45], 'down+left':['KeyS','KeyA',-135] };
async function boot(b, w, h, touch) {
  const ctx = await b.newContext({ viewport:{width:w,height:h}, hasTouch: !!touch, isMobile: !!touch });
  const p = await ctx.newPage(); await p.goto('http://localhost:4173/');
  await p.waitForFunction(() => window.__spike && window.__spike.ready, null, { timeout: 90000 }); await p.waitForTimeout(3000);
  await p.evaluate(([w,h]) => { const S=window.__spike; window.__log=[]; window.__rec=false;
    const proj=(pt,m)=>{const x=pt.x*m[0]+pt.y*m[4]+pt.z*m[8]+m[12],y=pt.x*m[1]+pt.y*m[5]+pt.z*m[9]+m[13],ww=pt.x*m[3]+pt.y*m[7]+pt.z*m[11]+m[15];return{x:(x/ww*0.5+0.5)*w,y:(1-(y/ww*0.5+0.5))*h};};
    S.scene.onAfterRenderObservable.add(()=>{ if(!window.__rec) return; const c=S.scene.activeCamera,ch=S.character,m=c.getTransformationMatrix().m; const sp=Math.hypot(ch.vx,ch.vz); let ang=null; if(sp>0.3){const a=proj({x:ch.x,y:ch.y,z:ch.z},m),bb=proj({x:ch.x+ch.vx/sp,y:ch.y,z:ch.z+ch.vz/sp},m);ang=Math.atan2(-(bb.y-a.y),bb.x-a.x)*180/Math.PI;} window.__log.push({a:c.alpha,x:ch.x,z:ch.z,vx:ch.vx,vz:ch.vz,yaw:ch.yaw,ang}); }); }, [w,h]);
  return p;
}
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'] });
  const out = { diag:[], touch:[], aim:null };
  // diagonals: both keydown dispatched in the same task
  for (const [k,[k1,k2,exp]] of Object.entries(DIAG)) {
    const p = await boot(b,480,270,false);
    await p.evaluate(()=>{window.__log.length=0;window.__rec=true;});
    await p.evaluate(([a,c])=>{ for (const code of [a,c]) window.dispatchEvent(new KeyboardEvent('keydown',{code,key:code,bubbles:true})); },[k1,k2]);
    await p.waitForTimeout(700); await p.screenshot({path:`${OUT}/f_${k}.png`});
    await p.evaluate(([a,c])=>{ for (const code of [a,c]) window.dispatchEvent(new KeyboardEvent('keyup',{code,key:code,bubbles:true})); },[k1,k2]);
    const log=await p.evaluate(()=>{window.__rec=false;return window.__log.slice();}); const mv=log.filter(l=>l.ang!==null), l=mv[mv.length-1];
    out.diag.push({k,expected:exp,screenAng:+l.ang.toFixed(1),v:[+l.vx.toFixed(2),+l.vz.toFixed(2)],yaw:+l.yaw.toFixed(3),alpha:+l.a.toFixed(3)});
    await p.context().close();
  }
  // touch joystick (left 45% area, dynamic): drag from (100,150) by 60px in each screen direction
  const DIRS={up:[0,-60,90],down:[0,60,-90],left:[-60,0,180],right:[60,0,0]};
  for (const [k,[dx,dy,exp]] of Object.entries(DIRS)) {
    const p = await boot(b,600,340,true); const cdp = await p.context().newCDPSession(p);
    await p.evaluate(()=>{window.__log.length=0;window.__rec=true;});
    const pt=(x,y)=>[{x,y,id:1}];
    await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:pt(100,200)});
    for (let i=1;i<=6;i++){ await cdp.send('Input.dispatchTouchEvent',{type:'touchMove',touchPoints:pt(100+dx*i/6,200+dy*i/6)}); await p.waitForTimeout(40); }
    await p.waitForTimeout(500); await p.screenshot({path:`${OUT}/g_touch_${k}.png`});
    await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
    const log=await p.evaluate(()=>{window.__rec=false;return window.__log.slice();}); const mv=log.filter(l=>l.ang!==null), l=mv[mv.length-1];
    out.touch.push({k,expected:exp,screenAng:l?+l.ang.toFixed(1):null,v:l?[+l.vx.toFixed(2),+l.vz.toFixed(2)]:null,alpha:l?+l.a.toFixed(3):null});
    await p.context().close();
  }
  // item 9: aim vs move. Target opposite to move direction.
  {
    const p = await boot(b,480,270,false);
    const info = await p.evaluate(()=>{ const W=window.__spike.world; return W.targets.map(t=>({id:t.id,x:t.x,z:t.z,hp:t.hp,alive:t.alive,r:t.radius})); });
    out.targets = info.slice(0,4);
    out.aim = await p.evaluate(async () => {
      const S=window.__spike, W=S.world, ch=S.character, t=W.targets.find(t=>t.alive); 
      S.teleport(t.x-1.6, t.z); // target is +X of player at 1.6 m
      await new Promise(r=>setTimeout(r,800));
      const hp0=t.hp, y0=ch.yaw;
      // hold LEFT stick = screen-left = world (-X,+Z) is away-ish; use keyboard A. then press attack J
      const fire=(type,code)=>window.dispatchEvent(new KeyboardEvent(type,{code,key:code,bubbles:true}));
      fire('keydown','KeyA'); await new Promise(r=>setTimeout(r,200));
      fire('keydown','KeyJ'); await new Promise(r=>setTimeout(r,60)); fire('keyup','KeyJ');
      const yawAtAttack=ch.yaw; const dirToTarget=Math.atan2(t.x-ch.x,t.z-ch.z);
      await new Promise(r=>setTimeout(r,900)); fire('keyup','KeyA');
      return { yawBefore:y0, yawAtAttack, dirToTarget, hp0, hp1:t.hp, moveVel:[ch.vx,ch.vz] };
    });
    await p.screenshot({path:`${OUT}/h_aim.png`});
    await p.context().close();
  }
  require('fs').writeFileSync(OUT+'/w9f.json',JSON.stringify(out)); console.log(JSON.stringify(out,null,1));
  await b.close();
})();
