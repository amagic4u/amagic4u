# 11. 저장과 원정 정산 (SAVE)

> 이 문서는 논리 저장 도메인, 신뢰성 규칙, 정산 상태 기계의 **권위 정의처** (SAVE-)다. 기존 저장 규격은 **보존**한다: STEP 2 구현 (`step2-blade/src/save/saveStore.ts`, DB `livingcore-web-step2-blade`, 스키마 버전 2)은 **건드리지 않으며**, G1 11번 (신규 프로젝트의 저장 규격 초안)은 PROPOSED이므로 이 문서가 **새 필드를 제안**하는 곳은 모두 "승인 필요"로 표시한다. 지시서 15항이 요구하는 논리 상태 8개는 **제안된 논리 상태이며 승인된 저장 스키마 값이 아니다.**

## 0. 기존 저장 구조 조사 결과 (SAVE-A, CONFIRMED는 코드 또는 문서 읽기)

| ID | 사실 | 출처 | 상태 |
|---|---|---|---|
| SAVE-A1 | STEP 2 저장: IndexedDB, DB `livingcore-web-step2-blade`, 스키마 버전 2, 슬롯/메타/격리 스토어, 마이그레이션 검사 | `saveStore.ts` 읽기 (01번 3항) | CONFIRMED |
| SAVE-A2 | STEP 2 Android 실기기 저장 시험 13/13 PASS (빌드 `step2-blade-0.3.0`, 한 기기) | `step2.5/02` 인용 | 인용 |
| SAVE-A3 | G1 11번 규격: 영역 7개 (`meta`, `profile`, `progress`, `roster`, `inventory`, `run`, `settings`), 봉투 `{ slotId, area, schemaVersion, contentVersion, savedAt, writeSeq, checksum(SHA-256), body }`, 쓰기 전 백업 슬롯 복사, 읽기 검증, 격리(quarantine) 보존, 영역 단위 복구 | G1 11 2-6항 | PROPOSED (G1 초안) |
| SAVE-A4 | 다중 영역 원자성: IndexedDB는 단일 트랜잭션, 파일 백엔드는 write-ahead journal | G1 11 4항 | PROPOSED |
| SAVE-A5 | **새 게임은 새 DB 이름**, STEP 2 데이터는 자동 이관하지 않음 (가져오기 필요 여부 미결정) | G1 11 8항 | PROPOSED, 가져오기 OPEN |
| SAVE-A6 | 원정 상태 (G1 10 5항): PREPARE → RUNNING → (CLEARED | FAILED | ABANDONED) → SETTLING → DONE. SETTLING 중 크래시는 `runId` 키로 멱등 재개 | G1 10 5항 | APPROVED (G1 확정 목록 외 규격이나 G1 색인 기준 "G1 규격 초안"이므로 PROPOSED로 취급) |
| SAVE-A7 | 시험 S1-S15는 **NOT TESTED** (G1 20 4-2항), Android 강제 종료 시험도 NOT TESTED | G1 11 11항 | NOT RUN |
| SAVE-A8 | 정산은 **조작 모드 불문 동일** (F-2). 정산 입력에 입력 출처, 조작 모드 필드를 두지 않는다 | G1 10 3항 | APPROVED (G1 확정) |

> SAVE-A6의 상태명은 G1에서 "확정"으로 표기되지 않았으므로 PROPOSED로 보수적으로 분류한다 (G1 색인은 G1 전체를 "규격 초안, 사용자 최종 검토 후 진행"으로 표기).

## 1. 논리 저장 도메인 14개 (SAVE-D)

지시서 15항의 14개 도메인을 G1의 7개 저장 영역에 **매핑**한다. 새 영역을 만들지 않는다.

