# 01. 기존 프로젝트 조사 (AUD)

> 모든 조사는 읽기 전용이다. 조사 방법: 저장소 파일 목록과 문서, 코드, 설정 읽기와 검색 (`ls`, `grep`, `git status`). **게임 실행, 빌드, 테스트 실행은 하지 않았다.** 과거 시험 결과는 "인용"으로만 표기하며 이번 조사에서 재검증하지 않았다.

## 1. 저장소 상태 (CONFIRMED)

| 항목 | 값 |
|---|---|
| 위치 | `/home/user/amagic4u` (원격 `amagic4u/amagic4u`) |
| 브랜치 / HEAD | `ccr-cc6e90cc-t9a9zd` / `2ae4d63` (`docs(g1): record W9.5 measurement baseline and evidence`) |
| 작업 트리 | 조사 시작 시 변경 0건. 이 문서 묶음 15개를 `living-core-web/docs/v0.4.0/`에 추가 (미커밋) |
| 커밋 수 | 22 |
| 브랜치 | 로컬과 원격 각 1개 |

## 2. 조사한 자료와 사용 불가 자료

### 2-1. 조사한 자료

| 영역 | 위치 | 크기와 내용 요약 |
|---|---|---|
| G0 설계 | `docs/g0/` 18개 | 세계관, 진행, 지역, 캐릭터, 조작, 아이템, 스킬, 적, 정화, 장기 성장, UI, 아트, 기술, 결정, 제작, Android 비교, 스토리 보완 |
| G1 규격 | `docs/g1/` 00-24 (25개) + `evidence/w95/` 66개 | 데이터 규격, 입력 상태 기계 (14), 카메라 (15), 시험 (20), 충돌 (21), W9 (22), W9.5 (23), rev8 보고 (24) |
| STEP 0 | `docs/step0/` 8개 | 조사, 아키텍처, 호환성, 성능, 위험 |
| STEP 1 | `docs/step1/` 8개, `step1-tech-spike/` | 기술 검증 |
| STEP 2, 2.5, 2.6 | `docs/step2*`, `step2-blade/` | BLADE 수직 슬라이스, Android 실기기 보고, 최종 후보 모델 |
| 구현 | `step2-blade/src` | 아래 3항 |
| 시험 | `step2-blade/tests` | 단위 15개 파일, E2E 스크립트 5개, 실기기 보고 JSON 1건 |
| 에셋 | `step2-blade/public/assets/models` | GLB 3개 + 출처 문서 |
| 개발 환경 | `step2-blade/package.json`, README | Babylon.js 9.38.1, Vite 8.4.1, TypeScript 7.0.2, Vitest 5.1.2 |
| 전체 조사 | `docs/full-game-step1-survey.md` | STEP 1 조사 (원본 설정 자료 없음 명시) |

### 2-2. UNAVAILABLE (조사할 수 없어서 내용을 재구성하지 않음)

