# G1 규격 설계 색인

> 작성일: 2026-12-04. 범위: **설계 문서만**. 게임 코드·에셋·저장 데이터·기존 테스트·STEP 0-2 자료·G0 문서는 변경하지 않았다.
> 상태: G1 규격 초안. **구현 단계로 자동 진입하지 않는다. 사용자 최종 검토 후 진행.**

## 1. G1 확정 사항 (사용자 승인 반영)

| ID | 내용 | 근거 |
|---|---|---|
| U3 | 주스킬 슬롯 1개, ULT는 별도 슬롯, 플랫폼별 전투·스킬 성능 차이 없음. 입력 편의만 다를 수 있고 밸런스는 동일 | G1 지시서 확정 |
| a-1 | 3타 분기만 PRESS_PENDING 사용. 250 ms는 **초기 설계값**이며 최종값 아님. 허용·취소 조건은 14번 문서. 실기기 지연·오인식은 G1.5에서 검증 | G1 지시서 확정 |
| 기타 | U9 등 미결정은 해당 설계 단계에서 결정 | G1 지시서 |

- G0 색인과 05번 문서에는 U3이 "미결정"으로 남아 있다. G0 원문 보존 규칙에 따라 수정하지 않고, **G1이 U3 확정을 우선한다** (충돌 시 G1 우선, 21번 문서 6항).

## 2. 문서 목록 (22개)

| 번호 | 파일 | 요구 항목 |
|---|---|---|
| 00 | 00-g1-index.md | 색인 |
| 01 | 01-system-architecture.md | 1. 전체 게임 시스템 아키텍처 |
| 02 | 02-data-model-dictionary.md | 2. 데이터 모델 및 데이터 사전 |
| 03 | 03-character-data.md | 3. 캐릭터 데이터 규격 |
| 04 | 04-enemy-boss-ai-data.md | 4. 몬스터·엘리트·보스 AI 데이터 규격 |
| 05 | 05-skill-combat-data.md | 5. 주스킬·ULT·모듈·전투 데이터 규격 |
| 06 | 06-equipment-data.md | 6. 장비·세트·모듈 데이터 규격 |
| 07 | 07-rarity-growth-data.md | 7. 희귀도·성장·공명 단계 데이터 규격 |
| 08 | 08-region-terrain-puzzle-event-data.md | 8. 지역·지형·퍼즐·이벤트 데이터 규격 |
| 09 | 09-purification-world-state-data.md | 9. 정화·세계 상태 데이터 규격 |
| 10 | 10-expedition-reward-failure-progress-data.md | 10. 원정·보상·실패·진행 데이터 규격 |
| 11 | 11-save-versioning-backup-recovery.md | 11. 저장·버전·백업·복구 규격 |
| 12 | 12-asset-spec-v2.md | 12. 에셋 규격 v2 |
| 13 | 13-asset-status-verification-build-block.md | 13. 에셋 상태·검수·빌드 차단 |
| 14 | 14-input-state-machine-platform.md | 14. 입력 상태 머신·플랫폼 입력 |
| 15 | 15-camera-movement-collision-physics.md | 15. 카메라·이동·충돌·물리 |
| 16 | 16-ui-hud-accessibility-settings.md | 16. UI·HUD·접근성·설정 |
| 17 | 17-audio-vfx.md | 17. 사운드·이펙트 |
| 18 | 18-performance-memory-loading-unload.md | 18. 성능·메모리·로딩·해제 |
| 19 | 19-offline-android-distribution.md | 19. 오프라인·Android 배포 |
| 20 | 20-test-regression-device-verification.md | 20. 테스트·회귀·실기기 검증 |
| 21 | 21-dependency-ssot-conflicts.md | 의존성 지도·SSOT·충돌 분석·재사용 목록·미결정 목록 |

## 3. 문서 공통 구성 (각 시스템 문서)

1. 목적·책임 2. 데이터 구조 3. 입력·출력 4. 상태 전이 5. 의존성 6. 오류·예외 7. 저장·복구 영향 8. 성능 영향 9. 검증 방법 10. 미결정 항목

## 4. 표기 규칙

- 근거 없는 수치는 확정하지 않는다. 미결정 값은 데이터에서 `null`, 문서에서 `[미결정 Uxx]`.
- 추정은 `[추정]`, 가능성은 `[가능성]`.
- 검증 상태: **PASS / PASS (emulated) / FAIL / NOT TESTED / NOT VERIFIED**, 각각 환경 필드 (real-device / emulator / headless-PC) 병기. 에뮬레이터·PC 결과를 Android 실기기 PASS로 기록하지 않는다.
- 범위 표기에 물결표 대신 하이픈을 쓴다.
- 이 문서의 어떤 항목도 "구현 완료" 또는 "검증 완료"를 의미하지 않는다.
