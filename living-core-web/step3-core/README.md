# LIVING CORE WEB — STEP 2 BLADE 캐릭터 버티컬 슬라이스

STEP 1 기술 검증(`../step1-tech-spike`, **무변경**)을 복사해 만든 **별도 버전**이다. 저장 DB 이름도 분리(`livingcore-web-step2-blade*`)해 STEP 1 저장 데이터와 섞이지 않는다.

- 결과 보고: `../docs/step2/00-step2-report.md`
- **STEP 2.5 (현재 빌드 `step2.5-blade-0.3.1`)**: `../docs/step2.5/00-step2.5-report.md`
  - I24 수정 (내부 전투 틱 1/60s), 낮은 가로 화면 버튼 배치, 기기 자동 점검 D1-D3·B6, 모델 계약 검증기 `src/blade/contract.ts`
  - 단위 144개: `npm run test:unit` / E2E: `node tests/e2e/run-e2e-step2_5.cjs http://localhost:4173/ [--soak]` → `tests/e2e/results/step2.5/`
  - STEP 2 E2E 스크립트 `run-e2e-step2.cjs`는 보존(무변경). STEP 2.5 빌드에서는 S11의 CBT 행 수 기대값(18)이 K11 추가로 19가 되어 S11이 맞지 않을 것으로 예상 [추정, STEP 2.5 빌드로 미실행] → STEP 2.5는 `run-e2e-step2_5.cjs` 사용
- **STEP 2.6 (현재 빌드 `step2.6-blade-0.4.0`)**: `../docs/step2.6/00-step2.6-report.md`
  - 최종 디자인 후보 `BLADE_final_v1.glb` (+ `_lod1`) — **FINAL_CANDIDATE (승인된 최종 아트 아님)**, 기본 모델
  - 모델 선택 `?model=final|final-lod1|blockout`. 표정·블레이드 수납·Victory/Defeat 연출 (렌더 전용)
  - 생성: `node --experimental-strip-types tools/make-blade-final-glb.ts` / 시트: `npx vite --port 5199` 후 `node tools/render-sheets.cjs`
  - E2E: `node tests/e2e/run-e2e-step2_6.cjs http://localhost:4173/ --model=final` (또는 `--model=blockout`) → `tests/e2e/results/step2.6/<model>/`
  - `run-e2e-step2_5.cjs`는 보존(무변경). 기본 모델이 바뀌어 STEP 2.6 빌드에서는 S01(블록아웃 기대)이 맞지 않음 → STEP 2.6은 `run-e2e-step2_6.cjs` 사용
- BLADE 블록아웃: `public/assets/models/BLADE_blockout_v0.glb` — **TEMPORARY_BLOCKOUT (최종 아트 아님)**, 저장소 자체 생성, **무변경** (`?model=blockout`)

## 고정 버전
STEP 1과 동일: `@babylonjs/core`·`@babylonjs/loaders` 9.38.1, `vite` 8.4.1, `typescript` 7.0.2, `vitest` 5.1.2. Node `^20.19.0 || >=22.12.0` (검증 22.23.5).

## 실행
```bash
cd living-core-web/step2-blade
npm ci
npm run dev                                   # http://localhost:5173
npm run build && npm run preview              # http://localhost:4173
npm run test:unit                             # vitest 125개 (STEP 1 물리 회귀 포함)
node tests/e2e/run-e2e-step2.cjs http://localhost:4173/   # 브라우저 검증 (preview 실행 중)
node --experimental-strip-types tools/make-blade-glb.ts   # BLADE GLB 재생성 (결정적)
npx vite build --mode artifact && python3 scripts-make-artifact-page.py   # Artifact용 dist-artifact/
```
- `tests/e2e/run-e2e.cjs`, `run-e2e-supplement.cjs`는 STEP 1 복사본(여우 모델 의존)이라 STEP 2에서는 실행하지 않는다 (I25). STEP 1 원본은 `../step1-tech-spike`에서 실행.

## 조작
| 동작 | PC | Android |
|---|---|---|
| 이동 | WASD / 방향키 | 왼쪽 45% 영역 드래그 (동적 조이스틱) |
| 점프 | Space | JUMP |
| 공격 (4연타) | J / 마우스 왼쪽 | 공격 |
| 강공격 | K / 마우스 오른쪽 누르고 떼기 | 강공격 홀드 |
| Storm Breaker | L / E | STORM |
| 대시 | Shift | 대시 |

## URL 파라미터
STEP 1과 동일 (`hz`, `stress`, `dpr`, `shadow`, `touch=1`, `autopilot=circle`, `hud=0`) + `hudOpen=1` (터치 기기에서도 디버그 HUD 펼침).

## 구조 (STEP 2 추가분)
```
src/game/      moves.ts (프레임 데이터 단일 원천), combat.ts (전투 시뮬레이션, Babylon 비의존), testkit.ts
src/blade/     rig.ts, clips.ts (18 클립 정의), fk.ts (판정 동기화 검사용 FK), quat.ts, asset.ts
src/render/    blade.ts (클립 시간 구동), combatFx.ts (이펙트·HP·데미지 숫자), occlusion.ts
src/audio/     sfx.ts (WebAudio 합성음)
src/verify/    combatScenarios.ts (패널 CBT 18), bladeManual.ts (Android B1-B5)
tools/         make-blade-glb.ts
```
