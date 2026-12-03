# 06. STEP 1 검증 보완 보고

- 작성일: 2026-12-03
- 대상 빌드: `step1-spike-0.2.0` (커밋은 이 문서와 같은 커밋)
- Artifact 링크: https://claude.ai/artifact/KbXQbtf9zwLDafZMYMc5yx (Version 6, 비공개)
- 결론: **PC(헤드리스 Chromium) 기준 보완 항목 전부 PASS. Android 실기기 항목은 전부 NOT TESTED** (실기기 측정 도구는 완성, 실행 대기)

## 0. 판정 기준 (02 문서와 동일)

| 표기 | 의미 |
|---|---|
| PASS | 이 환경에서 자동 테스트로 확인 |
| PASS (emulated) | 모바일 에뮬레이션(CDP 터치, 가상 visibility, 뷰포트 회전)으로 확인. 실기기 보장 아님 |
| FAIL | 실패 |
| NOT TESTED | 수행하지 않음. **Android 실기기에서 실행하지 않은 항목 전부** |

## 1. 기존 테스트 결과 보존

| 항목 | 처리 |
|---|---|
| STEP 1 원본 결과 파일 (`tests/e2e/results/*.json`, 스크린샷, `T41-revalidation.md`) | **변경 없음** |
| STEP 1 문서 00-05 | 내용 유지, 00/02에 이 문서로의 링크만 추가 |
| 회귀 재실행 | 별도 폴더 `tests/e2e/results/regression-0.2.0/` 에 저장 (`E2E_OUT` 환경 변수 추가) |
| STEP 0 문서 | 변경 없음 |

회귀 재실행 결과 (빌드 0.2.0, 원본 E2E 40건, T80 장시간 제외): **PASS 38, PASS (emulated event) 2, FAIL 0**. T13 점프 상승량이 1.53m → 1.613m로 이론값 1.62m에 근접 (아래 I15 적분 변경 효과).

## 2. 이번에 바꾼 것 (코드)

| 변경 | 이유 | 위치 |
|---|---|---|
| 캐릭터 적분을 등가속도 정확해로 변경 (수직 `y += v·dt + g·dt²/2`, 수평 사다리꼴) | 기존 semi-implicit Euler는 30Hz와 60Hz에서 점프 높이·이동 거리가 달라짐 (I15) | `src/core/character.ts` |
| 실행 중 60/30Hz 전환 (`FixedStepLoop.reconfigure`) | 기존 버튼은 페이지 새로고침 방식 → 상태 유실, 비교 불가 (I17) | `src/core/loop.ts`, `src/main.ts` |
| HUD에서 렌더 FPS, 시뮬레이션 목표/실측, CPU 구간을 분리 표기 | 요구 1-3, 5 | `src/main.ts` |
| 프레임 링버퍼 (간격 백분위, CPU 루프 시간, 프레임당 스텝) | 요구 5 | `src/perf/frameStats.ts` |
| 순간이동 감시 (스텝당 0.6m, 프레임당 상한) | 요구 1-6 | `src/main.ts` |
| 검증 시나리오 33종 (PC 단위 테스트와 기기 내 패널이 **동일 코드** 실행) | 요구 1, 2 | `src/verify/scenarios.ts` |
| Android 조작 체크리스트 자동 판정 (M1-M7b) | 요구 3 | `src/verify/manual.ts`, `src/input/devices.ts` 이벤트 훅 |
| 검증 패널 (HUD `검증` 버튼): 자동 테스트, 체크리스트, Save/Load/Storage test, 결과 전송/JSON 복사 | 요구 3, 4, 6. 기존 `Report JSON`(다운로드)은 Artifact 샌드박스에서 막힘 (I16) | `src/verify/panel.ts` |
| 저장 검증 2건 추가 (체크섬은 맞지만 깨진 JSON, 타입 오류 데이터) | 요구 4 "잘못된 데이터" | `src/save/selfTest.ts` (11 → 13건) |
| 검증 상태 전용 IndexedDB `livingcore-web-step1-spike-verify` | 체크리스트·재진입 정보 보존. 기존 프로젝트 및 스파이크 저장 DB와 분리 | `src/verify/kv.ts` |

