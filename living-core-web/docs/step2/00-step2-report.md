# LIVING CORE WEB — STEP 2 BLADE 캐릭터 버티컬 슬라이스 결과 보고

작성일 2026-12-03 · 빌드 `step2-blade-0.3.0` · 위치 `living-core-web/step2-blade/` (별도 버전)

## 0. 사전 확인 (STEP 1 Android 결과)
- **원본 보고서 존재**: `step1-tech-spike/tests/device-results/android-2026-12-03-kz6fcajtjz4cgihxiejy.json`
- 기기 `SM-S936N` (상용 명칭: Information unavailable (정확한 명칭을 확인할 수 없음)), Claude Android 앱 WebView 158.0.8127.46, Adreno 830
- 자동 33/33 PASS, 수동 M1-M5 PASS, M6·M7a·M7b NOT TESTED, 저장 PASS, FAIL 0
- 신규 문제 I20(GPU 타이머), I21(벽 관통 0.12m) → **STEP 2에서 수정** (P0 아님, FAIL 0 → 진입)
- 상세: `docs/step1/06-verification-supplement.md` 8-1

## 1. 결론
| 완료 조건 | 상태 | 근거 |
|---|---|---|
| BLADE 모델 정상 표시 | **충족 (임시 블록아웃)** | E2E S01, 스크린샷 |
| 임시/최종 에셋 구분 | **충족** | `assetStatus: TEMPORARY_BLOCKOUT`, 화면 표기 |
| 이동·점프 자연스러움 | **PC 충족** (수치 검증), 체감은 실기기 미확인 | S03, 단위 anim-state |
| 4연타·강공격·Storm Breaker 작동 | **충족** | S05-S09, K01-K08 |
| 피해 정확 | **충족** | 10/10/14/22, 30-50, 68 |
| 애니메이션-판정 동기화 | **충족** | K09, S04 오차 0.0000m |
| PC 회귀 FAIL 0 | **충족** | 단위 125, 패널 51, E2E FAIL 0 |
| Android 미검증 목록 | **작성** | `05-issues-and-android.md` §2 |

- **최종 아트 아님**: 모델·애니메이션은 블록아웃 수준. "프리미엄 스타일라이즈드 3D"는 **미완료**
- **실제 Android**: STEP 2 빌드 **NOT TESTED**

## 2. 변경 파일 목록
**STEP 1 쪽 (코드 무변경, 문서·결과만)**
- `docs/step1/04-issues-and-resolutions.md` (I20, I21 추가)
- `docs/step1/06-verification-supplement.md` (Android 실측 반영, STEP 2 진입 판단)
- `step1-tech-spike/tests/device-results/android-2026-12-03-*.json` (원본 보관)

**STEP 2 신규 버전 `step2-blade/`** (STEP 1 복사 후 수정, 저장 DB 이름 분리)
| 구분 | 파일 |
|---|---|
| 신규 | `src/game/moves.ts`, `combat.ts`, `testkit.ts` |
| 신규 | `src/blade/rig.ts`, `quat.ts`, `clips.ts`, `fk.ts`, `asset.ts` |
| 신규 | `src/render/blade.ts`, `combatFx.ts`, `occlusion.ts`, `src/audio/sfx.ts` |
| 신규 | `src/verify/combatScenarios.ts`, `bladeManual.ts` |
| 신규 | `tools/make-blade-glb.ts`, `public/assets/models/BLADE_blockout_v0.glb` |
| 신규 | `tests/unit/combat`, `blade-anim`, `anim-state`, `i21-penetration`, `occlusion` (.test.ts), `tests/e2e/run-e2e-step2.cjs` |
| 수정 | `src/main.ts`, `index.html`, `src/core/character.ts` (I21, StepModifiers), `src/core/input.ts` (행동 입력), `src/input/devices.ts` (버튼·마우스), `src/render/scene.ts` (GLB 바이트 로드, 전투 카메라, 벽 개별 메시) |
| 수정 | `src/verify/panel.ts`, `scenarios.ts`, `kv.ts`, `src/save/saveStore.ts`, `selfTest.ts` (DB 이름 `livingcore-web-step2-blade*`) |
| 수정 | `package.json`, `tsconfig.json`, `scripts-make-artifact-page.py`, `public/assets/models/ATTRIBUTION.md`, `tests/unit/base64.test.ts` (픽스처 경로 → STEP 1 Fox) |
| 제거 (STEP 2 복사본에서만) | `public/assets/models/Fox.glb`, `Avocado.glb` |

