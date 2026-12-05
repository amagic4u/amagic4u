// W9.5 measurement harness v1.0 (scratchpad only; no repo changes). Instrumentation is runtime-only, in the page.
const { chromium } = require('playwright');
const VERSION = 'w95-harness-1.0';
const ARGS = ['--use-gl=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'];
async function boot(b, w, h, { touch=false, freeze=null } = {}) {
  const ctx = await b.newContext({ viewport:{width:w,height:h}, hasTouch:touch, isMobile:touch });
  const p = await ctx.newPage(); await p.goto('http://localhost:4173/');
  await p.waitForFunction(() => window.__spike && window.__spike.ready, null, { timeout: 90000 });
  await p.waitForTimeout(3000);
  await p.evaluate(([w,h,freeze]) => {
    const S = window.__spike, cam = S.scene.activeCamera; window.__W=w; window.__H=h; window.__log=[]; window.__rec=false;
    window.__proj = (pt, m) => { const x=pt.x*m[0]+pt.y*m[4]+pt.z*m[8]+m[12], y=pt.x*m[1]+pt.y*m[5]+pt.z*m[9]+m[13], ww=pt.x*m[3]+pt.y*m[7]+pt.z*m[11]+m[15]; return { x:(x/ww*0.5+0.5)*w, y:(1-(y/ww*0.5+0.5))*h }; };
    window.__ang = (a, d) => { const m=cam.getTransformationMatrix().m; const p0=window.__proj(a,m), p1=window.__proj({x:a.x+d.x,y:a.y,z:a.z+d.z},m); return Math.atan2(-(p1.y-p0.y), p1.x-p0.x)*180/Math.PI; };
    if (freeze) {
      const V = cam.target.constructor, orig = cam.setTarget.bind(cam);
      let pd=null, o=cam; while (o && !(pd=Object.getOwnPropertyDescriptor(o,'radius'))) o=Object.getPrototypeOf(o);
      let rv = cam.radius; window.__allowR=false;
      Object.defineProperty(cam,'radius',{ configurable:true, get(){ return pd && pd.get ? pd.get.call(cam) : rv; }, set(v){ if(!window.__allowR) return; if(pd && pd.set) pd.set.call(cam,v); else rv=v; } });
      cam.setTarget = () => {};
      window.__aim = (x,y,z,alpha,beta,radius) => { window.__allowR=true; orig(new V(x,y,z)); cam.radius=radius; cam.alpha=alpha; cam.beta=beta; window.__allowR=false; };
      if (freeze==='design') window.__aim(0,1,0,-3*Math.PI/4,0.95,16);
    }
    S.scene.onAfterRenderObservable.add(() => { if(!window.__rec) return; const ch=S.character, sp=Math.hypot(ch.vx,ch.vz);
      window.__log.push({ t:performance.now(), a:cam.alpha, b:cam.beta, r:cam.radius, tx:cam.target.x, tz:cam.target.z, x:ch.x,y:ch.y,z:ch.z, vx:ch.vx,vz:ch.vz, yaw:ch.yaw, sp, ang: sp>0.3 ? window.__ang({x:ch.x,y:ch.y,z:ch.z},{x:ch.vx/sp,z:ch.vz/sp}) : null }); });
  }, [w,h,freeze]);
  return p;
}
const stats = a => { const n=a.length; if(!n) return null; const m=a.reduce((s,v)=>s+v,0)/n; const sd=n>1?Math.sqrt(a.reduce((s,v)=>s+(v-m)**2,0)/(n-1)):null; return { n, mean:+m.toFixed(3), min:+Math.min(...a).toFixed(3), max:+Math.max(...a).toFixed(3), sd:sd===null?null:+sd.toFixed(3), range:+(Math.max(...a)-Math.min(...a)).toFixed(3) }; };
const wrap = d => ((d+540)%360)-180; // to (-180,180]
module.exports = { chromium, ARGS, boot, stats, wrap, VERSION };