정식 캐릭터, 게임 콘텐츠 추가 없음.

## 3. PC 검증 결과

- 환경: Ubuntu 24.04 컨테이너, Headless Chromium 158.0.8127.36, **SwiftShader 소프트웨어 GPU** (FPS 수치는 실기기 대표값 아님)
- 단위 테스트 (vitest): **70/70 PASS** (기존 36 + 시나리오 33 + 커버리지 확인 1)
- 보완 E2E (`tests/e2e/run-e2e-supplement.cjs`): **PASS 48, PASS (emulated) 8, FAIL 0** → `tests/e2e/results/supplement/supplement-results.json`

### 3-1. 시뮬레이션 (요구 1)

| ID | 항목 | 30Hz | 60Hz | 판정 | 핵심 측정값 |
|---|---|---|---|---|---|
| L01 | 렌더 120fps에서 시뮬레이션 주기 분리 | PASS | PASS | PASS | 1,200 렌더 프레임 → 300 / 600 스텝 (정확히 30 / 60 step/s) |
| L02 | 렌더 FPS와 무관한 결정성 | - | PASS | PASS | 60/120/144fps, 불규칙 5-16ms 프레임 → 스텝 180, 최종 위치 비트 단위 동일 |
| L03 | 프레임 드롭 (50/100/250/1000/5000ms 스파이크) | PASS | PASS | PASS | 프레임당 최대 스텝 3 / 5 (상한), 시간 보존 오차 5e-11ms, 프레임당 최대 이동 0.6 / 0.5m |
| L04 | 탭 비활성화 후 복귀 (복귀 첫 프레임에 30초 경과 주입) | PASS | PASS | PASS | 숨김 중 스텝 0, 복귀 첫 프레임 스텝 3 / 5, 이후 정상 |
| L05 | 실행 중 60→30→60Hz 전환 | - | - | PASS | 2초 구간 스텝 120 / 60 / 120, 전환 순간 이동 0m |
| R01 | 실제 페이지 렌더 루프에서 전환 (자동 이동 중) | - | - | PASS | 렌더 38.5 / 38.1 / 43.6 FPS (60 / 30 / 60Hz), 실측 sim 59.9 / 30.1 / 60 step/s, 순간이동 0, 프레임당 최대 이동 0.23m |
| P10 | HUD `60/30Hz` 버튼 (새로고침 없음) | - | - | PASS | 버튼 전 60.2 step/s (렌더 34.1 FPS), 버튼 후 29.9 step/s (렌더 FPS 유지), 페이지 재로딩 없음 |

**주기 전환 시 물리량 비교 (HZ 그룹)**

| ID | 물리량 | 60Hz | 30Hz | 허용 기준 | 판정 |
|---|---|---|---|---|---|
| H01 | 2초 이동 거리 / 최종 속도 | 11.5500m / 6 m/s | 11.5444m / 6 m/s | 차 < 0.01m | PASS (차 5.6mm, 가속 포화가 스텝 중간에 걸리는 양자화) |
| H02 | 점프 정점 | 1.6194m | 1.6194m | 차 < 0.01m (이론 1.62m) | PASS |
| H03 | 체공 시간 | 0.7333s | 0.7333s | 차 ≤ 1/30s (이론 0.72s) | PASS |
| H04 | 중력 (궤적 2계 차분) | -25.0000 | -25.0000 | = -25 m/s² | PASS |
| H05 | 착지 결과 (평지/플랫폼/벽) | 0 / 1.0 / 19.55 | 0 / 1.0 / 19.55 | 높이·위치 동일 | PASS (플랫폼 착지 x는 9.5 / 9.6m: 점프 시작 판정이 스텝 경계에서 이뤄져 1스텝 거리 차) |

### 3-2. 캐릭터 및 지형 (요구 2, 평탄 테스트 지형, 30Hz와 60Hz 각각)