| ID | 도메인 | 저장 영역 | 내용 | 갱신 시점 |
|---|---|---|---|---|
| SAVE-D01 | Player | `profile` | 플레이 시간, 칭호, 숙련 합계 | 이벤트 시 |
| SAVE-D02 | Character | `roster` | 해금, 진화 단계, 외형 고정 | 변경 시 |
| SAVE-D03 | Skills | `roster` | 해금 노드, 장착 주스킬, 모듈 2칸, 빌드 프리셋 | 변경 시 |
| SAVE-D04 | Permanent progression | `progress` | 시설 해금, 청사진, 공명 단계 | 완료 시점 |
| SAVE-D05 | Regional state | `progress` | 지역 해금, 구역 조각 상태 | 완료 시점 |
| SAVE-D06 | Restoration | `progress` | `regions[id].purification (0-3)`, 노드 진척. **S5는 파생이므로 저장하지 않음** (REST-T3) | 완료 시점 |
| SAVE-D07 | Story | `progress` | 획득 기록, 코어의 꿈, 수수께끼 진행 | 획득 즉시 |
| SAVE-D08 | Bosses | `progress` | 해방 상태, 합류 단계 (1-3), 기억 재현 기록 | 완료 시점 |
| SAVE-D09 | Collections | `profile` | 도감, 최초 발견, 업적 | 이벤트 시 |
| SAVE-D10 | Settings | `settings` | 키 매핑, 품질, 접근성, 버튼 배치 | 변경 시 (디바운스) |
| SAVE-D11 | Expedition | `run` | `RunState` (runId, seed, rngCursors, zoneIndex, character, shards, tempBuffs, carriedCurrency, kills 등) | 체크포인트 |
| SAVE-D12 | Checkpoint | `run` | `zoneEntry`, `bossPhaseChange` (G1 10 ExpeditionDef) | 체크포인트 |
| SAVE-D13 | Results | `inventory` + `progress` | 정산 결과는 **결과 화면용 파생 요약**으로만 표시하고 저장은 반영된 값 (stored, 기록)에 한다. 별도 영구 결과 이력은 만들지 않음 | 정산 시 |
| SAVE-D14 | Version | `meta` | 포맷 버전, contentVersion, 최근 쓰기 정보 | 매 커밋 |

- **파생값 저장 금지**, ID + 최소 값만 저장한다 (G1 11 2항).
- 인벤토리 재화 `stored`는 `inventory`, 휴대 재화 `carried`는 `run`에 둔다 (G1 10).

## 2. 신뢰성 (SAVE-R)

| ID | 항목 | 규칙 | 근거 |
|---|---|---|---|
| SAVE-R1 | 저장 트리거 | **이벤트 기반**: 구역 입구, 보스 단계 전환, 안전 지점, 정화 노드 완료, 보스 해방, 설정 변경, **백그라운드 진입**, 정산 커밋. 정기 간격 저장 없음. 전투 중 임의 시점 저장 없음 | G1 11 10항, 10 8항 |
| SAVE-R2 | 원자성 | 정산 같은 다중 영역 변경은 반드시 `commit(batch)` 하나로. 성공 전에 결과 화면을 확정하지 않음 | G1 10 3항, 11 4항 |
| SAVE-R3 | 검증 | 직렬화 + SHA-256 체크섬 → 백업 복사 → 쓰기 → 읽기 검증 → `writeSeq` 확정 | G1 11 5항 |
| SAVE-R4 | 손상 처리 | 체크섬 또는 파싱 실패: 백업 시도 → 성공 시 `recovered` 표시 → 실패 시 격리 + 영역 초기화 여부 확인. **사용자 확인 없이 삭제 금지**, 격리 데이터 보존 | G1 11 6항 |
| SAVE-R5 | 영역 단위 복구 | `settings` 손상은 설정만 초기화, `run` 손상은 run만 폐기하고 `stored` 보존, `progress`/`inventory` 손상은 백업 우선 | G1 11 6항 |
| SAVE-R6 | 마이그레이션 | `schemaVersion` N → N+1 순수 함수 체인, 고정 픽스처 시험, 전에 원본 백업, 다운그레이드는 읽기 거부 + 안내 | G1 11 7항 |
| SAVE-R7 | **보상 중복 방지** | 3항 SAVE-I 참조 (멱등성) | 이 문서 |
| SAVE-R8 | 앱 중단 | 5항 SAVE-C 참조 | 이 문서 |
| SAVE-R9 | 실패 피드백 | 저장 실패는 **작은 알림 + 재시도 큐**, 게임 진행은 메모리 상태로 계속. 반복 실패 시 안전 모드 안내 (UI-S17). **보상 유실 금지** | G1 10 7항, 11 5항 |
| SAVE-R10 | 오프라인 | 모든 저장은 **로컬**이다. 서버 시간, 계정 ID, 원격 설정, 서버 서명 기록을 데이터에 넣지 않는다 | G0 06 10항, 10 2항 |
| SAVE-R11 | 시계 | 시스템 시간 역행은 `writeSeq`로 판정, 벽시계는 sim에 사용하지 않음 | G1 11 9항, 10 2항 |
| SAVE-R12 | 저장소 위험 | 쿼터 초과, 퇴거, 읽기 전용, 프라이빗 모드는 명시적 오류 코드와 안내. `navigator.storage.persist()` 사용은 설계이며 **효과 NOT VERIFIED** | G1 11 9항 |

