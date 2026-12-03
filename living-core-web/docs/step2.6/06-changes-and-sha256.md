# STEP 2.6 — 변경 파일 · SHA-256 전후

기준 커밋 `2e43cae` (STEP 2.5). SHA-256 앞 16자리 표기 (전체 값은 `sha256sum`으로 재현).

## 1. 수정된 기존 파일 (4개)
| 파일 | 변경 전 (2e43cae) | 변경 후 | 내용 |
|---|---|---|---|
| `step2-blade/README.md` | `2b8b53ca0b45f6c2…` | `8b3f64215c7d09a9…` | STEP 2.6 절 추가 |
| `step2-blade/src/blade/asset.ts` | `1e4b84d819f3b63e…` | `6b295138814b5325…` | `BLADE_GLB`(블록아웃) 유지 + 모델 목록·`resolveBladeModel` |
| `step2-blade/src/blade/contract.ts` | `a840bcb52b37ec93…` | `cc6a06584eea3b59…` | `FINAL_CANDIDATE` 상태 허용, 스키닝 메시 높이 측정(`opts.bin`). 기존 규칙·수치 완화 없음 |
| `step2-blade/src/main.ts` | `a767f09b84612a39…` | `fe3d3370d7435506…` | `?model=`, 연출 계층 연결, 빌드 ID `step2.6-blade-0.4.0`, 화면 라벨 |

- diff 통계: 4 files, +114 / −12 (`git diff --stat 2e43cae`)

## 2. 신규 파일
| 파일 | SHA-256 |
|---|---|
| `step2-blade/public/assets/models/BLADE_final_v1.glb` | `608f31af08bc2a9d…` |
| `step2-blade/public/assets/models/BLADE_final_v1_lod1.glb` | `5d6605ec0352c9d8…` |
| `step2-blade/tools/meshkit.ts` | `318ac430bb39df89…` |
| `step2-blade/tools/make-blade-final-glb.ts` | `6d241d7ac6c82cb1…` |
| `step2-blade/tools/validate-blade-glb.ts` | `d9bb1e10f3624b5f…` |
| `step2-blade/tools/attack-timing.ts` | `66e99e3f772fb594…` |
| `step2-blade/tools/render-sheets.cjs` | `316f5eaef995faa7…` |
| `step2-blade/sheet.html` | `7ff7782f9e23be9c…` |
| `step2-blade/src/sheet.ts` | `b04b63125867d3ed…` |
| `step2-blade/src/blade/clipsFinal.ts` | `a8e1021cf637918e…` |
| `step2-blade/src/render/bladeExtras.ts` | `aeb8142f9cf75160…` |
| `step2-blade/src/render/bladePresentation.ts` | `a4d4c39de0f0337a…` |
| `step2-blade/tests/unit/blade-final.test.ts` | `364287cbbc069889…` |
| `step2-blade/tests/e2e/run-e2e-step2_6.cjs` | `de653a683c7716a6…` |
| `docs/step2.6/*.md`, `docs/step2.6/sheets/**` | 문서·시트 |
| `step2-blade/tests/e2e/results/step2.6/**` | E2E 결과 |

## 3. 보존 확인 (변경 전 = 변경 후)
| 파일 | SHA-256 (동일) |
|---|---|
| `step2-blade/public/assets/models/BLADE_blockout_v0.glb` | `15fef78b622d06ee…` |
| `step2-blade/src/render/blade.ts` | `a7752cf0f826acb0…` |
| `step2-blade/src/blade/clips.ts` | `aadd813ba06155fc…` |
| `step2-blade/src/blade/rig.ts` | `44afcced681c94b6…` |
| `step2-blade/src/game/moves.ts` | `c028134537e5463e…` |
| `step2-blade/src/game/combat.ts` | `d2b2a7893824ce3d…` |
| `step2-blade/tools/make-blade-glb.ts` | `6e8ece869d1807a9…` |
| `step2-blade/tests/e2e/run-e2e-step2.cjs` | `e7295ec1461dabdd…` |
| `step2-blade/tests/e2e/run-e2e-step2_5.cjs` | `310bee02622c3c35…` |
| `step2-blade/tests/unit/blade-contract.test.ts` | `6719e07ef8cd0ff3…` |

- 디렉터리 단위: `git diff --quiet 2e43cae -- docs/step2 docs/step2.5 step1-tech-spike step2-blade/tests/e2e/results/step2 step2-blade/tests/e2e/results/step2.5` → **변경 없음**
- 수정된 추적 파일은 1항의 4개뿐 (기존 테스트·결과·문서·모델 삭제/덮어쓰기 없음)

## 4. Artifact
- https://claude.ai/artifact/1iNPnvoYVdF939WEyHff2Y **Version 3** (기본 = 최종 후보). 비공개 (소유자만)
- 같은 번들을 로컬 서버에서 열어 확인: 기본 최종 후보 / `?model=blockout` 둘 다 로드, 페이지 오류 0. Artifact 뷰어 안에서 `?model=` 쿼리 전달 여부는 **미확인** [가능성: 뷰어가 쿼리를 전달하지 않으면 블록아웃 비교는 로컬 실행 필요]