| ID | 자료 | 영향받는 요구 | 결과 |
|---|---|---|---|
| UNV-1 | **LIVING CORE v0.3.2 기준 문서** (지시서의 기준선). 저장소 전체에서 이름과 내용으로 검색해 찾지 못함 | 지역 이름 4개, 보스 5종, 복원 5단계, 수수께끼 8개, "순환은 소비이고 소비는 상처다" 주제문의 원 출처와 승인 상태 | **"보존하라"고 한 항목의 원문 대조를 할 수 없다.** 일치 여부를 추정하지 않고 CONFLICT 또는 OPEN으로 기록 (14번 B-1) |
| UNV-2 | CONTROL DESIGN v3.0 FINAL, v3.0.1 감사 원문 | 입력 타이밍 범위 (250-350 ms 등), 상태 기계 | G0/G1이 인용한 값만 사용. 원문과 대조하지 않았다 |
| UNV-3 | G0 승인 기록 (사용자 승인 대화 원문) | G0 항목의 APPROVED 여부 | G0 문서에는 "승인 대기", "제안", "확정" 표기만 있다. 문서 안의 "확정" 표기와 G1 색인의 "확정 사항"만 APPROVED로 취급 |
| UNV-4 | Unity와 Godot 4 비교 벤치마크, 개념 증명 시험 결과 | 엔진 선택 | 저장소에 없음. 엔진 비교는 일반 지식에 의한 INFERRED만 (12번) |
| UNV-5 | Android 중급형 기기 실기기 결과 (N3), STEP 2.6 빌드 실기기 결과 | 성능, 입력 | 없음 (NOT RUN) |
| UNV-6 | 제작 주체, 예산, 일정 (U9) | 아트, 음향 확보 | 미결정 |
| UNV-7 | 이번 작업에서 실행한 빌드와 시험 | 모든 구현 상태 | 실행하지 않았으므로 구현 상태는 "문서 증거에 의한 CONFIRMED 또는 INFERRED"이며 VERIFIED를 새로 부여하지 않음 |

## 3. 구현 조사 결과 (CONFIRMED, 코드 읽기)

| 영역 | 파일 | 확인한 사실 |
|---|---|---|
| 카메라 | `src/render/scene.ts` 71-72, 161-222 | `ArcRotateCamera`, alpha -3π/4, beta 0.95, radius 16, fov 0.8. `followTarget`이 매 프레임 `setTarget` 호출 (원인은 `docs/g1/22`와 Babylon 9.38.1 소스 `arcRotateCamera.pure.js` 1315-1347에서 확인한 대로 위치 유지 + 각 재계산) |
| 입력 기준 | `scene.ts` 185-187, `main.ts` 154-180 | `cameraForwardXZ`는 상수에서 한 번 계산. 월드 이동 = `right*moveX + fwd*moveY`. 카메라 라이브 상태를 읽지 않음 |
| 이동 | `src/core/character.ts` | walkSpeed 6, jumpSpeed 9, turnRate 14 (STEP 2 값, TEMPORARY). 이동 방향으로 yaw 회전 |
| 전투 | `src/game/combat.ts` 873줄, `moves.ts` 170줄 | L1-L4 연타, HEAVY, STORM (쿨다운 8 s), DASH (지속 0.2 s, 속도 16, 쿨다운과 무적 별도 상수), 공중 대시 1회 (`airDashUsed`, 착지 초기화), 점프 1회 |
| 대상 | `combat.ts` 44, 206-218 | `kind: "dummy" | "drone"` 두 종류. **AI와 적 원형 없음 (더미)** |
| 월드 | `src/core/world.ts` | `WORLD_HALF_SIZE = 40`, 장애물 4개 (벽 2, 기둥 2). 시험용 단일 지형 |
| 입력 장치 | `src/input/devices.ts` 307줄 | 가상 스틱, 버튼, 키보드 (STEP 2 매핑) |
| 저장 | `src/save/saveStore.ts` 320줄 | IndexedDB, DB `livingcore-web-step2-blade`, 스키마 버전 2, 슬롯/메타/격리 스토어, 마이그레이션 검사 |
| 렌더, 연출 | `src/render/*` | 장면, BLADE 모델 적용, 전투 효과, 가림 판정 (`occlusion.ts`), 연출 (표정, 수납, Victory/Defeat) |
| 음향 | `src/audio/sfx.ts` | 합성음 (파일 에셋 없음) |
| 에셋 | `public/assets/models` | `BLADE_blockout_v0.glb` (TEMPORARY_BLOCKOUT), `BLADE_final_v1.glb`와 `_lod1` (FINAL_CANDIDATE, **승인된 최종 아트 아님**) |

- CANNON, ORACLE, 적 AI, 보스, 지역, 퀘스트, 정화, 원정, 장비, 스킬 트리, 거점, 대화, 스토리: **코드 없음** (파일 목록과 검색으로 확인, G0 04, 08도 같은 서술).

