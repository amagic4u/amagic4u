# STEP 2.6 — 모델 파일 · 제작 도구 · 리그 · 재질

## 1. 결론
- 모델은 저장소 코드로 **결정적 생성** (외부 DCC·외부 에셋 없음). 같은 코드 → 같은 바이트 (단위 테스트로 확인)
- 리그는 블록아웃 계약(`blade-contract/1`) 그대로 + 무기 관절 2개
- 텍스처 0장, 재질 6개, 불투명만 사용

## 2. 파일
| 파일 | 역할 | 크기 (byte) |
|---|---|---|
| `step2-blade/public/assets/models/BLADE_final_v1.glb` | LOD0 (게임 기본) | 598,068 |
| `step2-blade/public/assets/models/BLADE_final_v1_lod1.glb` | LOD1 | 397,104 |
| `step2-blade/public/assets/models/BLADE_blockout_v0.glb` | 블록아웃 (**무변경**, 비교·회귀용) | 기존 그대로 |
| `step2-blade/tools/meshkit.ts` | 절차 메시 도구 (초타원체, 회전체, 튜브, 블레이드 로프트, 잎, 변환, 와인딩 보정) | - |
| `step2-blade/tools/make-blade-final-glb.ts` | 최종 후보 생성기 (형상·재질·스킨·모프·클립 → GLB) | - |
| `step2-blade/src/blade/clipsFinal.ts` | Victory / Defeat 클립 + 요청명 ↔ 계약명 대응표 | - |
| `step2-blade/tools/validate-blade-glb.ts` | GLB 파일 계약 검증 CLI | - |
| `step2-blade/tools/render-sheets.cjs`, `sheet.html`, `src/sheet.ts` | 디자인 시트 렌더 | - |
| `step2-blade/tools/attack-timing.ts` | 타격 구간 / 판정 구간 계산 | - |

### 재생성 / 검증 명령
```bash
cd living-core-web/step2-blade
node --experimental-strip-types tools/make-blade-final-glb.ts          # LOD0 + LOD1 생성
npx rolldown tools/validate-blade-glb.ts --platform node --format esm -o /tmp/v.mjs
node /tmp/v.mjs public/assets/models/BLADE_final_v1.glb public/assets/models/BLADE_final_v1_lod1.glb public/assets/models/BLADE_blockout_v0.glb
npx vite --port 5199 --strictPort &   # 시트 렌더용 개발 서버
node tools/render-sheets.cjs           # docs/step2.6/sheets/ 생성
```

### 계약 검증 결과 (`validate-blade-glb`)
| 파일 | 결과 | 높이 | 삼각형 | 프리미티브 | 재질 | 클립 | 상태 |
|---|---|---|---|---|---|---|---|
| BLADE_blockout_v0.glb | 위반 0 | 1.590 m | 1,216 | 22 | 5 | 18 | TEMPORARY_BLOCKOUT |
| BLADE_final_v1.glb | 위반 0 | 1.616 m | 14,898 | 7 | 6 | 20 | FINAL_CANDIDATE |
| BLADE_final_v1_lod1.glb | 위반 0 | 1.616 m | 8,622 | 7 | 6 | 20 | FINAL_CANDIDATE |

- 예산 15,000 삼각형(STEP 2.5 계약)은 **완화하지 않음**. 처음 생성본(29,184)과 2차(16,406)가 초과 → 세그먼트 배율을 0.65로 낮춰 14,898로 맞춤

## 3. 리그 구조
```
BLADE (루트, 변환 없음)
├─ Hips (0, 0.5, 0)
│  ├─ Torso (0, 0.06, 0)
│  │  ├─ Head (0, 0.44, 0)
│  │  │  └─ Eyes (0, 0.22, 0.27)
│  │  │     └─ BLADE_eyes  [메시, 모프 4종, 스킨 없음]
│  │  ├─ EnergyEffects (0, 0.22, 0.2)
│  │  ├─ RightArm (+0.31, 0.33, 0) ─ RightBlade (0, -0.36, 0) ─ RightBladeEnergy (0, -0.1, 0)  [신규]
│  │  └─ LeftArm  (-0.31, 0.33, 0) ─ LeftBlade  (0, -0.36, 0) ─ LeftBladeEnergy  (0, -0.1, 0)  [신규]
│  ├─ RightLeg (+0.13, -0.02, 0)
│  └─ LeftLeg  (-0.13, -0.02, 0)
└─ BLADE_body  [스키닝 메시, skin BLADE_rig]
```
- 좌표: 캐릭터 공간(+Z 전방, +X 오른쪽, 미터). glTF 저장 시 X 반전 (계약 동일)
- 스킨 관절 **13개** (리그 11 + 무기 2). 계약 상한 64
- **강체 스키닝**: 정점마다 관절 1개, 가중치 1.0 → 정점당 행렬 혼합 없음, 관절 굽힘 시 형상 늘어남 없음
  - 이음새는 관절 구(실버)가 덮음. 큰 각도에서 틈이 보일 수 있음 [가능성, 아트 검수 항목]
- inverseBindMatrices = 휴지 위치의 역 이동 (휴지 회전 항등, 계약 규칙)
- 애니메이션 대상 = 계약 `ANIMATED_PARTS` 10개만 (Eyes·무기 관절은 런타임만 제어)
- 런타임 생성 노드 `RightBladeTip`/`LeftBladeTip`은 기존 `blade.ts` 그대로 (무변경)

## 4. 재질 / 텍스처
| 슬롯 | 신규 여부 | 확장 | 비고 |
|---|---|---|---|
| BLADE_White | 기존 슬롯 | KHR_materials_clearcoat 0.7 / 0.14 | 펄 화이트 |
| BLADE_Joint | 기존 | - | 실버 |
| BLADE_Visor | 기존 | KHR_materials_clearcoat 1.0 / 0.05 | |
| BLADE_Energy | 기존 (필수) | emissive (0, 0.85, 1) | `setEnergy()`가 이름으로 찾아 발광 증가 (기존 코드) |
| BLADE_Leaf | 기존 | - | |
| BLADE_Frame | **신규** | - | 계약상 추가 재질 허용 (상한 8) |

- 텍스처: **0장** → 텍스처 메모리 0 (정점 데이터: LOD0 GLB 598 KB)
- 투명: **0개** (전부 OPAQUE). 블레이드 발광은 불투명 발광 재질 → 반투명 오버드로우 없음
- 클리어코트: 환경맵이 없는 현재 장면에서는 하이라이트 효과가 제한적 [추정]. 모바일 셰이더 비용 증가 가능 → 기기 측정 후 판단 (05 문서)

## 5. LOD
- LOD1 = 같은 형상 함수, 세그먼트 배율 0.42 (LOD0 0.65) → 삼각형 58%
- 런타임 자동 전환 **미구현**. `?model=final-lod1`로 선택 가능 (플레이어 캐릭터는 항상 화면 중앙 근거리라 거리 LOD 효과가 작음 [판단] → 기기 등급별 선택이 적합)