## 3. 정산 상태 기계 (SAVE-M)

### 3-1. 지시서 상태와 G1 상태의 대응 (CONFLICT 아님, 정렬)

지시서가 요구한 8개 논리 상태는 **제안**이며 G1 10번의 원정 상태 (PREPARE, RUNNING, CLEARED, FAILED, ABANDONED, SETTLING, DONE)와 대응시킨다. **저장 스키마 값은 G1의 상태명을 유지**한다 (이름 변경은 마이그레이션 승인 대상).

| 지시서 논리 상태 | G1 저장 상태 | 저장 여부 | 비고 |
|---|---|---|---|
| (시작 전) | PREPARE | `run` 영역 생성 전 또는 직후 | 지시서 목록에 없는 시작 상태 |
| ACTIVE | RUNNING | `run` 영역에 저장 | |
| PAUSED | RUNNING의 **런타임 하위 상태** | **저장하지 않음** | sim 정지. 앱 종료 시 RUNNING 체크포인트로 복구 |
| COMPLETED | CLEARED | 정산 입력으로 전이 | 보스 해방, 구역 목표 완수 |
| DEFEATED | FAILED | 정산 입력으로 전이 | HP 0이고 부활 불가 |
| RETURN_REQUESTED | ABANDONED (안전 지점 귀환 포함) | 정산 입력으로 전이 | 자발적 귀환. 아래 규칙 |
| SETTLING | SETTLING | 정산 중 (`run` 보존) | 크래시 시 재개 |
| SETTLED | DONE | `run` 삭제, 배치 반영 | 결과 화면 |
| RECOVERY_REQUIRED | (로드 시 **파생**) | 저장하지 않음 | 시작 시 `run` 영역에서 RUNNING 또는 SETTLING 발견 시 |

### 3-2. 합법 전이와 저장 시점

