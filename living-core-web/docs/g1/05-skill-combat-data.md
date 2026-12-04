# 05. 주스킬·ULT·모듈·전투 데이터 규격

## 1. 목적·책임
- 모든 공격·스킬·ULT의 **프레임 데이터와 판정 모델**을 단일 포맷 (`MoveDef`)로 정의한다. 플레이어와 적이 같은 모델을 쓴다. 입력 상태 머신은 14번이 소유하고, 이 문서는 "무엇이 일어나는가"만 정의한다.

## 2. MoveDef (틱 단위, STEP 2 초 단위 float와 달라짐)

| 필드 | 설명 |
|---|---|
| id | `move:<owner>.<name>` |
| startupTicks / activeTicks / recoveryTicks | 정수 틱 |
| hitWindows | `{ startTick, endTick, damageRatio, knockback, hitstunTicks, hitstopTicks, shape }[]` |
| shape | `{ range, arcDeg, minY, maxY }` (STEP 2 `HitShape` 호환 필드, 단위 m) |
| lungeSpeed, moveScale | 전진 속도, 이동 배율 |
| cancel | `{ chainableFromTick, chainTo: Id<move>[], dashCancel: bool, ... }` |
| superArmor | 틱 구간 또는 null |
| invuln | 틱 구간 또는 null |
| resourceCost | Cost |
| tags | `basic`, `heavy`, `air`, `skill`, `ult`, `projectile`, ... |
| clip | 애니메이션 클립 ID (12번) |

- **피해는 절대값이 아니라 `damageRatio`** (공격력 배율). 최종 피해는 `StatCalculator` 결과와 곱해진다 -> 장비·성장 경로 단일화.
- 애니메이션 키 시간은 MoveDef 틱에서 **파생** (STEP 2.6 방식 계승). 반대 방향 파생 금지.

## 3. 3타 분기 (a-1) 데이터
- `basicChain[3]` 슬롯에만 `branch: { tapMove: Id<move>, holdMove: Id<move>, holdThresholdTicks: 15 (초기값) }`.
- 15틱 = 250 ms at 60 Hz. **초기 설계값이며 최종값 아님** (v3.0 범위 250-350 ms). 변경은 데이터 한 곳.
- 슬롯 1, 2, 4는 `branch` 없음 = 지연 0 (검증 규칙).

## 4. SkillDef / UltDef

| 필드 | 주스킬 (`skill:`) | ULT (`ult:`) |
|---|---|---|
| move | Id<move> | Id<move> (연출 포함 가능) |
| slot | `skill` 1개 장착 (U3) | 별도 ULT 슬롯 |
| cost | cooldownTicks [미결정] | **충전 규칙 U4 확정**: 쿨다운 + 전투 행동 가속 (4-1항) |
| unlock | 트리 노드 또는 진화 | 진화 단계 / 트리 |
| 상태 | 쿨다운 FSM | v3.0 Storm 상태 COOLDOWN / READY / ACTIVATING / ACTIVE |

- U4 (G1 rev2 확정): **쿨다운 기반 + 전투 행동 가속**. G0 07 문서의 "궁극기 게이지" 표현은 4-1항의 `accel` 파라미터로 재해석한다 (G0 원문은 수정하지 않음). v3.0 Storm 4상태 (COOLDOWN / READY / ACTIVATING / ACTIVE)는 그대로 유지한다.

### 4-1. UltChargeDef (기본 쿨다운과 가속을 분리한 데이터)

| 필드 | 설명 |
|---|---|
| model | `"cooldown_accel"` 고정 (다른 값은 스키마가 거부) |
| baseCooldownTicks | **기본 쿨다운.** 시간 경과로만 진행. 전투 중 여부와 무관하게 항상 진행 (확정). 수치는 [미결정, 실측·밸런스 검증 후] -> `null` |
| accel.sources | 가속 대상 행동 목록 (아래) |
| accel.totalCapTicksPerCooldown | 한 번의 쿨다운 동안 가속으로 줄일 수 있는 **누적 한도**. 수치 `null` |
| accel.minEffectiveCooldownTicks | 가속을 받아도 쿨다운이 이 값 밑으로 내려가지 않는 하한. 수치 `null` |
| accel.diminishing | 같은 행동 반복 시 감쇠 규칙 (모델 키만 확정, 계수 `null`) |

`accel.sources[]` 항목: `{ eventId, amountTicks, internalCooldownTicks, perTargetCapTicks, requiresDistinctTarget, originFilter }` (`originFilter`: `"manual"` 또는 `"any"`. **`perfect_dodge`만 `"manual"`, 나머지 3개는 `"any"`로 고정**, 스키마 린트) (수치 필드는 모두 `null`로 시작)

| 가속 대상 (설계 확정) | eventId (sim 이벤트) | 비고 |
|---|---|---|
| 완벽 회피 | `perfect_dodge` | 14번 퍼펙트 회피 창. **수동 조작 (`origin=manual`)에만 가속 적용**, 오토 입력에는 적용하지 않고 보정도 없음 (F-2 확정, 의도된 설계 차이) |
| 약점 공격 | `weakpoint_hit` | 04번 BossDef.weakpoints, 적 약점 정의 필요 |
| 엘리트 처치 | `elite_kill` | 04번 엘리트 |
| 보스 기믹 성공 | `boss_mechanic_success` | 04번 BossDef 패턴의 성공 조건 정의 필요 |

