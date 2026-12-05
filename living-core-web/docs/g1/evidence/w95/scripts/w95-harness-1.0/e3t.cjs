const { chromium, ARGS, boot, stats, wrap, VERSION } = require('./lib.cjs');
const [OUT, W, H, INPUT, N] = [process.argv[2], +process.argv[3], +process.argv[4], process.argv[5], +process.argv[6]||10];
const K = 0.7071067811865476, fs=require('fs');
// start points chosen with >= 4 m obstacle-free runway (see src/core/world.ts OBSTACLES)
const DIRS = {
  up:{keys:['KeyW'],world:[K,K],start:[-4,-14],drag:[0,-1]}, down:{keys:['KeyS'],world:[-K,-K],start:[-4,-14],drag:[0,1]},
  left:{keys:['KeyA'],world:[-K,K],start:[-4,-14],drag:[-1,0]}, right:{keys:['KeyD'],world:[K,-K],start:[-4,-14],drag:[1,0]},
  'up+right':{keys:['KeyW','KeyD'],world:[1,0],start:[-4,-14]}, 'up+left':{keys:['KeyW','KeyA'],world:[0,1],start:[-4,-14]},
  'down+right':{keys:['KeyS','KeyD'],world:[0,-1],start:[-4,-14]}, 'down+left':{keys:['KeyS','KeyA'],world:[-1,0],start:[-4,-14]},
};
const wanted = (process.env.ONLY ? process.env.ONLY.split(',') : (INPUT==='touch' ? ['up','down','left','right'] : Object.keys(DIRS)));
(async () => {
  const b = await chromium.launch({ args: ARGS }); const p = await boot(b,W,H,{touch:INPUT==='touch',freeze:'design'});
  const cdp = INPUT==='touch' ? await p.context().newCDPSession(p) : null; const R = { version:VERSION, W,H,INPUT,N, results:{} };
  for (const k of wanted) { const d=DIRS[k]; const cyc=[];
    for (let i=0;i<N;i++) {
      await p.evaluate(([s])=>{ const S=window.__spike, y=S.terrainHeight(s[0],s[1]); S.teleport(s[0],s[1]); window.__aim(s[0],y+1,s[1],-3*Math.PI/4,0.95,16); window.__log.length=0; window.__rec=true; }, [d.start]);
      await p.waitForTimeout(700);
      if (INPUT==='touch') { const sx=0.3*W, sy=0.65*H, D=50; const pt=(x,y)=>[{x,y,id:1}];
        await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:pt(sx,sy)});
        for (let s=1;s<=5;s++){ await cdp.send('Input.dispatchTouchEvent',{type:'touchMove',touchPoints:pt(sx+d.drag[0]*D*s/5,sy+d.drag[1]*D*s/5)}); await p.waitForTimeout(30); }
        await p.waitForTimeout(900); await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
      } else {
        await p.evaluate((ks)=>{ for (const code of ks) window.dispatchEvent(new KeyboardEvent('keydown',{code,key:code,bubbles:true})); }, d.keys);
        await p.waitForTimeout(900);
        await p.evaluate((ks)=>{ for (const code of ks) window.dispatchEvent(new KeyboardEvent('keyup',{code,key:code,bubbles:true})); }, d.keys);
      }
      await p.waitForTimeout(500);
      const L = await p.evaluate(()=>{window.__rec=false;return window.__log.slice();});
      const mv = L.filter(l=>l.ang!==null); if(!mv.length){cyc.push({fail:'no motion'});continue;}
      const mx = Math.max(...mv.map(l=>l.sp)); const steady = mv.filter(l=>l.sp>=0.9*mx).slice(0,6);
      const first = mv[0]; const wd = (l)=>Math.atan2(l.vz,l.vx)*180/Math.PI; // ground dir angle (deg) from +X toward +Z
      const idealW = Math.atan2(d.world[1],d.world[0])*180/Math.PI;
      const mean = a=>a.reduce((s,v)=>s+v,0)/a.length; const cmean = a=>{ const sx=a.reduce((s,v)=>s+Math.cos(v*Math.PI/180),0), sy=a.reduce((s,v)=>s+Math.sin(v*Math.PI/180),0); return Math.atan2(sy,sx)*180/Math.PI; };
      const sAng = cmean(steady.map(l=>l.ang)), sW = mean(steady.map(l=>wrap(wd(l)-idealW)))+0;
      // ideal screen angle from the same frame camera for the ideal world dir (formula)
      cyc.push({ raw:L.map(l=>[Math.round(l.t),+l.x.toFixed(2),+l.z.toFixed(2),+l.vx.toFixed(2),+l.vz.toFixed(2),+l.sp.toFixed(2),+l.yaw.toFixed(2)]), steadyAngs:steady.map(l=>+l.ang.toFixed(2)), maxVelAngs:steady.map(l=>+wd(l).toFixed(2)), startPos:[+L[0].x.toFixed(2),+L[0].z.toFixed(2)], endPos:[+L[L.length-1].x.toFixed(2),+L[L.length-1].z.toFixed(2)], frames:L.length, fps:+(L.length/((L[L.length-1].t-L[0].t)/1000)).toFixed(1), moveFrames:mv.length, maxSp:+mx.toFixed(2), steadyN:steady.length,
        screenSteady:+sAng.toFixed(2), screenFirst:+first.ang.toFixed(2), worldErrSteady:+sW.toFixed(3), worldErrFirst:+wrap(wd(first)-idealW).toFixed(3),
        yawVsVel:+mean(steady.map(l=>wrap(Math.atan2(l.vx,l.vz)*180/Math.PI-l.yaw*180/Math.PI))).toFixed(2),
        alphaRange:+(Math.max(...L.map(l=>l.a))-Math.min(...L.map(l=>l.a))).toFixed(6), betaRange:+(Math.max(...L.map(l=>l.b))-Math.min(...L.map(l=>l.b))).toFixed(6), radiusRange:+(Math.max(...L.map(l=>l.r))-Math.min(...L.map(l=>l.r))).toFixed(6) });
    }
    const ok=cyc.filter(c=>!c.fail);
    R.results[k]={ idealWorldDeg:+(Math.atan2(d.world[1],d.world[0])*180/Math.PI).toFixed(3), fails:cyc.length-ok.length, screenSteady:stats(ok.map(c=>c.screenSteady)), screenFirst:stats(ok.map(c=>c.screenFirst)), worldErrSteady:stats(ok.map(c=>c.worldErrSteady)), worldErrFirst:stats(ok.map(c=>c.worldErrFirst)), yawVsVel:stats(ok.map(c=>c.yawVsVel)), fpsMean:ok.length?+(ok.reduce((s,c)=>s+c.fps,0)/ok.length).toFixed(1):null, cameraRanges:{alphaMax:Math.max(...ok.map(c=>c.alphaRange)),betaMax:Math.max(...ok.map(c=>c.betaRange)),radiusMax:Math.max(...ok.map(c=>c.radiusRange))}, cycles:cyc };
  }
  fs.writeFileSync(`${OUT}/e3t_${W}x${H}_${INPUT}.json`, JSON.stringify(R,null,1)); console.log('done',W,H,INPUT);
  await b.close();
})();