| 출발 | 이벤트 | 도착 | 가드 | 저장 시점 | 비고 |
|---|---|---|---|---|---|
| (없음) | 원정 출발 | PREPARE → RUNNING | 요구 조건 충족 | RUNNING 진입 시 `run` 생성 (seed 1회 생성) | |
| ACTIVE | 일시정지 입력, 백그라운드 | PAUSED | - | 백그라운드 진입 시 체크포인트 저장 (G1 10 8항) | PAUSED 중 sim 정지 |
| PAUSED | 재개 | ACTIVE | 눌린 버튼은 모두 해제 상태 (G1 14 4-1) | 없음 | |
| ACTIVE | 구역 입구, 보스 단계 전환 | ACTIVE | - | **체크포인트 저장** | 전투 중 임의 저장 없음 |
| ACTIVE | 안전 지점 (휴식, 보스 처치, 정화 노드 완료) | ACTIVE | - | 보관 재화 이송 (stored 100%) + 저장 | G0 02 5-2 |
| ACTIVE | 보스 해방, 정화 노드 완료 | ACTIVE | **완료 조건 충족 시점** | **즉시 `progress` 영구 반영** (미완료 진척 불인정) | G0 D5 |
| ACTIVE | 목표 달성 | COMPLETED | - | 정산 입력 확정 | |
| ACTIVE | HP 0, 부활 가능 | ACTIVE | 코어 박동 보유 (런당 1회) | 사용 기록 저장 | |
| ACTIVE | HP 0, 부활 불가 | DEFEATED | - | 정산 입력 확정 | |
| ACTIVE | 귀환 요청 | RETURN_REQUESTED | 안전 지점 또는 출구 | 정산 입력 확정 | |
| COMPLETED, DEFEATED, RETURN_REQUESTED | 정산 시작 | SETTLING | - | 순수 함수 계산 (RunState + FailurePolicy + RewardTable → SettlementBatch) | 상태를 SETTLING으로 기록 |
| SETTLING | `commit(batch)` 성공 | SETTLED | **한 번에 전체 성공** | `stored` 가산, 기록 추가, 장비 인스턴스 추가, **`run` 삭제**를 같은 커밋에 | |
| SETTLING | `commit` 실패 | SETTLING (재시도) | 재시도 큐 | `run` 보존 | 반복 실패 시 RECOVERY_REQUIRED 안내 |
| (시작 시) | `run`에 ACTIVE 또는 SETTLING 발견 | RECOVERY_REQUIRED | - | 없음 | 복구 선택지 아래 |
| RECOVERY_REQUIRED | "이어하기" | ACTIVE (RUNNING) | 마지막 체크포인트 | 체크포인트 상태로 구역 재생성, **전투 상태는 리셋** | G1 10 8항 |
| RECOVERY_REQUIRED | "포기 정산" | RETURN_REQUESTED → SETTLING | - | 정산 | |
| RECOVERY_REQUIRED (SETTLING 발견) | 자동 재개 | SETTLING | `runId` 멱등 | 정산 재실행 | |

**금지 전이**: SETTLED → ACTIVE, SETTLED → SETTLING, DEFEATED → ACTIVE (부활은 HP 0 시점에 ACTIVE 안에서 처리), COMPLETED → DEFEATED. 이 전이가 발견되면 **RECOVERY_REQUIRED 또는 오류 코드**로 처리하고 데이터를 수정하지 않는다.

### 3-3. 귀환 정산 규칙 (SAVE-M3, PROPOSED, 승인 필요)

| 귀환 지점 | 정산 | 근거 |
|---|---|---|
| 안전 지점 (휴식 노드 등) | 휴대 재화를 **이송 후 정산** (이송분은 stored 100%) | G0 02 5-2 |
| 안전 지점 아님 | 마지막 안전 지점 이후 휴대 재화에 유지율 r 적용 (**r OPEN, U1**) | G0 02 5-2 |
| 공통 | 영구 해금, 기록, 이미 반영된 보스와 정화는 그대로 | G0 D5 |

## 4. 멱등성과 중복 방지 (SAVE-I)

지시서 15.2: **같은 영구 보상을 두 번 적용하지 않는다.**

| ID | 규칙 | 근거와 방식 |
|---|---|---|
| SAVE-I1 | **정산은 순수 함수 + 시드 고정**: 같은 `RunState`는 항상 같은 `SettlementBatch` | G1 10 3항 |
| SAVE-I2 | `commit`은 **전체 성공 또는 전체 실패**이며 같은 커밋에서 `run`을 삭제한다. 따라서 `commit` 성공이면 `run`이 없고 정산은 다시 시작되지 않는다 | G1 10 3항 |
| SAVE-I3 | 중복 정산 방지: `runId`가 이미 정산 완료이면 무시한다 | G1 10 7항 |
| SAVE-I4 | 커밋 응답 유실 (커밋은 성공했으나 앱이 알지 못함) 대비: 영구 보상 항목에 **결정적 ID** (`runId` + 항목 순번)를 부여하고, 장비 인스턴스는 같은 ID가 이미 있으면 **생성하지 않는다** | 제안 |
| SAVE-I5 | 가산 재화 (코어 결정 등)는 비멱등이므로 **`meta`에 최근 정산 `runId` 목록 (N개, N은 8 [TEMPORARY])**을 기록하고 목록에 있으면 재가산하지 않는다 | 제안, **G1 `meta` 영역 확장이므로 G1 변경 승인 필요 (OPEN)** |
| SAVE-I6 | 해금, 기록, 도감 등 **집합형 영구 보상**은 본질적으로 멱등 (이미 있으면 무시) | G0 06 8항 |
| SAVE-I7 | 정산 입력에 입력 출처, 조작 모드, 벽시계 시각을 포함하지 않는다 (F-2) | G1 10 3항 |
| SAVE-I8 | 오토 모드 방치로 인한 비정상 진행 방지: 오토는 필수 선택 (공명 조각, 대화)에서 대기하며 방치 보상 없음 | G1 10 7항 |

