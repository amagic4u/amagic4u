# STEP 3-A 보고: 카메라 yaw 고정, 월드 기준 입력, aim 분리

## 0. Git 기록 (최종 무결성 감사, 실제 `git` 출력 기준)
| 항목 | 값 |
|---|---|
| 브랜치 | `ccr-51b144dd-83oie7` |
| HEAD | `8f8ec09ae23571e3bf48eaa1831d7e7cbd25158c` (실제 commit 객체) |
| 기준 | `f9ea32118db8f8f8b3ac5bf938e89f95b1c8717c` |
| `8ad338c` | 1차 구현: step3-core 복사본과 카메라, 입력, 대상 우선 aim (83 files, +16436) |
| `813e112` | STEP 2 aim 우선순위 복원, 검증 보고서 (3 files, +137/-70) |
| `8f8ec09` | 최종 aim 정책 (안 A), 레거시 계약 문서, 시험 전환 (7 files, +243/-130) |
| 원격 | 세 커밋 모두 **푸시되지 않음** (원격 브랜치는 `ccr-cc6e90cc-t9a9zd`뿐) |
| 작업 트리 | staged 0, unstaged 0, untracked = `step3-core/tests/e2e/results/` (의도적 미추적, 삭제 안 함) |
| step1+step2 해시 합산 | `122d17bc474c797922a795f253bcbe4344c35e0cdd28f94e6e9d2306fe7dbf4b` (작업 전후 동일) |
- "로컬 커밋 생성"(위 3건, `git log`로 확인)과 "commit/push 명령 거부"(결과물 추가 커밋과 푸시를 묶은 명령을 권한 분류기가 거부, 이후 푸시는 지시로 금지)는 별개 사건이다. 거부된 명령은 실행되지 않았고, 위 커밋들은 그 이전 또는 이후 별도 명령으로 정상 생성되었다.
- 이 감사 이후 소스와 시험 파일은 `8f8ec09`와 동일하다 (`git diff HEAD` 비어 있음).

## 0-1. 최종 aim 정책 (승인된 안 A)
| # | 정책 |
|---|---|
| 1 | 이동 입력은 `aimDir`(`Player.aimYaw`)을 변경하지 않는다 |
| 2 | 공격 시작 시 유효 타깃(생존, 표면 거리 < `SOFT_LOCK_RANGE`=4, 최근접)이 있으면 타깃 방향을 사용한다 |
| 3 | 유효 타깃이 없으면 현재 facing(`ch.yaw`)을 사용한다 |
| 4 | 공격 시작 후 해당 공격의 방향은 고정된다 (`lockFacing`) |
| 5 | 대시는 기존 이동 방향 규칙을 유지하고 `aimYaw`를 변경하지 않는다 |
| 6 | 별도 조준 버튼은 없다 |
이하 1-8항에는 이력 보존을 위해 이전 단계 서술을 남겼으며, aim 관련 서술은 9항이 대체한다.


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

## 3. aim 규칙 (보완 지시로 확정, STEP 2 계약 유지) [대체됨: 9항, 이력 보존]
1) 스틱 크기 > 0.2이면 스틱 방향, 2) 아니면 `SOFT_LOCK_RANGE`(4) 안 최근접 대상 방향, 3) 둘 다 없으면 현재 facing 유지. 이동 벡터와 aim은 별개 값이며 `ch.yaw`만 변경. 대시는 기존 규칙. 1차 구현(대상 우선)은 기존 시험 2건과 충돌하여 철회됨 (커밋 `8ad338c`에 포함, 보완 커밋에서 복원).

## 4. 시험 [대체됨: 9-3항, 이력 보존]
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

## 6. W9, 항목 9, W9.5 [항목 9는 9-5항이 대체] (headless PC, SwiftShader, 원본 스크립트 무수정, 출력은 scratchpad)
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

## 7. 미해결 [항목 1은 9-5항으로 해소됨, 나머지는 9-6항 참조]
1. W9 항목 9 FAIL 유지 (위 6항, 결정 필요).
2. E2E A.B1/A.R1 간헐 FAIL (원본에도 존재, 5항).
3. Android 실기기: **NOT TESTED**. 기존 STEP 2 결과(Adreno 830)와 별개.
4. 실제 GPU 미검증.

