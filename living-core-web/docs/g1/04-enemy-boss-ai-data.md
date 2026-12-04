# 04. 몬스터·엘리트·보스 AI 데이터 규격

## 1. 목적·책임
- 적·엘리트·보스의 **정의 데이터와 데이터 주도 AI(FSM)**를 규정한다. 스크립팅 언어 없이 닫힌 조건 어휘만 사용한다 (결정성, 검증 가능성).

## 2. 데이터 구조

### EnemyDef (`enemy:<region>.<name>`)
| 필드 | 설명 |
|---|---|
| archetype | 돌격 / 원거리 / 방어 / 소환 / 자폭 / 비행 (G0 08 3항) |
| stats | hp, poise 등 (수치 [미결정]) |
| ai | Id<aiGraph> |
| moves | Id<move>[] (05번 MoveDef 공유, 적도 같은 판정 모델) |
| telegraph | 예고 정의: 시각 + 소리 + 형태 3중 (G0 02 가독성) |
| tokenClass | 근접 / 원거리 (동시 공격 토큰 풀) |
| deathRule | 정지 해제 연출 참조 |
| assets | 모델, 클립 |
| budgetClass | 일반 / 엘리트 / 보스 (12번 예산 등급) |

### AiGraph (데이터 FSM)
| 필드 | 설명 |
|---|---|
| states | AiState[] |
| initial | 시작 상태 |
| transitions | `{ from, to, when: Condition, priority }[]` |

- 공통 상태 어휘: IDLE_PATROL / DETECT / APPROACH / TELEGRAPH / ATTACK / STAGGER / DEAD (G0 08 2항).
- **TELEGRAPH 상태는 ATTACK 앞에 필수** (검증 규칙). 예고 길이 틱은 데이터.

## 3. Condition 닫힌 어휘 (이 목록만 허용)

| 조건 | 인자 |
|---|---|
| distanceLt / distanceGt | 미터 |
| hasLineOfSight | - |
| hpPctLt | 비율 |
| timerElapsed | 틱 |
| tokenAvailable | tokenClass |
| targetInState | 플레이어 FSM 상태 (읽기 전용) |
| phaseIs | 보스 단계 |
| flag | 적 로컬 플래그 |
| all / any / not | 조합 |

- 추가 어휘는 스키마 변경 + 이 표 갱신이 필요 (단일 소유).
- 난수는 **시드된 RNG 스트림** (적 ID별 분리)만 사용 -> 결정성.

## 4. 엘리트 (G0 08 5항)
- `EliteRule` 카탈로그: `ruleId`, 효과 (Modifier 또는 AiGraph 패치 연산), 충돌 규칙(동시 적용 불가 목록).
- 엘리트 = 일반 적 + 규칙 1-2개. 공명 단계에서 규칙 수 중첩 상한은 07번과 협의 [미결정].
- 패치 연산은 **화이트리스트** (상태 추가, 조건 추가, 수치 수정). 임의 코드 금지.

## 5. 보스 (BossDef)
| 필드 | 설명 |
|---|---|
| phases | PhaseDef[2-3]: 진입 조건(hpPctLt), 추가 패턴, 무대 변화 참조 |
| patterns | Id<move>[], 모두 TELEGRAPH 필수. 각 패턴은 선택적으로 `successEvent: "boss_mechanic_success"` 조건 (Condition)을 가질 수 있음 (ULT 가속 대상, 05번 4-1항). 성공 조건이 없는 패턴은 가속을 주지 않는다 |
| weakpoints | (`weakpoint_hit` 이벤트의 근거, 05번 4-1항) 캐릭터별 공략 경로 (BLADE 근접 / CANNON 원거리 부위 / ORACLE 제어 구간) |
| stage | 무대 RoomDef 참조 (08번) |
| liberation | 처치 후 해방 연출, 지역 의뢰, 거점 합류 3단계 (G0 17 4항) 연결 ID |
| replay | "기억 재현" 고난도 파라미터 (10번) |

- 보스 5종 (4 지역 + 최종)은 G0 가칭. 이름·컨셉은 승인 대상, 상표 확인 전.

## 6. 입력·출력
- 입력: 플레이어 스냅샷 (읽기 전용), 시드, 환경 이벤트. 출력: 적별 `Command` (이동, 기술 시작) -> sim.

## 7. 상태 전이
- AiGraph 우선순위 순 평가, 같은 틱에 하나만 전이. 피격 STAGGER는 어떤 상태에서도 가능하나 `superArmor` 플래그로 면제 (05번).

## 8. 의존성
- 05 (MoveDef), 08 (무대·환경), 07 (공명 단계 스케일), 12 (모델·예산), 15 (충돌 반경).

## 9. 오류·예외
- 도달 불가 상태, TELEGRAPH 없는 ATTACK, 미정의 조건 키 -> 검증 실패.
- 런타임에 AI가 NaN 거리 등을 받으면 IDLE로 복귀하고 로그 [설계].

## 10. 저장·복구 영향
- 적 상태는 저장하지 않는다. 체크포인트는 **구역 입구 / 보스 단계 전환**에서만 (10번) -> 복구 시 구역 시작 상태로 재생성.
- 보스 처치 / 정화는 완료 시점에 영구 저장 (G0 02 5항).

## 11. 성능 영향
- AI 평가 비용은 적 수에 선형. 화면 내 동시 적 12-20은 **제안값**, G1.5 성능 시험 후 확정. 원거리 적은 AI 평가 주기를 낮출 수 있으나 수치 [미결정].
- 동시 공격 토큰으로 혼란 및 판정 폭주 억제.

## 12. 검증 방법
- AiGraph 정적 분석 (도달성, 예고 필수), 시드 고정 AI 시뮬레이션 재생 해시 일치, 보스 3캐릭터 공략 가능성 시뮬레이션 (오토 입력 생성기 활용).

## 13. 미결정
- 적 수치 전반, 동시 토큰 수 (근접 2 / 원거리 2는 G0 [추정]), 엘리트 규칙 수 상한, 적 AI 평가 주기, U15 (콘텐츠 수량).