- **일반 공격 적중은 기본 가속 대상에서 제외한다.** 대상에 추가하는 변경은 `internalCooldownTicks`, `perTargetCapTicks` 필수 + 총 한도 안에서만 허용 (스키마 린트). 일반 공격 반복 적중만으로 과도한 가속이 발생하지 않게 하는 장치.
- **반복 행동 제한 3중**: (1) 소스별 내부 쿨다운 (같은 이벤트 연속 인정 간격), (2) 대상당 한도 (같은 적에서 얻는 양), (3) 쿨다운당 총 한도. 하나라도 `null`이면 릴리스 빌드 실패.
- 캐릭터별 충전량과 가속 한도는 **전투 밸런스 데이터** (`ult:<char>.*`)에서 관리. 코드에 캐릭터 분기 금지 (U3 동일 원칙).
- 장비·트리·모듈이 ULT 충전을 바꾸는 경우 (예: G0 07 "궁극기 게이지 빠른 충전" 노드)는 `baseCooldownTicks`/`accel.*`에 대한 **ModifierRef**로만 표현하고, `minEffectiveCooldownTicks`와 총 한도는 Modifier가 우회할 수 없다 (하드 하한).
- 상태 전이: 가속은 COOLDOWN 상태에서만 적용 (READY 이후 초과분은 버림, 이월 없음). 히트스톱 중 기본 쿨다운 진행은 N8 (미결정, 기본 쿨다운과 가속 모두 같은 규칙을 따름).
- 가속 이벤트는 sim 이벤트 큐에서 읽고, 가속량 계산은 순수 함수 `applyUltAccel(state, event)`로 두어 결정성·단위 테스트 가능.
- 주스킬과 ULT는 서로 다른 입력 슬롯. 동일 틱 동시 입력 시 `ULT > SKILL` (G0 타이브레이크).

## 5. ModuleDef (보조 모듈, 슬롯 2)
- 규칙을 바꾸는 패시브: `{ id, triggers: Trigger[], effects: (ModifierRef | Rule)[] }`.
- `Trigger` 닫힌 어휘: onPerfectDodge, onKill, onHitTaken, whileAirborne, nearPurifyNode, onInteract 등 (G0 07 5항 예시 포함).
- 모듈 효과도 직접 수치 변경 대신 Modifier 또는 화이트리스트 Rule.

## 6. ShardDef (공명 조각, 런 한정)
- `{ id, family: 코어 속성 5종 중 하나, category: 공격|이동|생존|탐험, effects, synergy: { family, count, bonus } , poolRules }`
- 런 종료 시 소멸. 도감 등록은 최초 획득 시 (profile 영역).
- 오토 모드에서도 선택은 플레이어 (G0 05 9-2).

## 7. 전투 판정 모델 (G0 13 2항 `inHitShape` 계승)
- 틱 분할 이동: 이동은 틱 단위 스텝, 판정은 틱마다 윈도우 내 1회/대상 (같은 hitWindow당 대상 1회 피격).
- 피격 이벤트: `{ attacker, target, moveId, windowIndex, tick }` -> 피해 계산 -> 상태 효과 -> 이벤트 큐.
- 히트스톱은 공격자와 피격자 틱 정지. 틱 정지 중에도 입력 버퍼는 래치 유지 (14번).

## 8. 입력·출력
- 입력: `StatCalculator` 결과, ActionFSM의 기술 시작 요청. 출력: 피격 이벤트, 쿨다운 상태, 이펙트·사운드 이벤트 (17번).

## 9. 상태 전이
- 기술 단계: STARTUP -> ACTIVE -> RECOVERY -> (chain / 종료). 취소 조건은 14번 허용 표.
- 쿨다운은 틱 감소, 정지(히트스톱) 중 처리 규칙은 [미결정] (히트스톱 중 쿨다운 진행 여부).

## 10. 의존성
- 02 (Modifier), 03 (슬롯), 04 (적 공유), 06/07 (스탯), 12 (클립), 14 (FSM), 17 (이펙트).

## 11. 오류·예외
- hitWindow가 total 틱 범위를 벗어남, chainTo가 순환, `branch`가 슬롯 3 외에 존재 -> 검증 실패.
- 장착 스킬이 해금되지 않음 -> 로드 시 기본 스킬로 복구 (11번).

## 12. 저장·복구 영향
- 쿨다운·ULT 충전 (남은 기본 쿨다운 틱, 이번 쿨다운의 누적 가속량, 소스별 내부 쿨다운 잔여)은 **체크포인트에서만 저장**, 전투 중 임시 상태는 저장하지 않음. 앱 백그라운드 -> 일시정지 + run 체크포인트 (19번).
- 장착 스킬 / 모듈 ID는 profile/roster에 저장.

## 13. 성능 영향
- 판정은 히트윈도우 활성 틱에서만 계산. 투사체·범위 판정 수 상한은 G1.5 측정 후 [미결정].

## 14. 검증 방법
- 기술 프레임 합계 = 클립 길이 테스트, hitWindow 경계 테스트, a-1 3타 분기 FSM 테스트 (탭/홀드/취소/동시 입력), 플랫폼 수치 동일성 테스트.
- a-1 체감 지연은 **NOT VERIFIED** (G1.5 실기기).

## 15. 미결정
- ULT 기본 쿨다운·가속량·한도 수치 (U4 구조는 확정, 수치는 실측·밸런스 검증 후), 주스킬 쿨다운 수치, 히트스톱 중 쿨다운 정책, 투사체 수 상한, 모듈 수량 (G0 20-30 [추정]), 공명 조각 수량 (60-90 [추정], U15).