## 4. 시험 증거 (인용, 이번 조사에서 재실행하지 않음)

| 증거 | 출처 | 요약 | 상태 |
|---|---|---|---|
| 단위 시험 157/157 PASS | `docs/step2.6/04` | STEP 2.6 시점. 이번에 재실행하지 않음 | 인용 (NOT RUN in this audit) |
| E2E 89항목 중 FAIL 0 (PASS 75, PASS emulated 10, INFO 4) | 같은 문서 | PC 헤드리스 + SwiftShader. `emulated` 항목은 실기기가 아님 | 인용 |
| Android 실기기 1건 | `step2.5/02`, `tests/device-results/*.json` | 빌드 `step2-blade-0.3.0`. M1-M7b, B1-B5, 저장 13/13 PASS. 30초 119 fps. 자동 시험 묶음, HUD 겹침, 10분 이상, 30 Hz 모드는 NOT TESTED. 기기 상용명은 `Information unavailable (정확한 명칭을 확인할 수 없음)` (모델 코드 `SM-S936N`) | 인용, STEP 2.6 빌드는 실기기 NOT TESTED |
| W9 화면 방향 검증 | `docs/g1/22` | **전체 FAIL**: 항목 6, 7 FAIL, 9 FAIL (STEP 2 결합형 조준), 8 정지 상태 한정 PASS, 1-5 방향 일치 한정 PASS. 환경 A (헤드리스 PC) | 인용, FAIL |
| W9.5 측정 기준 | `docs/g1/23`, `evidence/w95/` | 고정 카메라 반복 편차 0, 투영 계산 일치, 각도 기대값 정정 (±31.86 / ±148.14, 조건부). **W9의 FAIL을 해소하지 않음** | 인용, 별도 기록 |
| 신규 카메라 구현 | (없음) | **구현된 적 없음.** F-29는 OPEN. 카메라가 고쳐졌다는 증거 없음 | NOT IMPLEMENTED |

- **W9와 W9.5는 별도 증거 기록이다.** 측정 기준이 정정되었다는 사실은 W9 실패한 동작이 해결되었다는 뜻이 아니다. PC와 웹 결과는 Android 호환성의 증거가 아니다.

## 5. 승인 상태 정리 (설계 근거의 신뢰도)

| 대상 | 문서 표기 | v0.4.0에서의 취급 |
|---|---|---|
| G0 확정 항목 (캐릭터 3, 주요 지역 4, 조작 모드 3, 기본 수동, D1-D11) | "확정" | APPROVED |
| G0 "제안", "가칭", "승인 대기" 항목 (지역 이름, 보스 이름, 정화 단계 수, 적 개수 등) | G0 00에 "모든 고유 명칭은 가칭 (U13)" | **PROPOSED** (G0이라고 해서 APPROVED가 아님) |
| G1 색인 1항의 확정 사항 (U3, a-1, U4, U11, U9, F-1, F-2, F-23, F-24, F-27 잠정, N3, 틱, G1.5 빌드) | "확정" 또는 "승인" | APPROVED |
| G1 문서의 나머지 규격 | "G1 규격 초안. 사용자 최종 검토 후 진행" | PROPOSED (수치는 대부분 null) |
| 지시서 (이 작업)에서 "보존하라"고 한 항목 | 지시서 | **최신 명시 지시이므로 우선하나 원문 UNAVAILABLE**, G0/G1과 다른 부분은 CONFLICT |

## 6. 요구별 조사 목록

열: ID / 출처 / 원 결정 / 실제 구현 / 시험 증거 / 설계 상태 (D) / 구현 상태 (I) / 격차 / 권고 / 의존

