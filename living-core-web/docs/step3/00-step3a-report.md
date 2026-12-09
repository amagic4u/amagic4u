# STEP 3-A 보고: 카메라 yaw 고정, 월드 기준 입력, aim 분리

## 1. 작업 공간
- 기준 HEAD `f9ea32118db8f8f8b3ac5bf938e89f95b1c8717c`, 브랜치 `ccr-51b144dd-83oie7`.
- `living-core-web/step3-core` = `step2-blade`의 `git archive HEAD` 복사본 + 아래 변경. 빌드 ID `step3.0-core-a`, package name `living-core-web-step3-core`.
- step1/step2 파일 해시 (`git ls-files` 전체의 sha256sum 합산): 작업 전 `122d17bc474c797922a795f253bcbe4344c35e0cdd28f94e6e9d2306fe7dbf4b`, 작업 후 동일.

## 2. 변경 (step2-blade 대비 src: 4개 파일, +21/-9)
| 파일 | 내용 |
|---|---|
| `src/render/scene.ts` | `camera.setTarget(..., false, true, true)` (cloneAlphaBetaRadius=true) 및 매 프레임 `alpha=CAMERA_ALPHA`, `beta=CAMERA_BETA` 재지정 |
| `src/core/input.ts` | 순수 함수 `moveToWorld(fwd, moveX, moveY)` 추가 |
| `src/main.ts` | 입력 변환을 `moveToWorld` 호출로 교체, 미사용 `right` 제거, BUILD_ID 변경 |
| `src/game/combat.ts` | `aimFacing` export + 주석 (우선순위는 STEP 2 원본과 동일, 보완 지시로 복원) |
- 원인 확인: Babylon 9.38.1 소스(`arcRotateCamera.pure.js` L1315-1342)에서 `setTarget`은 `cloneAlphaBetaRadius`가 false(기본)이면 `rebuildAnglesAndRadius()`를 호출한다. 이전 [추정]이 라이브러리 소스로 확인됨.
- 보간 k, 점프 프레이밍, shake, 적 중심 프레이밍은 무변경.

## 3. aim 규칙 (보완 지시로 확정, STEP 2 계약 유지)
1) 스틱 크기 > 0.2이면 스틱 방향, 2) 아니면 `SOFT_LOCK_RANGE`(4) 안 최근접 대상 방향, 3) 둘 다 없으면 현재 facing 유지. 이동 벡터와 aim은 별개 값이며 `ch.yaw`만 변경. 대시는 기존 규칙. 1차 구현(대상 우선)은 기존 시험 2건과 충돌하여 철회됨 (커밋 `8ad338c`에 포함, 보완 커밋에서 복원).

## 4. 시험
- 기존 단위 157개: **157/157 PASS** (`combat.test.ts` 28/28 포함, 무수정).
- 신규 36개 PASS: `camera-yaw` 8, `input-basis` 4, `aim-separation` 24 (직접 우선순위 6 + 30/60Hz 각 9). 1차 `aim-separation`의 대상 우선 가정 케이스는 신규 파일 내에서 지시표 기준으로 교체.
- 전체 193/193 PASS, typecheck PASS, build PASS (컨테이너, vitest).
- 카메라 시험은 수정 전 코드로 되돌리면 6개 FAIL (alpha 최대 변화 약 1.38 rad).

