/**
 * STEP 2.6 — renders the BLADE design sheets with the in-repo sheet renderer (sheet.html + src/sheet.ts).
 * Requires the Vite dev server:  npx vite --port 5199 --strictPort
 * Run:  node tools/render-sheets.cjs [http://localhost:5199]
 * Output: ../docs/step2.6/sheets/raw/*.png (single views) and ../docs/step2.6/sheets/NN-*.png (labelled sheets).
 * Renderer: headless Chromium, SwiftShader (software GL). Lighting = game lighting (hemi 0.7 + sun 3), no env map.
 */
const { chromium } = require("playwright");
const fs = require("node:fs");
const path = require("node:path");

const BASE = process.argv[2] || "http://localhost:5199";
const OUT = path.resolve(__dirname, "../../docs/step2.6/sheets");
const RAW = path.join(OUT, "raw");
fs.mkdirSync(RAW, { recursive: true });

const POSE = "view=three4&alpha=0.5&beta=0.95&ground=1&zoom=1.9&ty=0.6";
const FACE = "view=three4&zoom=0.28&ty=1.2&alpha=1.2&beta=1.4";
const WPN = "view=side&zoom=0.5&ty=0.6&tz=0.5";
// Mid hit-window clip times (moves.ts: startup + active/2).
const ATTACKS = [
  ["Attack1", 0.14, "L1"],
  ["Attack2", 0.13, "L2"],
  ["Attack3", 0.17, "L3"],
  ["Attack4", 0.23, "L4"],
  ["HeavySlash", 0.12, "HEAVY"],
  ["StormBreaker", 0.64, "STORM"],
];

/** [name, query, w, h] */
const JOBS = [
  ...["front", "side", "back", "three4"].flatMap((v) => [
    [`final_${v}`, `view=${v}`, 520, 640],
    [`blockout_${v}`, `view=${v}&model=blockout`, 520, 640],
    [`lod1_${v}`, `view=${v}&model=final-lod1`, 520, 640],
  ]),
  ...["Idle", "Alert", "Attack", "Hit", "Victory"].map((e) => [`expr_${e}`, `${FACE}&expr=${e}`, 300, 300]),
  ["wpn_drawn", `${WPN}&drawn=1`, 360, 360],
  ["wpn_half", `${WPN}&drawn=0.5`, 360, 360],
  ["wpn_sheathed", `${WPN}&drawn=0`, 360, 360],
  ["wpn_storm", `${WPN}&drawn=1&energy=1`, 360, 360],
  ["pose_Idle", `${POSE}&clip=Idle&drawn=0`, 360, 360],
  ...ATTACKS.map(([c, t, m]) => [`pose_${c}`, `${POSE}&clip=${c}&t=${t}&sectors=${m}${c === "StormBreaker" ? "&energy=1" : ""}`, 360, 360]),
  ...ATTACKS.map(([c, t, m]) => [`blockpose_${c}`, `${POSE}&clip=${c}&t=${t}&sectors=${m}&model=blockout`, 360, 360]),
  ["pose_Run", `${POSE}&clip=Run&t=0.15`, 360, 360],
  ["pose_Jump", `${POSE}&clip=Jump&t=0.15`, 360, 360],
  ["pose_Dash", `${POSE}&clip=Dash&t=0.1`, 360, 360],
  ["pose_Hurt", `${POSE}&clip=Hurt&t=0.1&expr=Hit`, 360, 360],
  ["pose_Victory", `${POSE}&clip=Victory&t=1.4&expr=Victory`, 360, 360],
  ["pose_Defeat", `${POSE}&clip=Defeat&t=1.4&expr=Hit&drawn=0`, 360, 360],
];

const label = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;");
function sheetHtml(title, sub, cells, cols, cellW) {
  const items = cells
    .map(([img, cap]) => `<figure><img src="file://${path.join(RAW, img + ".png")}" style="width:${cellW}px"/><figcaption>${label(cap)}</figcaption></figure>`)
    .join("");
  return `<!doctype html><html lang="ko"><meta charset="utf-8"><style>
body{margin:0;background:#11161f;color:#e8eef6;font-family:"Noto Sans CJK KR","Noto Sans KR",sans-serif;padding:24px}
h1{margin:0 0 4px;font-size:26px}p{margin:0 0 16px;color:#9fb0c4;font-size:14px}
.g{display:grid;grid-template-columns:repeat(${cols},${cellW}px);gap:10px}
figure{margin:0;background:#1b2230;border-radius:8px;overflow:hidden}img{display:block}
figcaption{padding:6px 8px;font-size:14px;color:#cfe3f5}
.tag{display:inline-block;background:#3a2a10;color:#ffcf7a;border-radius:4px;padding:2px 8px;font-size:12px;margin-left:8px;vertical-align:middle}
</style><body><h1>${label(title)}<span class="tag">FINAL_CANDIDATE · 절차 생성 · 아트 검수 전</span></h1><p>${label(sub)}</p><div class="g">${items}</div></body></html>`;
}

