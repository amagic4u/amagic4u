# STEP 2 — 문제 내역 및 Android 미검증 항목

## 1. 문제 및 해결 내역
| # | 문제 | 근거 | 원인 | 조치 | 상태 |
|---|---|---|---|---|---|
| I20 | GPU 타이머 `TypeError: this.getGPUFrameTimeCounter is not a function` (STEP 1 Android 보고) | STEP 1 원본 보고서 | 딥 임포트 시 `abstractEngine.timeQuery` 부수효과 모듈 누락 | `main.ts`에 `@babylonjs/core/Engines/AbstractEngine/abstractEngine.timeQuery` 임포트 | PC 해결 (E2E S02). **Android NOT TESTED** |
| I21 | 자유 이동 중 벽 관통 0.12m (STEP 1 Android 보고) | STEP 1 원본 보고서 | 벽 해소를 스텝 전 y로 수행 → 윗면 아래로 내려오는 스텝에서 1스텝 겹침 | 수직 이동 후 새 y로 `resolveWalls` 재실행 | 해결 (단위 i21: STEP 1 > 0.01m 재현, STEP 2 ≤ 1e-9; E2E S15) |
| I22 | 느린 프레임에서 공격 활성 구간에 이전 포즈 표시 (렌더-판정 불일치 최대 1.02m) | E2E S04 1차 FAIL | 공격 크로스페이드를 프레임 시간으로 진행 → 프레임 간격 ≈90ms면 첫 프레임 가중치 0 | 공격 클립 페이드를 클립 시간 기준(0.05s, 모든 선딜보다 짧음)으로 변경 | 해결 (S04 오차 0.0000m) |
| I23 | 테스트 순간이동 지점이 발판 내부 → 벽 밀어냄이 순간이동으로 집계 | E2E S15 1차 FAIL (최대 2.45m/스텝) | 디버그 `teleport()`는 장애물 검사 없음 (테스트 전용 API) | 테스트 지점을 장애물 밖으로 변경. 게임 플레이 경로 아님 | 해결 (테스트) |
| I24 | Storm 사거리 경계(≈3.5m) 대상은 30/60Hz 간 ±1타 차이 가능 | 단위 교차 주사율 장기 시퀀스 (3.4925 vs 3.5166m) | 누적 위치 차 ≈2cm | 장기 시퀀스 판정을 "위치 5cm 이내, 적중 수 차 ≤ 1"로 명시. 짧은 시퀀스는 완전 일치 유지 | **미해결 (알려진 한계)** |
| I25 | `step2-blade/tests/e2e/run-e2e.cjs`, `run-e2e-supplement.cjs`는 STEP 1 복사본 (Fox, propsLoaded 의존) | 코드 확인 | STEP 2 에서 여우·소품 제거 | STEP 2 대상 실행 안 함. 대체: `run-e2e-step2.cjs`. STEP 1 원본은 `step1-tech-spike`에서 그대로 유효 | 기록 (삭제하지 않음) |
| I26 | 번들 크기: 일반 2.72MB (gzip 691KB), artifact `app.js` 4.24MB | 빌드 출력 | Babylon 셰이더 포함 단일 번들 | 조치 없음 (STEP 3 최적화 후보) | 기록 |

## 2. 실제 Android 미검증 (NOT TESTED)
STEP 2 빌드는 **실기기에서 실행하지 않았다**. 아래는 모두 **NOT TESTED** (에뮬레이션 PASS는 대체 불가).

| ID | 항목 | 확인 방법 (Android 앱 → 검증 패널) |
|---|---|---|
| B1 | 터치 4연타 콤보 | [공격] 4회 |
| B2 | 터치 강공격 (누르고 떼기) | [강공격] 0.4s 이상 홀드 |
| B3 | 터치 Storm Breaker | [STORM] |
| B4 | 이동 중 터치 대시 | 조이스틱 + [대시] |
| B5 | 이동 중 공격 (멀티터치) | 조이스틱 유지 + [공격] |
| A1 | 패널 자동 51개 (CBT 18 포함) Android JS 엔진 결과 | [실행] |
| A2 | I20 GPU 타이머 Adreno에서 오류 없음 | 보고서 `gpuTimer` |
| A3 | BLADE 렌더 성능 (FPS, 프레임 간격, draw calls) | 보고서 samples |
| A4 | 버튼·HUD 비중첩 (실제 화면, 노치/제스처 바) | 육안 + 스크린샷 |
| A5 | 효과음 재생 (WebAudio 잠금 해제) | 첫 터치 후 타격음 |
| M6, M7a, M7b | STEP 1에서 이월된 백그라운드 복귀·회전·재진입 | 패널 2. 항목 |

## 3. Android 검증 요청 절차
1. Android에서 STEP 2 artifact 링크 열기
2. [검증] → [실행] (약 13초, 화면 터치 금지)
3. 패널 "2-B. BLADE 터치 전투" B1-B5 직접 수행 (자동 판정)
4. M6/M7a/M7b 수행
5. [결과 전송] → artifact db `reports` 컬렉션 (실패 시 [JSON 복사])