## 5. E2E (headless Chromium, SwiftShader, Pixel 7 에뮬레이션; 회차별 기록, 합산하지 않음)
| 회차 | step3-core | 대조군: STEP 2 원본(`git archive f9ea321` 복사본, 별도 폴더) |
|---|---|---|
| 1 | PASS 75, FAIL 0 | PASS, FAIL 0 |
| 2 | **FAIL 2 (A.B1, A.R1)** | PASS |
| 3 | PASS | PASS |
| 4 | **FAIL 2 (A.B1, A.R1)** | **FAIL 2 (A.B1, A.R1)** |
| 5 | PASS | PASS |
| 6 | PASS | PASS |
- 이번 보완 후 step3-core: 6회 중 2회 FAIL. 1차 구현 때 3회 중 1회 FAIL까지 포함하면 9회 중 3회. STEP 2 원본 대조군도 6회 중 1회 FAIL (동일 증상).
- 실패 양상: swings는 L1>L2>L3>L4 도달, 판정 `B1`이 NOT TESTED. A.R1은 A.B1 실패에 종속 (B 배열 첫 항목 NOT TESTED).
- 원인 [추정]: `bladeManual.ts`의 B1은 combo4 이벤트 시각 기준 벽시계 3초 안 터치 4회 입력 필요. 소프트웨어 렌더 저FPS에서 타이밍 의존. STEP 2 원본에서도 재현되므로 STEP 3-A 변경이 만든 회귀는 아님. 단 step3 발생률이 높아 보이나 표본(6회)이 작아 차이는 통계적으로 확정 불가.
- A.B1/A.R1 별도 시나리오 단독 재실행은 하지 않음 (E2E 스크립트가 분리 실행 옵션을 제공하지 않음, 대체 스크립트 작성 금지 지시). 위 반복 실행이 재현성 증거.

## 6. W9, 항목 9, W9.5 (headless PC, SwiftShader, 원본 스크립트 무수정, 출력은 scratchpad)
- `w9.cjs` 16개 시나리오: alpha는 모든 cam0, cam1에서 -2.356194 (설계값), beta 0.95. 화면 투영 이동 up (3.8, -59.4), down (-4.1, 65.5), left (-68, 7.7), right (69.5, -7.8).
- W9 항목 9 (`w9f.cjs`): yawBefore 0, yawAtAttack -0.7853981633974484, 목표 HP 120 -> 120 (미적중). **원래 FAIL 측정값과 동일.** 스틱 우선 계약을 복원했으므로 예상된 결과이며 G1 W11 요건(조준 분리)과의 충돌은 해소되지 않음. 판정을 바꾸지 않음. 별도 조준 입력 없이 W11을 만족시키는 규칙은 지휘 측 결정 필요.
- W9.5 C1/C3: `e3.cjs`는 카메라 고정 주입(`freeze:'design'`)이라 현행 동작 증거가 아니므로 자연 카메라용 `e3n.cjs` (960x540, 방향별 3회, 새 페이지) 사용.

| 방향 | screenSteady 평균 (deg) | alphaStart | alphaEnd | STEP 2 보존값 (alphaStart -> alphaEnd 평균) |
|---|---|---|---|---|
| up | 82.894 | -2.356 | -2.356 | 93.76 (-2.488 -> -2.472) |
| down | -97.288 | -2.356 | -2.356 | -84.25 (-2.488 -> -2.532) |
| left | -180 | -2.356 | -2.356 | -165.334 (-2.488 -> -2.336) |
| right | 0 | -2.356 | -2.356 | 7.699 (-2.488 -> -2.64) |
- C3(yaw 불변): 4방향 x 3회 전부 alpha 변화 0 (범위 0). C1(방향 일치): up은 +90 쪽, down -90 쪽, right 0, left ±180 로 사분면 일치. 수치 허용 오차는 G1 미정이라 판정 기준을 추가하지 않고 값만 기록.
- 대각선(e3.cjs 키보드/터치)과 터치(e3t) 사이클은 실행하지 않음.

## 7. 미해결
1. W9 항목 9 FAIL 유지 (위 6항, 결정 필요).
2. E2E A.B1/A.R1 간헐 FAIL (원본에도 존재, 5항).
3. Android 실기기: **NOT TESTED**. 기존 STEP 2 결과(Adreno 830)와 별개.
4. 실제 GPU 미검증.

## 8. 무결성
- step1/step2 해시 합산: 작업 전후 `122d17bc474c797922a795f253bcbe4344c35e0cdd28f94e6e9d2306fe7dbf4b` 동일.
- `tests/e2e/results/`(15MB 이상)는 Git 추적에서 제외, 삭제하지 않음.
