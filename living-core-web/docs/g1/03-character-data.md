# 03. 캐릭터 데이터 규격

## 1. 목적·책임
- BLADE / CANNON / ORACLE 3캐릭터의 **정의 데이터, 진화, 대시, 슬롯 구성, 리그 계약 참조**를 규정한다. 기술 프레임은 05번, 장비 슬롯 규칙은 06번, 성장 수치는 07번이 소유한다.

## 2. 데이터 구조

### CharacterDef (`char:<id>`)
| 필드 | 타입 | 설명 |
|---|---|---|
| id | Id<char> | `char:blade` 등 |
| locKey | string | 이름·설명 키 |
| baseStats | map<StatId, NumOrNull> | 기본 스탯. 수치는 G2 데이터 제작에서 확정 [미결정] |
| movement | MovementParams | 15번 문서의 파라미터 키 참조 (속도, 가속, 점프 등) |
| basicChain | Id<move>[] | ACTION 연속 공격 기술 ID (슬롯 1-4, 3번 슬롯에 분기 정의) |
| heavyMove | Id<move> or null | 3타 분기 강공격 (a-1). 없으면 분기 없음 |
| airAttack | Id<move> | 공중 공격 1회 |
| dash | DashDef | 4항 |
| skillSlot | { equipped: Id<skill>|null, unlockable: Id<skill>[] } | **장착 1개** (U3) |
| ult | Id<ult> | 캐릭터 고유 ULT |
| moduleSlots | integer | 보조 모듈 슬롯 수 (G0 07: 2) |
| equipSlots | Id<slotDef>[] | 06번 |
| treeRef | Id<tree> | 07번 스킬 트리 |
| evolutions | EvolutionDef[3] | 3단계, 3항 |
| rig | RigContractRef | 12번 공통 리그 계약 버전 |
| assets | map<role, AssetRef> | 모델, 클립 세트, 아이콘 |

### DashDef (공통 코어 규칙 + 캐릭터 고유 확장, G0 04 9항)
| 필드 | 설명 |
|---|---|
| durationTicks | 이동 지속 틱 |
| invulnStartTick, invulnEndTick | **무적 구간은 지속시간과 분리** (틱 오프셋) |
| cooldownTicks | 쿨다운만 사용, **스태미나 없음** |
| wallPenetration | 항상 false (벽 관통 금지, 공통 규칙) |
| perfectDodgeWindow | 공통 코어 규칙 (모든 캐릭터 동일 구조), 길이 [미결정] |
| extras | 캐릭터 고유 확장 (BLADE 연속 대시 등 G0 04 9항), 해금은 트리 |

- 공통 코어는 하나의 스키마, 고유 확장은 `extras` 화이트리스트 키만 허용.
- **U11 확정 (G1 rev2)**: 기본 점프 1회, **공중 대시 체공 중 1회, 착지 시 초기화, 이단 점프 미지원.** 이동 물리 규칙 (횟수, 초기화, 충돌)은 15번 공통 블록 `movement.airDash`가 소유하며 **캐릭터가 덮어쓸 수 없다.** 캐릭터별 차이는 `DashDef.extras` (연출, 전투 효과)로만 구현한다. `doubleJump` 필드는 스키마에서 금지.

### EvolutionDef
| 필드 | 설명 |
|---|---|
| stage | 1-3 |
| requires | Condition (정화 진행·보스 해방 등, 07번 공명 단계와 분리) |
| statMods | ModifierRef[] |
| unlocks | 해금 ID 목록 (기술·외형) |
| appearanceAsset | AssetRef |
| ultVariant | Id<ult> or null (강화 형태) |

- 진화 조건 수치는 G2에서 확정 [미결정]. 단계 수 3은 G0 제안값 (승인 사항).

## 3. 입력·출력
- 입력: 콘텐츠 팩. 출력: `CharacterRuntime` (최종 스탯, 슬롯 상태, 쿨다운 참조), 스탯은 `StatCalculator`(02번)만 경유.

## 4. 상태 전이
- 캐릭터 FSM은 14번의 `ActionFSM x AirFSM x UltFSM`. 이 문서는 상태 정의를 중복하지 않는다.
- 진화 단계 전이: 거점에서만 실행 (원정 중 진화 없음 [설계]). 진화 후 모델 교체는 로딩 단위 로드 (18번).

## 5. 의존성
- 05 (MoveDef/SkillDef/UltDef), 06 (슬롯), 07 (트리·진화 수치), 12 (리그·에셋), 14 (슬롯 입력), 15 (이동 파라미터).

## 6. 오류·예외
- `basicChain` 길이 4가 아님, 3번 슬롯에 `heavyMove` 외 분기 정의 -> 검증 실패.
- 장착 스킬이 `unlockable`에 없음 -> 로드 시 장착 해제 후 기본 스킬로 복구 (저장 데이터 보호, 11번).
- 필수 리그 노드 누락 -> 에셋 검증 실패 (13번).

## 7. 저장·복구 영향
- 저장 대상: 캐릭터별 진화 단계, 장착 스킬 ID, 해금 목록, 트리 투자, 장비 ID. 파생 스탯 저장 금지.
- 캐릭터 ID 변경은 금지 (별칭만 허용).

## 8. 성능 영향
- 캐릭터 3종 모두 동시에 메모리에 올리지 않고 **선택 캐릭터 + 거점 미리보기 최소**만 로드 [설계, 18번에서 확정].

## 9. 검증 방법
- 3캐릭터 공통 스키마 테스트, 기술 프레임 합계가 클립 길이와 일치하는지 (STEP 2.6 "타격 구간 vs 판정 구간" 방식 계승), 슬롯 1개 제한 테스트.
- 플랫폼 간 전투 수치 동일성 테스트 (U3: 플랫폼별 수치 분기 금지 린트).

## 10. 미결정
- 기본 스탯 수치, 진화 조건 수치, 퍼펙트 회피 창 길이, 공중 대시 이동 거리·속도 수치 (15번), 캐릭터 이름 상표 확인 (U13).