## 8. 무결성
- step1/step2 해시 합산: 작업 전후 `122d17bc474c797922a795f253bcbe4344c35e0cdd28f94e6e9d2306fe7dbf4b` 동일.
- `tests/e2e/results/`(15MB 이상)는 Git 추적에서 제외, 삭제하지 않음.

---

# 9. 최종 정책 구현 (안 A, 지휘 측 승인) — 위 3항과 5항 이후의 aim 관련 서술을 대체

## 9-1. 정책 변경
| 구분 | 이전 (복원본, `813e112`) | 최종 |
|---|---|---|
| 스틱 입력 | 공격 aim을 결정 (스틱 > 소프트락 > 유지) | **aim에 영향 없음** |
| 유효 대상 | 스틱이 없을 때만 사용 | 공격 시작 시 최근접 대상 방향 (SOFT_LOCK_RANGE=4 유지) |
| 대상 없음 | 현재 facing 유지 | 현재 facing(`ch.yaw`)을 aim으로 사용 |
| 상태 | `ch.yaw` 하나 | `Player.aimYaw` 추가. `ch.yaw`는 몸 방향(facing), 공격 시작 시 aim으로 합성하고 공격 중 `lockFacing`으로 고정 |
| 대시 | 이동 방향 | 무변경, `aimYaw` 불변 |
- 변경 파일: `src/game/combat.ts` (`aimYaw` 필드, `aimFacing(w)` 교체, `startLight` 인자 정리), `src/main.ts` (저장 로드 시 `aimYaw = yaw` 2곳). 저장 형식은 무변경.
- 참조 일관성 확인 (코드 읽기): 판정 `inHitShape`, 돌진, 넉백 방향은 모두 `ch.yaw`를 읽고, 공격 중 `ch.yaw`는 `lockFacing`으로 변하지 않으므로 aim과 일치. 렌더는 `ch.yaw` 보간 그대로.

## 9-2. 레거시 테스트 전환
- `combat.test.ts`의 "target behind the player: front slash misses, spin (L4) hits" (30Hz, 60Hz 2건)을 STEP 2 레거시 계약으로 분류. 같은 시나리오에서 기대값만 새 정책으로 변경 (뒤쪽 대상, 스틱 전진 + 공격: 적중 1건, L1 miss 없음. 두 번째 부분 L4 회전 베기는 무변경). 이름에 `[STEP 2 legacy scenario, G1 W11 policy]` 표기와 주석 추가.
- 원래 시나리오와 기대값은 `docs/step3/01-legacy-step2-aim-contract.md`에 보존. step2-blade 원본의 시험은 그대로 남아 있음.
- 삭제, skip 없음. 다른 기존 시험 변경 없음.

## 9-3. 시험 결과 (컨테이너, vitest)
| 항목 | 결과 |
|---|---|
| typecheck, build | PASS |
| 전체 | **197/197 PASS** |
| 기존 157개 | 156개 무수정 + 1건(2 Hz 변형)은 위 레거시 전환 |
| 신규 `aim-policy-g1.test.ts` | 28 PASS (직접 6, 30/60Hz 각 11) |
| 유지 | 카메라 8, 입력 4 PASS |
신규 시험 내용: 이동 입력만으로 aimYaw 불변, 스틱 반대편 대상 적중, W9 항목 9 시나리오, 대상 없음 시 facing 사용, 대상 소실 시 fallback, 공격 시작 후 방향 고정(대상이 이동해도 불변), 공격 후 facing/aim 독립, 4연타, Heavy, Storm, 대시 독립성과 대시 후 공격, 초기 aim = 초기 facing, 위치와 속도 불변.

