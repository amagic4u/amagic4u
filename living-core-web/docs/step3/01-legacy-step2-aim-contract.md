# 01. STEP 2 조준 계약 (레거시, G1 W11 정책으로 대체)

STEP 3-A 최종 정책 (지휘 측 승인, 안 A)이 STEP 2 조준 규칙을 대체한다. 아래는 대체 전 계약의 보존 기록이다. step2-blade 원본은 변경하지 않았다.

## 대체된 규칙
- 출처: `step2/03-hit-and-damage.md` L12 "소프트 락: 공격 시작 시 스틱 입력이 없으면 4m 내 가장 가까운 생존 대상 방향으로 회전. 스틱 입력이 있으면 스틱 방향 우선", `step2-blade/src/game/combat.ts` L287 `aimFacing`.
- 우선순위: 스틱 크기 > 0.2이면 스틱 방향, 아니면 SOFT_LOCK_RANGE 안 최근접 대상, 아니면 현재 facing 유지.
- G1에서의 지위: `g1/14` L82 "기존 동작의 기록이지 결정이 아니다".

## 대체된 시험 (step3-core/tests/unit/combat.test.ts, 30Hz와 60Hz 두 케이스)
원래 이름: `target behind the player: front slash misses, spin (L4) hits`
원래 시나리오 (step2-blade 원본에 그대로 남아 있음):
- 대상 `d` (dummy) 를 플레이어 뒤 (x=0, z=-1.6)에 두고 `player.ch.yaw = 0`.
- 공격 입력 t=0, 이동 벡터는 t<1e-9 구간만 [0, 1] (스틱을 앞으로), 이후 [0, 0]. 0.6초 실행.
- 원래 기대: 적중 0건, `miss` 이벤트(L1) 존재 (스틱이 소프트락을 덮어써서 앞으로 휘두름).
- 두 번째 부분: `lastComboIndex = 2`, `sinceLightEnd = 0`, 같은 입력, 0.8초. 기대: 첫 swing이 L4, 적중 move 목록 `["L4"]` (360도 회전 베기).

## 새 기대 (G1 W11 정책)
- 첫 부분: 대상이 aim을 결정하므로 L1이 대상을 향해 적중 1건, L1 miss 없음.
- 두 번째 부분: 변경 없음 (L4 적중).
- 새 정책 전체 검증은 `tests/unit/aim-policy-g1.test.ts`.