| ID | 출처 | 원 결정 | 실제 구현 | 시험 증거 | D | I | 격차 | 권고 | 의존 |
|---|---|---|---|---|---|---|---|---|---|
| AUD-001 | git | 저장소와 브랜치 | 위 1항 | git 명령 | APPROVED | NOT APPLICABLE | 없음 | 보존 | - |
| AUD-002 | 지시서 | v0.3.2 기준 문서 | 파일 없음 | 검색 | OPEN | NOT APPLICABLE | **원문 없음 (UNV-1)** | 조사 (사용자에게 원본 요청) | 14 B-1 |
| AUD-003 | G0 03 | 지역 4곳 (G0 이름) | 코드 없음 | 없음 | PROPOSED | NOT IMPLEMENTED | 지시서 이름과 다름 (CONFLICT-N1) | 사용자 결정 | AUD-002 |
| AUD-004 | G0 08 | 지역 보스 4 + VEIL | 없음 | 없음 | PROPOSED | NOT IMPLEMENTED | 지시서 보스 5종과 다름 (CONFLICT-N2) | 사용자 결정 | AUD-002 |
| AUD-005 | G0 09 | 정화 0-3 (4단계) | 없음 | 없음 | PROPOSED | NOT IMPLEMENTED | 지시서 5단계와 다름 (CONFLICT-N3) | 대응표 (09번) | AUD-002 |
| AUD-006 | G0 17 | 단계 공개 5단계 | 없음 | 없음 | PROPOSED | NOT IMPLEMENTED | 지시서 수수께끼 8개와 다름 (CONFLICT-N4) | 대응표 (07번) | AUD-002 |
| AUD-007 | G0 17 6항 | 진 엔딩 T1-T6 | 없음 | 없음 | PROPOSED (수치 U12 미정) | NOT IMPLEMENTED | 지시서도 T1-T6 보존을 요구, 일치 | 보존 | - |
| AUD-008 | G1 14, G0 05 | 입력 구성, 상태 기계 | STEP 2: BLADE 입력, 일부 다름 | 단위, E2E 인용 | APPROVED (G1) | PARTIAL | G1 규격은 신규 프로젝트 대상, STEP 2와 충돌 9건 (G0 14) | 보존 후 신규 구현 | AUD-009 |
| AUD-009 | G1 15, 22 | 게임플레이 yaw 고정 (F-23) | **STEP 2 불만족** (alpha 변화) | W9 FAIL | APPROVED | FAIL | 신규 카메라 필요 (F-29) | 완성 후 W9 재검증 | AUD-010 |
| AUD-010 | G1 23 | 측정 기준 C1-C8 | 측정 하네스 있음 (스크립트 보존) | W9.5 (환경 A) | PROPOSED (허용 오차 미정) | NOT RUN (신규 구현 대상) | 허용 오차 null | 사용자 승인 후 | AUD-009 |
| AUD-011 | G1 U11, `moves.ts` | 점프 1회, 공중 대시 1회, 이단 점프 없음 | 구현됨 (`airDashUsed`) | 단위 인용 | APPROVED | IMPLEMENTED (STEP 2 한정) | 신규 프로젝트에서 재구현 | 보존 | - |
| AUD-012 | G1 14 | 통합 ACTION, 3타 분기 (a-1), 취소 규칙 | STEP 2는 취소 시 blur에서 강공격 발동 (충돌) | 인용 | APPROVED | PARTIAL | G0 14 4-5항 충돌 9건 | 신규 규격 따름 | AUD-008 |
| AUD-013 | G0 04 | BLADE 구현 | 수직 슬라이스 | 인용 | APPROVED | PARTIAL | 스킬 트리, 진화, 장비 없음 | 완성 | - |
| AUD-014 | G0 04 | CANNON, ORACLE | 없음 | 없음 | APPROVED | NOT IMPLEMENTED | 전부 | 구현 단계 | - |
| AUD-015 | G0 08 | 적 AI, 원형, 엘리트 | 더미와 드론 (`kind`) | 단위 인용 | PROPOSED | NOT IMPLEMENTED | AI 없음 | 구현 단계 | - |
| AUD-016 | G0 02, G1 10 | 원정(런) 구조, 실패 규칙 | 없음 | 없음 | APPROVED (D5) / U1, U2 OPEN | NOT IMPLEMENTED | r, 장비 처리 미정 | 11번 | - |
| AUD-017 | G1 11 | 저장 7영역, 원자성, 백업 | STEP 2 `saveStore.ts` (슬롯, 메타, 격리) | 저장 13/13 인용 | PROPOSED | PARTIAL | 영역 분리, 저널, 복구 시험 NOT TESTED (S1-S15) | 신규 구현 | - |
| AUD-018 | G0 06, 07 | 장비, 스킬 트리, 모듈, 공명 조각 | 없음 | 없음 | PROPOSED | NOT IMPLEMENTED | 전부 | 08번 | - |
| AUD-019 | G0 12, 15, G1 12-13 | 에셋 상태 3단계, FINAL 게이트 5개 | BLADE FINAL_CANDIDATE 1개, 블록아웃 | 계약 시험 인용 | APPROVED (U9) | PARTIAL | FINAL 에셋 0개 | 12번 | - |
| AUD-020 | G1 17, `sfx.ts` | 음향 | 합성음만 | 없음 | PROPOSED | PARTIAL (임시) | BGM, 보이스, 환경음 없음 | 12번 10항 | - |
| AUD-021 | G1 18, 19 | 성능, 메모리, 오프라인 배포 | 한 기기 30초 기록 | 인용 | PROPOSED | NOT RUN | 중급형 기기 없음 | 12번 | UNV-5 |
| AUD-022 | G1 16 | UI, HUD, 접근성 | STEP 2 디버그 HUD와 버튼 | E2E 인용 | PROPOSED | PARTIAL | 제품 UI 없음 | 10번 | - |
| AUD-023 | G1 13 | 지역 8-9항 데이터 규격 | 지형 1개 | 없음 | PROPOSED | NOT IMPLEMENTED | 지역 콘텐츠 0 | 05번 | - |
| AUD-024 | G0 14 | 엔진 선택 | Babylon.js로 개발 중, 최종 미정 | 없음 | OPEN | NOT APPLICABLE | 근거 없음 (UNV-4) | 12번 개념 증명 | - |
| AUD-025 | G0 16 | Android 배포 (PWA, TWA, Capacitor 비교) | 구현 없음 | 실험 NOT RUN | OPEN (U7) | NOT RUN | 미결정 | 12번 | - |