## 9-4. E2E (headless Chromium, SwiftShader, Pixel 7 에뮬레이션, 회차별)
| 회차 | step3-core (최종 정책) | 비고 |
|---|---|---|
| 1 | FAIL 2 (A.B1, A.R1) | |
| 2 | FAIL 2 (A.B1, A.R1) | |
| 3 | FAIL 2 (A.B1, A.R1) | |
| 4 | PASS (75 PASS, 10 PASS emulated) | |
| 5 | FAIL 2 (A.B1, A.R1) | |
| 6 | PASS | |
- 같은 시점에 STEP 2 원본(별도 폴더 빌드)을 3회 실행: PASS, FAIL 2 (A.B1, A.R1), FAIL 3 (S05, A.B1, A.R1). 즉 현재 머신 상태에서는 원본도 같은 시나리오가 자주 실패함.
- step3-core는 이번 6회 중 4회 FAIL로 이전(6회 중 2회)보다 높음. 원본 대조군도 이전 6회 중 1회에서 이번 3회 중 2회로 상승했으므로 환경 영향과 구분되지 않음. **이번 aim 변경이 B1 실패율을 올렸는지는 이 표본으로 확정할 수 없음.** B1 판정은 aim과 무관한 combo4 이벤트 시각과 벽시계 3초 창(`bladeManual.ts`)에 의존. 단독 재검증 수단이 없어(스크립트가 분리 옵션 미제공) 위 반복 실행이 증거의 전부.
- A.B1이 아닌 항목은 step3-core 6회 모두 PASS (PC 키보드 S05 포함).

## 9-5. W9, 항목 9, W11 구조 (headless PC, 원본 스크립트 무수정)
- `w9.cjs` 16개 시나리오: alpha -2.356194 불변, beta 0.95.
- **W9 항목 9 (`w9f.cjs`): yawBefore 0, yawAtAttack 1.9126708836946373, dirToTarget 1.912670883694637, 목표 HP 120 -> 110 (적중), 이동 속도 벡터 (-4.2426, 4.2426) 유지.** 이전 FAIL 값(-0.785, 미적중)과 달리 조준이 대상 방향이고 이동 벡터는 불변. W11 구조(이동과 aim 독립, 서로 덮어쓰지 않음) 관측은 PASS이나, 환경은 headless PC 한정이며 G1 W11의 정식 판정은 별도 시험 계획(22번 7항, 정책 확정 후 구체화)이 필요하므로 **W11 정식 PASS 선언은 하지 않음**.
- W9.5 C3 (`e3n.cjs`, 960x540, 방향별 3회): alpha 변화 0, screenSteady up 82.892, down -97.29, left -180, right 0.

## 9-6. 미검증 및 미해결
1. Android 실기기: **NOT TESTED** (기존 STEP 2 결과와 별개). 터치 조작감 미확인.
2. 대상이 없고 이동 중일 때 공격이 이동 방향이 아니라 직전 facing으로 나가는 조작감 위험은 플레이 시험 전까지 미확인 [가능성].
3. E2E A.B1/A.R1 간헐 FAIL: 원본에도 존재, 이번 변경의 영향은 확정 불가.
4. 대각선과 터치(e3t) 사이클 미실행.
5. G0/G1 원문 문서는 수정하지 않음. `g1/14` L82, `g1/21` F-28, v0.4.0 B-2의 미결정 표기는 이번 승인을 반영하도록 지휘 측이 갱신해야 함.

## 9-7. 최종 무결성 감사 재검증 (소스 = `8f8ec09`)
| 항목 | 결과 | 구분 |
|---|---|---|
| typecheck | PASS | VERIFIED (감사 중 재실행) |
| build | PASS | VERIFIED (감사 중 재실행) |
| 단위 전체 | 197/197 PASS | VERIFIED |
| 기존 15파일 | 157/157 PASS (`combat.test.ts` 28개 포함, 레거시 전환 1건은 9-2) | VERIFIED |
| 신규 3파일 | 40/40 PASS (`camera-yaw` 8, `input-basis` 4, `aim-policy-g1` 28) | VERIFIED |
| 시험 파일 구문 | `combat.test.ts`(225줄), `aim-policy-g1.test.ts`(136줄) 괄호 균형 0, skip/only 없음 | VERIFIED |
| E2E 회차별, W9, 항목 9, C3 | 9-4, 9-5항 값 | REPORTED (이번 감사에서 재실행하지 않음) |
| Android 실기기, 터치 조작감, 대각선/터치(e3t), W11 정식 시험 | - | NOT TESTED |
| E2E A.B1/A.R1 간헐 실패의 원인과 이번 변경의 영향 | 원본에서도 재현, 확정 불가 | BLOCKED |