const SHEETS = [
  ["01-turnaround", "BLADE 최종 디자인 후보 — 턴어라운드", "정사영 · 휴지 자세(Idle 0초) · 게임 조명. 정면 / 측면(오른쪽) / 후면 / 3/4", ["front", "side", "back", "three4"].map((v) => [`final_${v}`, { front: "정면", side: "측면", back: "후면", three4: "3/4" }[v]]), 4, 400],
  ["02-expressions", "BLADE 표정 시트", "눈 모프 타깃 (BLADE_eyes). Idle = 기본 형태, 나머지 4종 = 모프 가중치 1", ["Idle", "Alert", "Attack", "Hit", "Victory"].map((e) => [`expr_${e}`, e]), 5, 300],
  ["03-weapon", "BLADE 무기 — 에너지 블레이드", "좌우 독립 에너지 블레이드 (손 = 손잡이 일체, RightBladeEnergy/LeftBladeEnergy 관절 스케일로 수납). 끝점 = 블레이드 로컬 (0, -0.68, 0) = 트레일·판정 기준점", [["wpn_drawn", "전개 (drawn 1)"], ["wpn_half", "전개 중 (0.5)"], ["wpn_sheathed", "수납 (0)"], ["wpn_storm", "Storm 발광 (energy 1)"]], 4, 360],
  ["04-poses", "BLADE 주요 포즈 + 판정 범위", "공격 포즈 = 히트 윈도우 중앙 시각. 주황 부채꼴 = moves.ts 판정 범위(사거리·각도). 판정은 모델이 아닌 캐릭터 루트 기준", [["pose_Idle", "Idle (수납)"], ...ATTACKS.map(([c, t]) => [`pose_${c}`, `${c} t=${t}s`]), ["pose_Run", "Run"], ["pose_Jump", "Jump"], ["pose_Dash", "Dash"], ["pose_Hurt", "Hurt (Hit)"], ["pose_Victory", "Victory (신규)"], ["pose_Defeat", "Defeat (신규)"]], 6, 300],
  ["05-comparison", "블록아웃 v0 ↔ 최종 후보 v1 비교", "같은 리그·같은 클립·같은 판정. 위: 블록아웃(TEMPORARY_BLOCKOUT), 아래: 최종 후보(FINAL_CANDIDATE)", [...["front", "side", "three4"].map((v) => [`blockout_${v}`, `블록아웃 ${v}`]), ["blockpose_Attack3", "블록아웃 Attack3"], ...["front", "side", "three4"].map((v) => [`final_${v}`, `최종 후보 ${v}`]), ["pose_Attack3", "최종 후보 Attack3"]], 4, 300],
  ["06-lod", "LOD0 ↔ LOD1", "LOD0 BLADE_final_v1.glb / LOD1 BLADE_final_v1_lod1.glb (세그먼트 약 0.65배)", [["final_three4", "LOD0 3/4"], ["lod1_three4", "LOD1 3/4"], ["final_front", "LOD0 정면"], ["lod1_front", "LOD1 정면"]], 4, 300],
];

(async () => {
  const browser = await chromium.launch({ args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader"] });
  const page = await browser.newPage();
  let failed = 0;
  for (const [name, q, w, h] of JOBS) {
    await page.setViewportSize({ width: w, height: h });
    await page.goto(`${BASE}/sheet.html?${q}`);
    const r = await page.waitForFunction(() => window.__sheetReady, null, { timeout: 90000 }).then((x) => x.jsonValue());
    if (r.error) {
      failed++;
      console.log("ERROR", name, r.error);
    }
    await page.screenshot({ path: path.join(RAW, `${name}.png`) });
  }
  const sp = await browser.newPage({ viewport: { width: 1400, height: 800 } });
  for (const [file, title, sub, cells, cols, cellW] of SHEETS) {
    const html = path.join(RAW, `${file}.html`);
    fs.writeFileSync(html, sheetHtml(title, sub, cells, cols, cellW));
    await sp.goto(`file://${html}`);
    await sp.waitForLoadState("load");
    const box = await sp.evaluate(() => ({ w: document.body.scrollWidth, h: document.body.scrollHeight }));
    await sp.setViewportSize({ width: box.w, height: box.h });
    await sp.screenshot({ path: path.join(OUT, `${file}.png`), fullPage: true });
    fs.unlinkSync(html);
    console.log("sheet", file);
  }
  await browser.close();
  console.log(JSON.stringify({ raw: JOBS.length, sheets: SHEETS.length, failed }));
  process.exit(failed ? 1 : 0);
})();