| ID | 항목 | 30Hz | 60Hz | 기준 | 측정 (30Hz / 60Hz) |
|---|---|---|---|---|---|
| C01 | 직선 이동 | PASS | PASS | 2초 11.55m ±0.02, 측면 이탈 0 | 11.544 / 11.550m |
| C02 | 대각선 이동 | PASS | PASS | 입력 (1,1) 정규화, 6 m/s, 45° | 6 m/s, 45° / 동일 |
| C03 | 방향 전환 | PASS | PASS | 90° 회전 0.112s, 속도 전환 0.212s (±1 step) | 0.133, 0.233s / 0.117, 0.217s |
| C04 | 정지 | PASS | PASS | 감속 0.15s ±1 step, 제동 0.45m ±0.02, 정지 후 이동 0 | 0.167s, 0.456m / 0.167s, 0.450m |
| C05 | 플랫폼 진입 및 이탈 (0.3m 단차) | PASS | PASS | 상면 유지, 지면 복귀, 체공 0 | 최대 y 0.3, 체공 0 step |
| C06 | 점프 상승 및 하강 | PASS | PASS | 정점 1.62 ±0.01, 체공 0.72s (+1 step), 대칭 | 1.6194m, 0.733s (상승 0.367s) |
| C07 | 플랫폼 위 착지 (1.0m) | PASS | PASS | 상면 착지 1회 | y=1.0, 착지 1 |
| C08 | 플랫폼 가장자리 낙하 (1.0m) | PASS | PASS | 자유낙하 0.283s ±1 step, 착지 1회, 순간이동 0 | 0.300 / 0.283s |
| C09 | 장애물 충돌 + 벽 미끄러짐 | PASS | PASS | 벽면-반경 정지, 침투 ≤ 1e-6m, 미끄러짐 ≥ 2m | 19.55m, 침투 0, 6.04m |
| C10 | 연속 점프 | PASS | PASS | 입력 4회(지상, 공중, 착지 직전, 지상) → 점프 3, 공중 점프 0. 매 스텝 연타 3초 → 5회 | 3 / 0 / 5 |

모든 시나리오에서 스텝당 이동 ≤ 0.6m (순간이동 0).

### 3-3. Android 조작 (요구 3, PC 에뮬레이션)

| ID | 항목 | 판정 (PC) | 근거 |
|---|---|---|---|
| M1 | 가상 조이스틱 이동 | PASS (emulated) | 조이스틱 입력 중 3.01m 이동 |
| M2 | 이동 중 점프 | PASS (emulated) | 동시 포인터 2, 점프 실행 |
| M3 | 점프 중 방향 전환 | PASS (emulated) | 입력 90°, 이동 방향 90° 변화 |
| M4 | 연속 터치 | PASS (emulated) | 10회 / 694ms, 입력 10 = 소비 10, 유실 0 |
| M5 | 터치 영역 이탈 및 복귀 | PASS (emulated) | 영역 밖 이동 3회(입력 유지), 복귀, 손 뗀 뒤 입력 0 |
| M6 | 백그라운드 전환 | PASS (emulated) | 숨김 1.50초 동안 스텝 0, 복귀 3프레임 최대 1 스텝 (상한 5) |
| M7a | 화면 회전 | PASS (emulated) | 세로→가로, 렌더 419x206 (`dpr=0.5`) / 캔버스 839x412, 비율 오차 0.12% |
| M7b | 재진입 | PASS (emulated) | 실제 페이지 새로고침 후 저장 위치 복원 오차 0m |
| P40 | 음성 대조: 입력 유실 시 M4가 FAIL을 내는지 | PASS | 고의 유실 2건 → M4 = FAIL (판정 로직이 실제로 검출함을 확인) |

### 3-4. 저장 (요구 4)

| 요구 항목 | 판정 (PC) | 근거 |
|---|---|---|
| 정상 저장 | PASS | HUD `Save` 클릭 → `ok:true` (P20), 자체 검사 "save and read" |
| 정상 불러오기 | PASS | 위치 이동 후 `Load` 클릭 → 저장 위치 복원 (P21) |
| 잘못된 데이터 | PASS | 깨진 JSON(체크섬 정상) → 백업 복구, 타입 오류 → 거부 후 백업 복구, 미래 스키마 → 거부·원본 보존 (13건 중 3건) |
| 저장 도중 중단 | PASS | 트랜잭션 abort, 쓰기 중 오류 → 슬롯·백업 불변 |
| 기존 백업 복구 | PASS | 손상 감지 시 last-good 백업에서 복구, 손상본 격리 |
| 체크섬 오류 처리 | PASS | 본문 변조 → 감지·복구, 백업 없으면 오류 반환·레코드 보존 |
| `Storage test` 버튼 | PASS | 13/13 (P22) |
| 탭/앱 강제 종료 중 저장 | **NOT TESTED** | 브라우저 프로세스 종료 시점 재현 불가. IndexedDB 트랜잭션 원자성에 의존 |
| 실제 용량 초과 (`QuotaExceededError`) | **NOT TESTED** | 기존 F2와 동일 |

