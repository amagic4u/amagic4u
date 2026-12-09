# STEP 3-A 보고: 카메라 yaw 고정, 월드 기준 입력, aim 분리

## 1. 작업 공간
- 기준 HEAD `f9ea32118db8f8f8b3ac5bf938e89f95b1c8717c`, 브랜치 `ccr-51b144dd-83oie7`.
- `living-core-web/step3-core` = `step2-blade`의 `git archive HEAD` 복사본 + 아래 변경. 빌드 ID `step3.0-core-a`, package name `living-core-web-step3-core`.
- step1/step2 파일 해시 (`git ls-files` 전체의 sha256sum 합산): 작업 전 `122d17bc474c797922a795f253bcbe4344c35e0cdd28f94e6e9d2306fe7dbf4b`, 작업 후 동일.

## 2. 변경 (step2-blade 대비 src: 4개 파일, +25/-13)
| 파일 | 내용 |
|---|---|
| `src/render/scene.ts` | `camera.setTarget(..., false, true, true)` (cloneAlphaBetaRadius=true) 및 매 프레임 `alpha=CAMERA_ALPHA`, `beta=CAMERA_BETA` 재지정 |
| `src/core/input.ts` | 순수 함수 `moveToWorld(fwd, moveX, moveY)` 추가 |
| `src/main.ts` | 입력 변환을 `moveToWorld` 호출로 교체, 미사용 `right` 제거, BUILD_ID 변경 |
| `src/game/combat.ts` | `aimFacing` 우선순위 변경 및 export |
- 원인 확인: Babylon 9.38.1 소스(`arcRotateCamera.pure.js` L1315-1342)에서 `setTarget`은 `cloneAlphaBetaRadius`가 false(기본)이면 `rebuildAnglesAndRadius()`를 호출한다. 이전 [추정]이 라이브러리 소스로 확인됨.
- 보간 k, 점프 프레이밍, shake, 적 중심 프레이밍은 무변경.

## 3. aim 분리 규칙 (구현)
공격 시작(약공격, 강공격 해제, Storm Breaker) 시: 1) `SOFT_LOCK_RANGE`(4, 기존값) 안의 최근접 대상 방향, 2) 대상 없음 + 스틱 입력 > 0.2이면 스틱 방향, 3) 둘 다 없으면 현재 facing 유지. `ch.yaw`만 변경하며 이동 벡터와 위치는 변경하지 않음. 대시는 기존대로 이동 방향.

## 4. 신규 시험 (+26개)
`tests/unit/camera-yaw.test.ts` (8), `input-basis.test.ts` (4), `aim-separation.test.ts` (7 x 2 Hz = 14).
- 카메라 시험은 수정 전 코드로 되돌려 실행했을 때 6개 FAIL (최대 alpha 변화 약 1.38 rad)하고 수정 후 8/8 PASS (alpha, beta 변화 정확히 0)함을 확인.
- 허용 오차는 만들지 않고 초기값 불변(`toBe(0)`)으로 판정.

## 5. 검증 결과 (환경 구분)
| 항목 | 결과 | 환경 |
|---|---|---|
| typecheck, build | PASS | 컨테이너 |
| 기존 단위 시험 | 157개 중 **155 PASS, 2 FAIL** | 컨테이너, vitest |
| 신규 단위 시험 | 26 PASS | 컨테이너 |
| 전체 | 183개 중 181 PASS, 2 FAIL | |
| E2E (`run-e2e-step2_6.cjs --model=final`) | 3회 실행: 1회차 FAIL 2건 (A.B1 터치 4연타 판정, 의존 항목 A.R1), 2회차와 3회차 FAIL 0 (PASS 75, PASS emulated 10) | headless Chromium, SwiftShader, Pixel 7 에뮬레이션 |
| W9 `w9.cjs` (원본 스크립트 무수정) | 16개 시나리오 전부 cam0, cam1 alpha = -2.356194490192345, beta 0.95 (이동 전후 동일). 화면 투영 이동: up dx 3.8 dy -59.4, down dx -4.1 dy 65.5, left dx -68 dy 7.7, right dx 69.5 dy -7.8 | headless PC, SwiftShader |
| W9 항목 9 브라우저 재측정 | **NOT RUN** (해당 시나리오 스크립트를 식별하지 못함. `w9f.cjs`는 월드 덤프 출력). 단위 시험으로 동일 조건(대상 반대 방향 이동 중 공격 적중) 확인 | |
| W9.5 C1/C3 측정 하네스 | **NOT RUN** | |
| Android STEP 3-A | **NOT TESTED**. 기존 Android 결과(STEP 2 빌드, Adreno 830)와 별개 | |

## 6. 미해결 문제 (중요)
1. **기존 시험 2건 FAIL (`combat.test.ts` "target behind the player: front slash misses, spin (L4) hits", 30Hz와 60Hz).** 이 시험은 STEP 2 규격 "스틱 방향이 소프트락을 덮어쓴다"를 명시적으로 검증한다 (대상이 뒤에 있고 스틱을 앞으로 누른 채 공격하면 L1이 빗나감). 이번 지시(이동 중 공격이 대상 방향을 향함, 이동과 대상이 반대인 경우 포함)는 이 규격과 정면 충돌한다. 시험은 삭제하거나 기대값을 바꾸지 않았다. **지휘 측 결정 필요**: (a) 새 규칙 채택 + 해당 시험을 새 규격으로 개정 승인, (b) 대상이 스틱 반대편 일정 각도 밖이면 스틱 우선 같은 절충 규칙 정의 (각도 수치는 G1 미정, 임의 설정하지 않음).
2. E2E A.B1 1회 FAIL: 판정 기준은 3초 안 터치 공격 4회 입력(`bladeManual.ts`)이며 swings는 L1>L2>L3>L4 도달. aim과 무관한 타이밍 문제로 [추정]되며 재실행 2회 PASS. 근거 없는 단정은 하지 않으며 동일 조건 재현 횟수가 부족함.
3. 카메라 alpha/beta는 매 프레임 상수로 덮어쓰므로 이후 카메라 연출(컷신 등)이 필요하면 별도 설계 필요.
4. 실제 GPU, Android 실기기에서의 체감은 미확인.

## 7. 다음 단계 권고
- 6-1 결정 후 해당 시험 개정 또는 규칙 절충.
- W9 항목 9와 W9.5 C1/C3를 step3-core로 브라우저 재측정 (시나리오 스크립트 지정 필요).
- 그 후 STEP 3-B (일반 적 AI, 스폰) 또는 Android 빌드 경로 중 선택.
