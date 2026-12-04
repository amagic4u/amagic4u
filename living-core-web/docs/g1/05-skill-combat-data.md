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
| cost | cooldownTicks [미결정] | **충전 규칙 U4 미결정** |
| unlock | 트리 노드 또는 진화 | 진화 단계 / 트리 |
| 상태 | 쿨다운 FSM | v3.0 Storm 상태 COOLDOWN / READY / ACTIVATING / ACTIVE |

- U4: G0 07 문서의 "궁극기 게이지" 표현과 v3.0 Storm 쿨다운 모델이 충돌. `UltDef.charge`는 `{ model: "cooldown" | "gauge" | null }`로 두고 **결정 전까지 null** (릴리스 빌드 차단).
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
- 쿨다운·ULT 충전은 **체크포인트에서만 저장**, 전투 중 임시 상태는 저장하지 않음. 앱 백그라운드 -> 일시정지 + run 체크포인트 (19번).
- 장착 스킬 / 모듈 ID는 profile/roster에 저장.

## 13. 성능 영향
- 판정은 히트윈도우 활성 틱에서만 계산. 투사체·범위 판정 수 상한은 G1.5 측정 후 [미결정].

## 14. 검증 방법
- 기술 프레임 합계 = 클립 길이 테스트, hitWindow 경계 테스트, a-1 3타 분기 FSM 테스트 (탭/홀드/취소/동시 입력), 플랫폼 수치 동일성 테스트.
- a-1 체감 지연은 **NOT VERIFIED** (G1.5 실기기).

## 15. 미결정
- U4 ULT 충전 규칙, 주스킬 쿨다운 수치, 히트스톱 중 쿨다운 정책, 투사체 수 상한, 모듈 수량 (G0 20-30 [추정]), 공명 조각 수량 (60-90 [추정], U15).
