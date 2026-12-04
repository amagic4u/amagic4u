# 06. 장비·세트·모듈 데이터 규격

## 1. 목적·책임
- 장비 슬롯, 장비 정의, 세트 보너스, 보조 모듈 장착, 외형 연결을 정의한다. 장비는 **Modifier 제공자**이며 전투 수치를 직접 쓰지 않는다 (01번 5항). 아이템·재화 정책 전반은 G0 06번 문서를 따른다.

## 2. 데이터 구조

### SlotDef (`slot:<char>.<name>`)
| 필드 | 설명 |
|---|---|
| kind | weapon / armor_head / armor_body / armor_leg 등 (부위 목록은 G0 06 기준, 세부는 G2 확정 [미결정]) |
| allowedFamilies | 장착 가능한 장비 계열 |
| appearanceSocket | 리그 부착점 (12번 공통 리그 계약의 소켓 ID) |

### EquipDef (`equip:<char>.<slot>.<name>`)
| 필드 | 설명 |
|---|---|
| owner | 캐릭터 ID 또는 `any` |
| slot | Id<slotDef> |
| family | 무기 계열 3종 중 하나 등 (G0 12 3항) |
| rarity | Id<rarity> (07번) |
| baseModifiers | ModifierRef[] (수치 [미결정]) |
| affixPool | 접사 풀 ID (무작위 접사는 시드 RNG, 10번 보상 테이블에서 생성) |
| setId | Id<set> or null |
| appearance | AssetRef (무기 외형은 해당 캐릭터 리그 소켓에 부착) |
| moveOverrides | 무기 계열에 따른 MoveDef 변형 ID (캐릭터 03번 `basicChain` 대체 가능, 화이트리스트) |
| tradeRule | 판매·분해 규칙 (재화 모델은 U8) |

### SetDef (`set:<name>`)
- `{ id, pieces: Id<equip>[], bonuses: [{ pieceCount, effects: (ModifierRef | Rule)[] }] }`
- 세트 보너스는 `pieceCount` 달성 시 Modifier/Rule 적용. **세트 효과가 장비 외 데이터를 수정하는 방식은 화이트리스트 패치 연산**만 허용 (임의 코드 금지).

### 보조 모듈 장착
- 모듈 정의는 05번 (`ModuleDef`). 이 문서는 **장착 규칙**만: 캐릭터별 모듈 슬롯 2, 같은 모듈 중복 장착 금지, 해금 조건은 트리 또는 도감.

## 3. 인스턴스와 정의 분리
- 정의(EquipDef)는 콘텐츠 팩, **인스턴스(EquipInstance)는 저장 데이터**:
  `{ instanceId, defId, rarityOverride?, affixes: [{ affixId, roll }], enhanceLevel, locked }`.
- 인스턴스는 정의의 파생값을 저장하지 않는다. 정의가 사라지면 별칭 마이그레이션 또는 격리 (11번).

## 4. 입력·출력
- 입력: 장착·해제 명령 (UI), 보상 생성 (10번). 출력: 캐릭터별 `Modifier[]` -> `StatCalculator`, 외형 변경 이벤트 -> render (즉시 반영, G0 11).

## 5. 상태 전이
- 장비 라이프사이클: 미획득 -> 보유 -> 장착 / 잠금 / 분해(삭제). 원정 중 장착 변경은 금지 [설계, 오토·실수 방지]. 거점에서만 변경.
- U2 (장비 실패 처리): 원정 실패 시 **휴대 장비의 손실 여부** [미결정]. 데이터에는 `FailurePolicy.equipment: null`로 둔다 (10번).

## 6. 의존성
- 02 (Modifier), 03 (슬롯 수), 05 (모듈), 07 (희귀도·강화), 10 (보상), 12 (외형·소켓), 11 (인스턴스 저장).

## 7. 오류·예외
- 존재하지 않는 `defId` 인스턴스 -> 격리 영역으로 이동, 사용자에게 복구 불가 항목 목록 표시 (삭제 전 확인).
- 소켓 누락 외형 -> 에셋 검증 실패 (13번), 런타임에는 기본 외형 대체와 로그.
- 세트 조각 중복 장착으로 보너스 이중 적용 금지 (`source` 단위 Modifier 교체).

## 8. 저장·복구 영향
- 인벤토리 영역 (`inventory`)에 인스턴스 배열. 인스턴스 수 증가는 저장 크기 증가 -> **상한 또는 압축 정책** G2에서 측정 후 확정 [미결정].
- 보상 지급은 원정 종료 시 **원자적 커밋** (10번, 11번).

## 9. 성능 영향
- 스탯 재계산은 장비·성장 변경 시에만 (더티 플래그), 틱마다 계산하지 않는다.
- 외형 리소스는 지역·거점 단위 로딩 (18번), 장비 외형은 장착된 것만 로드.

## 10. 검증 방법
- 모든 EquipDef의 `owner`/`slot`/`setId` 참조 검증, 세트 보너스 중첩 테스트, 스탯 계산 순서 테스트 (flat -> addPct -> mulPct), 인스턴스 직렬화 왕복 테스트.

## 11. 미결정
- U2, 수치 전반, 슬롯 부위 최종 목록, 인스턴스 상한, 강화 모델 (U8 과금 모델과 연동, G0 06 10항에 정책 있음).