## 4. Android 검증 결과

**2026-12-03 06:21 UTC 실기기 보고서 1건 수신** (Artifact 데이터베이스 `reports/kz6fcajtjz4cgihxiejy`, 이 세션에서 `ArtifactData list`로 조회).
원본 보존: `step1-tech-spike/tests/device-results/android-2026-12-03-kz6fcajtjz4cgihxiejy.json` (가공 없음).

| 구분 | 항목 | 판정 | 근거 (보고서 필드) |
|---|---|---|---|
| 시뮬레이션 | L01-L05 (7건), H01-H05 (5건) | **12 PASS** | `auto.results` |
| 시뮬레이션 (실제 페이지) | R01 실행 중 30→60→30Hz 전환 | **PASS** | `auto.live`: sim 30 / 60.1 / 30 step/s, 렌더 119.9 / 119.9 / 119.8 fps, 순간이동 0, 최대 프레임 이동 0.142m |
| 캐릭터·지형 | C01-C10 × 30/60Hz (20건) | **20 PASS** | `auto.results` (수치가 PC 결과와 소수 넷째 자리까지 동일) |
| 조작 | M1 조이스틱 이동 | **PASS** | 이동 3.03m |
| 조작 | M2 이동 중 점프 | **PASS** | 조이스틱 길이 0.19 상태에서 점프, 동시 포인터 2 |
| 조작 | M3 점프 중 방향 전환 | **PASS** | 입력 81°, 속도 79° 회전 |
| 조작 | M4 연속 터치 | **PASS** | 8탭 / 1434ms, 입력 8 = 처리 8, 유실 0 |
| 조작 | M5 터치 영역 이탈·복귀 | **PASS** | 영역 밖 이동 45회 모두 입력 유지, 해제 후 축 0 |
| 조작 | M6 브라우저 백그라운드 | **NOT TESTED** | 판정 기록 없음 (`at: null`) |
| 조작 | M7a 화면 회전 | **NOT TESTED** | 판정 기록 없음 |
| 조작 | M7b 재진입 | **NOT TESTED** | `reentry: null` |
| 저장 | Save / Load | **PASS** | `storageLog`: Save 2회 ok (webcrypto, 백업 기록 1회), Load 3회 ok |
| 저장 | Storage test 13건 | **PASS** | 4회 실행 모두 13/13 |
| 입력 집계 | 점프 입력 117 = 처리 117 | 정상 | `app.inputStats` |
| 루프 집계 | 19,504 프레임, 9,300 스텝, clamp 1, cap 2, 순간이동 0 | 정상 | `app.loopStats`, `app.teleport` |

**합계: 자동 33 PASS + R01 PASS + 조작 5 PASS / 3 NOT TESTED + 저장 PASS. FAIL 0.**

### 4-0. 실기기 측정 조건

| 항목 | 값 | 출처 |
|---|---|---|
| 기기 모델 코드 | `SM-S936N` | UA Client Hints `uaModel`. 상용 명칭: **Information unavailable (정확한 명칭을 확인할 수 없음)** |
| OS | Android, 플랫폼 버전 `17.0.0` | UA-CH `uaPlatformVersion` (UA 문자열의 `Android 10`은 축약값) |
| 실행 환경 | **Claude Android 앱 내장 WebView** (`Android WebView 158.0.8127.46`, `ClaudeAndroid/1.261130.19`) | `uaFullVersionList`, `userAgent`. **Chrome 브라우저 단독 실행 결과가 아님** |
| GPU | Qualcomm `Adreno (TM) 830`, WebGL 2.0 | `glRenderer`, `glVersion` |
| 화면 / 뷰포트 / DPR | 412x892 / 411x731 / 2.625, 세로 | `env` |
| 렌더 해상도 | 616x1096 (하드웨어 스케일 0.667 = DPR 상한 1.5) | `env.renderSize` |
| CPU 코어 / 메모리 | 8 / 8GB (`deviceMemory`, 상한 8로 양자화) | `env` |
| 텍스처 압축 | ASTC, ETC2, S3TC, BPTC 지원 | `env.caps` |
| GPU 타이머 쿼리 | 미지원 (`timerQuery: false`) | `env.caps` |
| 저장 할당량 | 약 10GB, 사용 4,282B, persist 미허가 | `app.storageInfo` |

