# STEP 2 — 테스트 결과 (2026-12-03, PC 헤드리스)

## 1. 결론
- **PC 회귀 FAIL 0**: 단위 125/125, 패널 자동 51/51, 브라우저 E2E 67 PASS + 7 PASS(에뮬레이션) + 1 INFO
- **STEP 1 원본 무변경**: STEP 1 단위 70/70 PASS (step1-tech-spike 코드 변경 없음)
- **실제 Android 미검증**: 해당 항목 전부 NOT TESTED → `05-issues-and-android.md`

## 2. 실행 환경
| 항목 | 값 |
|---|---|
| OS | Linux 컨테이너 (클라우드 세션) |
| 브라우저 | Chromium 158.0.8127.36 headless, Playwright 1.63.0 |
| GPU | SwiftShader (소프트웨어) → **FPS 수치는 실기기 대표값 아님** |
| Node | 22.23.5 |

## 3. 단위 테스트 (`npm run test:unit`, 125)
| 파일 | 내용 |
|---|---|
| STEP 1 이관 (physics/loop/input/save 등) | STEP 1 물리·고정 스텝·입력·저장 회귀 |
| `i21-penetration.test.ts` | STEP 1 컨트롤러 관통 > 0.01m 재현, STEP 2 ≤ 1e-9 |
| `combat.test.ts` | 콤보·윈도우 시점·리셋·연타, 중복 방지, 후방 대상, 강공격 최소/최대·반응, Storm 15타·68·쿨다운·빗나감, 대시 3.65m·드론 회피, 우선순위, 대시 캔슬, 재생성, 30/60 일관성 (각 주사율) |
| `blade-anim.test.ts` | GLB 계층, 임시 표시, 클립명·길이, 키 시간, 회전 키 = 베이크, FK 동기화 L1-L4·HEAVY·STORM, 선딜 준비 동작 |
| `anim-state.test.ts` | Idle>Start>Run>Stop>Idle, Walk, Jump>Fall>Land>Idle, Turn, Dash 시간 |
| `occlusion.test.ts` | 벽 가림 판정 |

## 4. 패널 자동 검증 (Android 패널과 동일 코드, 51)
- SIM/CHR/HZ 33개 (STEP 1 동일) + **CBT 18개** (K01-K08 × 30/60Hz, K09 FK 동기화, K10 30/60 교차)

## 5. 브라우저 E2E (`tests/e2e/run-e2e-step2.cjs`)
| ID | 항목 | 결과 | 근거 |
|---|---|---|---|
| S01 | BLADE GLB 로드, 필수 파츠, 18클립, TEMPORARY_BLOCKOUT, Fox 없음 | PASS | missing [], clips 18 |
| S02 | I20 수정: getGPUFrameTimeCounter 등록 | PASS | "function" |
| S03 | 렌더 클립 전환 | PASS | Idle>Start>Run>Stop>Idle, Idle>Jump>Fall>Land>Idle |
| S04 | 렌더 블레이드 끝 = 리그 FK (X 미러 검증) | PASS | 21샘플, 최대 오차 0.0000m |
| S05 | 키보드 J×4 콤보 | PASS | L1>L2>L3>L4, 10/10/14/22 |
| S06 | 키보드 K 0.7s 강공격 | PASS | 충전 0.683s, 피해 38 |
| S07 | 키보드 L Storm + 쿨다운 재발동 차단 + HUD | PASS | 5타, HUD "STORM 5.7s" |
| S08 | Shift 대시 거리 | PASS | 3.65m |
| S09 | 마우스 좌클릭 공격, 우클릭 홀드 강공격 | PASS | swing, heavyRelease |
| S10 | 실행 중 30Hz 전환 후 콤보 동일 | PASS | L1>L2>L3>L4, 10/10/14/22 |
| S11 | 패널 자동 51개 | PASS | 51/51, CBT 18 |
| S12 | 저장소 자가 테스트 13 | PASS | 13/13 |
| S13 | 저장 후 불러오기 위치 복원 | PASS | 오차 0m |
| S14 | 성능 표본 (SwiftShader) | INFO | 11.3 FPS, draw 75, tri 23,100, 스텝 0.019ms |
| S15 | 벽 관통 ≤ 1mm, 순간이동 0 | PASS | 7.2e-16m, 0회 |
| S16 | 페이지 오류 없음 | PASS | [] |
| A.B1-B5 | [에뮬레이션 Pixel 7] 터치 콤보·강공격·Storm·이동 중 대시·멀티터치 공격 | PASS (emulated) ×5 | BladeTracker 자동 판정 |
| A.L1 | [에뮬레이션] 버튼·HUD·조이스틱 영역 비중첩, 화면 내 (세로/가로) | PASS (emulated) | overlaps [] |
| A.R1 | [에뮬레이션] 새로고침 재진입 위치 복원(M7b), B 결과 유지 | PASS (emulated) | 오차 0m |
| A.E1 | 페이지 오류 없음 | PASS | [] |

- 원본 결과: `step2-blade/tests/e2e/results/step2/results.json`, 스크린샷 `pc-storm.png`, `pc-attack.png`, `pixel7-emulated-*.png`
- **"PASS (emulated)"는 실기기 결과가 아님**

## 6. 실패 후 수정 이력 (테스트 기대값 하향 없음)
| 1차 결과 | 원인 | 조치 |
|---|---|---|
| S04 FAIL, 오차 1.02m | 공격 크로스페이드가 프레임 시간 기준 → 느린 프레임에서 활성 구간 첫 프레임에 이전 포즈 표시 (I22) | 공격 클립 페이드를 클립 시간 기준으로 변경 (제품 수정) |
| S08 FAIL, 0m | 테스트가 입력 소비 전에 idle 판정 | 이벤트 대기 후 판정 (테스트 수정) |
| S15 FAIL, 순간이동 3회 | 테스트 순간이동 지점이 발판 내부 → 벽 밀어냄 (I23) | 장애물 밖 지점으로 변경 (테스트 수정) |
| A.B1 FAIL | 동일 경합 (이벤트 대기 누락) | 이벤트 대기 추가 (테스트 수정) |
