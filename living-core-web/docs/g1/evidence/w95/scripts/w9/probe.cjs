const { chromium } = require('playwright');
const OUT = process.argv[2];
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: 1280, height: 720 } });
  const errs=[]; p.on('pageerror', e=>errs.push(String(e)));
  await p.goto('http://localhost:4173/');
  await p.waitForFunction(() => window.__spike && (window.__spike.ready || window.__spike.fatal), null, { timeout: 90000 });
  const st = await p.evaluate(() => ({ ready: window.__spike.ready, fatal: window.__spike.fatal, gl: !!window.__spike.gl && !!window.__spike.gl() }));
  console.log(JSON.stringify({ st, errs }));
  if (!st.ready) { await b.close(); return; }
  await p.waitForTimeout(1500);
  const info = await p.evaluate(() => { const s=window.__spike, c=s.camera; return { alpha:c.alpha, beta:c.beta, radius:c.radius, fwd:s.scene && null, ch:{x:s.character.x,z:s.character.z,yaw:s.character.yaw}, hz:s.config.hz }; });
  console.log(JSON.stringify(info));
  await p.screenshot({ path: OUT + '/boot.png' });
  await b.close();
})();
