# STEP 2 — 모델 출처 및 라이선스

## 1. 결론
- **BLADE 모델**: `step2-blade/public/assets/models/BLADE_blockout_v0.glb`
- **상태**: **TEMPORARY_BLOCKOUT (임시 에셋, 최종 아트 아님)**
- **출처**: 본 저장소 코드(`step2-blade/tools/make-blade-glb.ts`)가 생성. 제3자 모델·텍스처·애니메이션·사운드 **미사용**
- **라이선스**: 저장소 라이선스를 따름. 외부 라이선스 의무 없음

## 2. 임시/최종 에셋 구분 방법
| 구분 수단 | 값 | 확인 위치 |
|---|---|---|
| glTF `asset.extras.assetStatus` | `"TEMPORARY_BLOCKOUT"` | GLB JSON 청크 |
| glTF `asset.extras.finalArt` | `false` | GLB JSON 청크 |
| 파일명 | `_blockout_v0` 접미사 | `src/blade/asset.ts` (`BLADE_GLB`) |
| 게임 화면 | "BLADE 임시 블록아웃 모델 (최종 아트 아님)" | 전투 HUD 하단 |
| 자동 검사 | 단위 "is marked as a temporary asset", E2E S01 | 테스트 결과 |

**최종 아트 교체 조건**: 같은 노드명(Head, Torso, LeftArm/RightArm, LeftLeg/RightLeg, LeftBlade/RightBlade, Eyes, EnergyEffects), 같은 18개 클립명, 히트 윈도우 경계 키 시간을 유지한 GLB로 교체 후 `BLADE_GLB`만 변경. 계층·클립명·길이·키 시간은 단위 테스트가 검사.

## 3. 생성 정보
| 항목 | 값 |
|---|---|
| 생성 명령 | `node --experimental-strip-types tools/make-blade-glb.ts` (Node 22.23.5) |
| 크기 | 114,468 bytes |
| 노드 / 삼각형 / 애니메이션 | 12 / 1,216 / 18 |
| 머티리얼 | BLADE_White, BLADE_Joint, BLADE_Visor, BLADE_Energy(발광 시안), BLADE_Leaf(잎 지느러미, 자연 모티프) |
| 결정성 | 2회 재생성 시 SHA-256 동일 (2026-12-03 확인) |
| SHA-256 | `15fef78b622d06ee68e369d177e49bd64ee6443cca76405063d4967c9d3f395a` |
| Khronos glTF Validator 2.0.0-dev.3.10 | 오류 0 / 경고 0 |

## 4. 제거한 에셋
- STEP 1 테스트 모델 `Fox.glb`, `Avocado.glb`는 STEP 2에 **포함하지 않음**. **여우를 캐릭터로 사용하지 않음**
- 원본은 `step1-tech-spike/public/assets/models/`에 그대로 유지 (STEP 1 무변경)
- E2E S01: 씬에 fox/avocado 메시 0개 확인

## 5. 사운드
- `src/audio/sfx.ts`: Web Audio API 실시간 합성(오실레이터·노이즈). **오디오 파일 없음** → 라이선스 대상 없음