## 3. 모델 출처 및 라이선스
- 저장소 자체 생성 (`tools/make-blade-glb.ts`), 제3자 에셋 0, 사운드 실시간 합성 → `01-assets-and-license.md`

## 4. 구현 기능
- **이동**: Idle/Walk/Run/Start/Stop/Turn/Jump/Fall/Land/Dash, 대각선 정규화, 프레임 독립, 지형·발판 충돌, 공중 제어
- **전투**: 4연타(좌측/우측/교차/회전 베기), 충전 강공격, Storm Breaker(5타, 쿨다운 8s), 대시(무적·캔슬), 입력 우선순위
- **피격 반응**: 넉백, 경직, 히트스톱, 플래시, 기울기, 데미지 숫자, 효과음, 카메라 흔들림
- **적**: 더미 3, 펄스 드론 1 (회피 가능)
- **카메라**: 쿼터뷰 유지, 전투 시 적 중심으로 35% 이동·줌아웃, 점프 시 지면 포함, 착지 지점 마커, 벽 가림 시 반투명(0.3)
- **UI**: HP 바, STORM 쿨다운, 콤보 단계, HIT/MISS, 터치 버튼 5개(비중첩), 디버그 HUD 접기(터치 기기 기본 접힘)
- **입력**: PC 키보드(WASD/Space/J/K/L·E/Shift) + 마우스(좌/우), Android 터치(조이스틱 + 버튼)

## 5. 애니메이션 목록
- 18개 클립 → `02-animation-list.md`

## 6. 타격 판정 및 데미지
- 프레임 데이터·판정 형태·우선순위 → `03-hit-and-damage.md`

## 7. 테스트 결과
| 구분 | 결과 |
|---|---|
| 타입 검사 (tsc) | 오류 0 |
| 단위 (STEP 2) | 125/125 PASS |
| 단위 (STEP 1 원본) | 70/70 PASS |
| 패널 자동 (PC) | 51/51 PASS (CBT 18 포함) |
| E2E PC | 16항목 FAIL 0 (S14 INFO) |
| E2E Android 에뮬레이션 | 8항목 PASS(emulated) / PASS |
| 실제 Android | **NOT TESTED** |
- 상세 → `04-test-results.md`

## 8. PC 링크
- **artifact**: https://claude.ai/artifact/1iNPnvoYVdF939WEyHff2Y (Version 1, 비공개, db `reports`)
- 로컬: `cd living-core-web/step2-blade && npm ci && npm run build && npm run preview` → http://localhost:4173

## 9. Android 링크
- 같은 artifact 링크 (Claude Android 앱 또는 브라우저). 비공개이므로 계정 소유자만 열림
- 검증 절차 → `05-issues-and-android.md` §3

## 10. 미완료 항목
| 항목 | 상태 |
|---|---|
| 최종 아트 모델 (프리미엄 스타일라이즈드 3D) | **미완료** (블록아웃만) |
| 최종 애니메이션 (스키닝·2차 모션) | **미완료** |
| 실제 Android 검증 (B1-B5, A1-A5, M6/M7a/M7b) | **NOT TESTED** |
| I24 Storm 경계 ±1타 | 알려진 한계 |
| 번들 최적화 (I26) | 미착수 |
| 효과음 품질 (합성음 수준) | 임시 |

## 11. STEP 3 진입 가능 여부
- **판정: 조건부 가능**
- **근거**
  - 전투 코어(판정·데미지·우선순위·주사율 독립)는 PC에서 수치로 검증됨 → 그 위에 적·지역 콘텐츠를 쌓을 수 있음
  - 모델 교체 경로가 테스트로 고정됨 (노드명·클립명·키 시간)
- **진입 전 조건**
  1. STEP 2 빌드 **실제 Android 검증** 보고서 (B1-B5 PASS, 패널 51/51, I20 해소 확인, FPS)
  2. 실기기 조작감 피드백 (콤보 리듬, 버튼 크기·위치)
- **STEP 3과 병행 가능**: 최종 아트 제작 (블록아웃과 같은 리그 규격)