### 4-0-1. 실기기 성능 (보고서 `frames`, `app.samples`)

| 지표 | 값 |
|---|---|
| 렌더 FPS (최근 30초) | 119.7 |
| 프레임 간격 p50 / p95 / p99 / max | 8.3 / 8.9 / 9.5 / 26ms (30초 중 긴 프레임 2개) |
| CPU 루프 시간 평균 / p95 / max | 0.87 / 1.3 / 4.9ms |
| scene.render CPU (1초 표본 60개) | 0.69-0.76ms |
| 시뮬레이션 1스텝 비용 평균 | 0.012-0.030ms |
| 드로우콜 / 삼각형 | 9-13 / 17,480-19,456 |
| 힙 (근사) | 48.1MB |
| GPU 프레임 시간 | 측정 불가 (확장 미지원) |

### 4-1. 사용자 화면 관측값 (2026-12-03, 이전 빌드 0.1.0, 미검증, 기록 보존)

| 항목 | 값 | 비고 |
|---|---|---|
| FPS | 119.6 | 07 문서 2절 해석 참조 |
| Frame | 0.66ms | `scene.render()` CPU 시간. 프레임 전체·GPU 시간 아님 |
| Simulation | 30Hz | 목표 주기 표기 |
| Draw Calls / Triangles | 12 / 18,786 | PC 에뮬레이션 값과 일치 |
| Heap | 51MB | 버킷 근사값 |
| Renderer / GPU | WebGL2 / Adreno 830 | 기기 모델명, Android 버전, 브라우저 버전: **Information unavailable** |

### 4-2. 실기기 측정 절차 (사용자 수행)

1. Artifact 링크를 Android 브라우저에서 열고 HUD의 **`검증`** 버튼을 누른다.
2. **1. 자동 테스트 → 실행** (약 12초, 화면을 만지지 않음).
3. 패널을 닫고 M1-M7a 동작을 수행한다 (각 항목 설명은 패널에 표시. 자동 판정되며 HUD 하단에 진행 현황 표시).
4. 패널의 **재진입 테스트**(M7b)를 누른다. 새로고침이 동작하지 않으면 페이지를 닫았다가 다시 연다.
5. **3. 저장**의 Save, Load, Storage test를 각각 누른다.
6. **4. 결과 보고 → 결과 전송**. 실패 시 **JSON 복사** 후 대화창에 붙여넣기.
7. 동작이 이상했던 항목은 **FAIL 표시**를 누르고 대화창에 증상을 적는다.

전송된 보고서(Artifact 데이터베이스 `reports` 컬렉션, 소유자만 읽기)는 이 세션에서 읽어 이 문서 4절을 갱신한다. 2026-12-03 게시 직후 `reports` 컬렉션 조회 결과: 문서 0건. 이후 재조회 결과: 문서 1건 (4절 상단 반영).

## 5. 성능 측정 조건

| 항목 | PC (이번 결과) | Android |
|---|---|---|
| 기기 | 클라우드 컨테이너, Xeon 2.1GHz 4 vCPU, GPU 없음 | `SM-S936N` (Adreno 830), 4-0 참조 |
| 브라우저 | Headless Chromium 158.0.8127.36 | Claude Android 앱 WebView 158.0.8127.46 |
| GPU | SwiftShader (소프트웨어) | 하드웨어 |
| 렌더 해상도 | 480x270 (DPR 1), 에뮬레이션 Pixel 7은 `dpr=0.5` | 기본 DPR 상한 1.5 |
| 빌드 | 프로덕션 `vite build`, `vite preview` 서빙 | Artifact 빌드 (`--mode artifact`) |
| 지표 정의 | [07-metric-definitions.md](07-metric-definitions.md) | 동일 |