## 7. 알려진 결함과 한계 (인용)

- W9 FAIL, F-29 OPEN (카메라 yaw 변화).
- 입력 3타 분기, 취소 시 강공격 발동 등 STEP 2와 G1 충돌 9건 (G0 14 4항, G1 21).
- 헤드리스 약 9 FPS 환경이라 프레임 단위 판정에 한계 (`step2.6/04`).
- 저장 시험 S1-S15는 NOT TESTED (G1 20).
- 최종 아트 승인 0건. 모든 가칭은 상표 유사성 검토 미수행.

## 8. 조사 결론

1. 코드는 **BLADE 하나의 이동, 전투, 모델, 저장 슬라이스**다. 게임의 나머지 (지역, 적, 보스, 성장, 원정, 거점, 스토리, 복원)는 **설계 문서만** 있고 구현은 없다.
2. 지시서와 저장소 문서 사이에 **이름과 개수의 충돌 4건 (N1-N4)**이 있고 원문 기준선이 없다. 설계는 계속하되 충돌은 해소하지 않고 보존했다.
3. 카메라 문제는 코드와 라이브러리 소스로 원인이 확인되었으나 (위치 유지 + 각 재계산) **해결 구현과 재검증은 없다.**
4. Android 증거는 구 빌드 한 기기 한 번 뿐이며 이번 설계가 요구하는 성능과 호환성을 뒷받침하지 못한다.
