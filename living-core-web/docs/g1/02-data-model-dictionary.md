# 02. 데이터 모델 및 데이터 사전

## 1. 목적·책임
- 콘텐츠 데이터의 **형식 규칙, ID 규칙, 검증 파이프라인, 공통 타입**을 정의한다. 개별 도메인 필드는 03-10번 문서가 소유하고 이 문서는 중복 정의하지 않는다.

## 2. 데이터 원칙

| 원칙 | 내용 |
|---|---|
| 구조 SSOT | **JSON Schema**가 구조의 단일 기준. TypeScript 타입은 스키마에서 생성 |
| 시간 단위 | 데이터의 모든 지속시간은 **정수 틱** (1 tick = 1/60 s). 초 단위 float 금지 |
| 미결정 값 | 데이터에서 `null`. **릴리스 빌드는 `null`이 하나라도 있으면 실패** (근거 없는 수치 방지) |
| 숫자 리터럴 | sim 코드에 수치 리터럴 금지 (허용 목록 외 린트 실패). 수치는 데이터에서만 |
| 버전 | 모든 콘텐츠 팩에 `contentVersion` + 해시. 저장·리플레이에 기록 |
| 현지화 | 표시 문자열은 데이터에 직접 넣지 않고 `locKey`만 둔다 |

## 3. ID 규칙

- 형식: `<종류>:<이름>` 또는 `<종류>:<소유자>.<이름>`, 소문자 snake_case, 한번 배포된 ID는 **재사용·변경 금지** (변경 시 마이그레이션 별칭).
- 예: `char:blade`, `skill:blade.rush_slash`, `move:blade.light_1`, `enemy:forest.charger`, `equip:blade.weapon.crystal_edge`, `region:forest`, `shard:fire.ember_burst`.
- 종류 접두어 목록: char, move, skill, ult, module, enemy, boss, elite_rule, equip, set, region, room, puzzle, event, node, shard, rarity, resonance, record, asset, loc.

## 4. 공통 타입

| 타입 | 정의 |
|---|---|
| `Tick` | 0 이상 정수 |
| `Id<K>` | 종류 K의 문자열 ID |
| `NumOrNull` | 숫자 또는 `null` (미결정) |
| `ModifierRef` | `{ stat: StatId, op: "flat"|"addPct"|"mulPct", value: number, source: Id }` |
| `Condition` | 닫힌 어휘의 조건 (4번 문서 4항 목록 공유), 스크립트 금지 |
| `Cost` | `{ resource: "cooldown"|"charge"|"hp"|"none", amount: number }` |
| `AssetRef` | `{ assetId: Id<asset> }` (12번) |

## 5. 스탯·Modifier 계산 (단일 경로)

- 스탯 종류 `StatId`: 캐릭터·장비·성장 문서가 쓰는 모든 스탯의 **닫힌 목록**을 이 문서가 소유한다. 목록 자체는 G2 데이터 제작 시 확정 [미결정].
- 계산 순서: **flat -> addPct (합산 후 일괄) -> mulPct (곱연산)**. 상한·하한은 스탯 정의에 둔다.
- 최종 스탯 = `StatCalculator(base, modifiers[])` 한 곳. 전투·UI는 이 결과만 읽는다.
- 같은 `source`가 중복 적용되지 않도록 Modifier는 `source` 단위로 교체.

## 6. 콘텐츠 파이프라인

```
content/*.json -> [1 스키마 검증] -> [2 참조 무결성] -> [3 밸런스 린트] -> [4 null 검사(릴리스)] -> 콘텐츠 팩 + 해시
```

- 2단계: 모든 `Id` 참조가 존재하는지, 순환 참조 없는지, 지역 그래프의 필수 경로가 3캐릭터 모두 통과 가능한지 (08번).
- 3단계 밸런스 린트: 임계값은 데이터 제작 단계에서 정함 [미결정].

## 6-1. 온라인 전제 필드 금지 목록 (G0 14 6항 3번)

서버 없음이 확정이므로 (G0 11, 10) 콘텐츠·저장 스키마에 아래 개념의 필드를 두지 않는다. 스키마 린트로 검사한다.

- 계정 ID, 로그인 토큰, 서버 시각 기준 필드, 랭킹·리더보드 점수, 서버 발급 시드, 원격 설정 값, 실시간 결제 영수증 검증 필드, 친구·매칭 식별자.
- 주간 도전 시드는 **기기 내부 생성** (G0 10). 시각 기반 필드가 필요하면 기기 시계 값을 참고용으로만 저장하고 sim 입력에 쓰지 않는다.
- 결제 모델 (U8)이 결정되면 결제 관련 필드는 그 결정에 맞춰 별도 검토 (현재 필드 없음).

## 7. 데이터 사전 인덱스 (도메인별 소유 문서)

| 도메인 | 소유 문서 | 주요 레코드 |
|---|---|---|
| 캐릭터 | 03 | CharacterDef, EvolutionDef, DashDef |
| 적·보스 | 04 | EnemyDef, AiGraph, EliteRule, BossDef |
| 기술·스킬 | 05 | MoveDef, SkillDef, UltDef, ModuleDef, ShardDef |
| 장비 | 06 | EquipDef, SetDef, SlotDef |
| 희귀도·성장 | 07 | RarityDef, ResonanceDef, TreeDef, XpCurve |
| 지역 | 08 | RegionDef, RoomDef, PuzzleDef, EventDef, NodeDef |
| 정화 | 09 | PurifyNodeDef, WorldStateDef, RecordDef |
| 원정 | 10 | ExpeditionDef, RewardTable, FailurePolicy |
| 저장 | 11 | SaveEnvelope, 영역별 레코드 |
| 에셋 | 12, 13 | AssetManifestEntry |
| 입력 | 14 | InputSnapshot (원시 스틱), BindingMap, `movement.inputBasis` |
| 카메라 | 15 | CameraProfileDef |

## 8. 입력·출력
- 입력: 사람이 작성한 JSON. 출력: 검증 통과한 콘텐츠 팩과 생성된 TS 타입.

## 9. 오류·예외
- 스키마 위반, 미해결 참조, 중복 ID, 릴리스에서 `null` 잔존 -> 빌드 실패, 파일·경로·필드 포함 메시지.

## 10. 저장·복구 영향
- 저장 데이터는 콘텐츠 ID만 참조. 콘텐츠에서 ID가 삭제되면 마이그레이션 별칭 없이는 로드 실패 -> 11번의 격리 경로로 처리.

## 11. 성능 영향
- 검증은 빌드 타임. 런타임은 해시 확인과 팩 로딩만. 팩 크기·로딩 시간은 G1.5 이후 측정 [NOT VERIFIED].

## 12. 검증 방법
- 스키마 단위 테스트, 의도적 오류 데이터로 파이프라인 실패 확인, 숫자 리터럴 린트 테스트.

## 13. 미결정
- StatId 닫힌 목록, 밸런스 린트 임계값, 콘텐츠 팩 분할 단위 (지역별 로딩과 연동, 18번).