## 6. 발견된 문제

04 문서 I15-I19 참조. 요약:

| # | 문제 | 상태 |
|---|---|---|
| I15 | 시뮬레이션 주기에 따라 점프 높이·이동 거리가 달라짐 (semi-implicit Euler) | 해결 |
| I16 | `Report JSON` 다운로드가 Artifact 샌드박스에서 동작하지 않음 | 해결 (db 전송 + JSON 복사로 대체) |
| I17 | 60/30Hz 버튼이 페이지 새로고침 방식 | 해결 (실행 중 전환) |
| I18 | 보완 E2E 첫 실행 4건 FAIL (테스트 설계 오류) | 해결 |
| I19 | C10 기대값 계산 오류 (허용 오차가 오류를 가림) | 해결 |
| I20 | 실기기에서 `TypeError: this.getGPUFrameTimeCounter is not a function` (GPU 타이머 초기화) | STEP 1 빌드 미수정, STEP 2에서 수정 (04 문서) |
| I21 | 실기기 자유 플레이 중 벽 침투 최대 0.12m 기록 (`app.maxPenetration`) | STEP 1 빌드 미수정, STEP 2에서 수정 (04 문서) |

## 7. 미검증 항목

| 항목 | 이유 |
|---|---|
| Android M6 백그라운드, M7a 회전, M7b 재진입 | 실기기 보고서에 판정 기록 없음 (NOT TESTED) |
| Android Chrome 브라우저 단독 실행 | 수신 결과는 Claude 앱 WebView 1건뿐 |
| Android 다른 기기 (중급 이하 GPU) | 1개 기기만 측정 |
| 실제 Artifact 화면(claude.ai)의 검증 패널 동작, `db` 전송 | 제 점검 환경은 WebGL이 꺼져 있어 페이지가 기동 단계에서 멈춤. 로컬에서 `data:` 차단 CSP로만 확인 |
| Artifact 샌드박스 안의 `location.reload()` (M7b 버튼) | 위와 같은 이유. 대체 절차(닫고 다시 열기) 안내 |
| GPU 타이머 쿼리 (Android Chrome) | 측정 기기 WebView는 미지원으로 확인. Chrome 단독은 미확인 |
| 실제 브라우저 탭 전환 (헤드리스는 가상 이벤트) | I9와 동일 |
| 앱 강제 종료 중 저장, 실제 용량 초과 | 3-4 참조 |
| 30분 이상 장시간 실행 | STEP 2 과제 (03 문서 4절) |

## 8. STEP 2 진행 가능 여부

| 판단 항목 | 판정 |
|---|---|
| 60Hz/30Hz 시뮬레이션 구조 | **적합** (PC): 주기 전환에도 물리량 동일, 렌더 FPS와 분리, 누적 폭주·순간이동 없음 |
| 캐릭터·지형 기본 동작 | **적합** (PC): 10개 시나리오 양 주기 PASS |
| Android 조작 | **판단 보류**: 에뮬레이션만 PASS, 실기기 0건 |
| 저장 | **적합** (PC): 13건 PASS. Android IndexedDB는 미검증 |
| Android 성능 | **판단 보류**: 화면 관측값(120fps 부근)은 긍정적이나 독립 검증 아님 |
| **STEP 2 진입** | **조건부 가능**: 검증 패널로 Android 실기기 결과(자동 33 + R01 + 조작 8 + 저장 13)를 받아 FAIL 0을 확인한 뒤 착수 권고 |

### 8-1. 실기기 결과 반영 후 판정 (2026-12-03)

| 판단 항목 | 판정 |
|---|---|
| Android 조작 | **적합** (M1-M5 실기기 PASS). M6/M7a/M7b NOT TESTED |
| 저장 | **적합** (실기기 Save/Load PASS, Storage test 13/13 × 4회) |
| Android 성능 | **적합** (WebView, 119.7fps, 간격 p95 8.9ms, CPU 루프 평균 0.87ms) |
| **STEP 2 진입** | **진행**: FAIL 0, 핵심 조작·저장 정상. NOT TESTED 3건과 I20/I21은 STEP 2 회귀 항목으로 이월 |