## 5. 앱 중단과 복구 시나리오 (SAVE-C)

| ID | 시나리오 | 기대 동작 | 검증 |
|---|---|---|---|
| SAVE-C1 | ACTIVE 중 앱 강제 종료 | 다음 실행 시 RECOVERY_REQUIRED, 마지막 체크포인트 이어하기 또는 포기 정산 | G1 20 S 시험, **NOT RUN** |
| SAVE-C2 | 보스 전투 중 강제 종료 | **보스 단계 전환 체크포인트**에서 복구, 보스 HP는 리셋 (G1 10 8항), 처치 직전 진척은 불인정 (G0 D5) | NOT RUN |
| SAVE-C3 | SETTLING 중 강제 종료 | 재시작 시 SETTLING 재개 (멱등), 보상 중복 없음 | NOT RUN |
| SAVE-C4 | `commit` 도중 실패 (쿼터, I/O) | `run` 보존, 재시도 큐, 오류 표시, **보상 유실 금지** | NOT RUN |
| SAVE-C5 | `run` 영역 손상 | `run`만 폐기하고 `stored` 보존 (R5), 안내 | NOT RUN |
| SAVE-C6 | `progress` 또는 `inventory` 손상 | 백업 복구 (recovered 표시), 실패 시 격리 + 선택지 | NOT RUN |
| SAVE-C7 | 설정 손상 | 설정만 초기화, 진행 영향 없음 | NOT RUN |
| SAVE-C8 | 구버전 앱이 신버전 저장 열기 | 읽기 거부 + 안내, 덮어쓰기 금지 | NOT RUN |
| SAVE-C9 | 중복 커밋 (재시도) | I3, I4, I5로 두 번째는 무시 | NOT RUN |
| SAVE-C10 | 오프라인 | 영향 없음 (SAVE-R10) | 설계 |

## 6. 보존과 이관 (SAVE-P)

| ID | 규칙 |
|---|---|
| SAVE-P1 | STEP 2 저장 DB, 스키마, 시험, 저장 데이터는 **수정, 삭제, 이관하지 않는다** (이 작업의 금지 사항) |
| SAVE-P2 | 새 게임의 저장은 **새 DB 이름** (접두어 `livingcore-`, G1 11 8항). 구체 이름은 G2 [OPEN] |
| SAVE-P3 | 위에서 제안한 `meta` 확장 (SAVE-I5)과 S5 별도 저장 (REST-T3)은 **마이그레이션 승인 없이 도입하지 않는다** |
| SAVE-P4 | 기존 STEP 2 데이터 가져오기 기능 필요 여부는 OPEN (14번) |

## 7. 상태 요약

| 항목 | 설계 | 구현 | 증거 |
|---|---|---|---|
| 14개 도메인 매핑 | PROPOSED | NOT IMPLEMENTED | 없음 |
| 신뢰성 규칙 | PROPOSED (G1 11 계승) | PARTIAL (STEP 2 저장) | 단위 시험 인용, STEP 2 저장 13/13 인용 |
| 정산 상태 기계 | PROPOSED, 8개 논리 상태는 제안 | NOT IMPLEMENTED | 시험 S1-S15 NOT RUN |
| 멱등성 (I4, I5) | PROPOSED, I5는 승인 필요 | NOT IMPLEMENTED | NOT RUN |
