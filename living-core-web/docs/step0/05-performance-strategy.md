# 05. 성능 및 최적화 전략

- 작성일: 2026-12-02
- 상태: 예산 수치는 **[추정]**. 실측 전까지 확정값 아님.

---

## 1. 결론

- 모바일 기준 **30 FPS 안정**(프레임 33.3ms 이하, 1% low 25 FPS 이상)을 1차 목표로, PC는 60 FPS.
- 최대 위험은 **드로우콜**과 **텍스처 메모리**. 인스턴싱 + KTX2 + 동적 해상도로 대응.

## 2. 성능 예산 [추정]

| 지표 | Android T1 | PC T1 |
|---|---|---|
| 프레임 시간 | 33.3ms 이하 | 16.7ms 이하 |
| 드로우콜 | 150 이하 | 600 이하 |
| 화면 내 삼각형 | 300k 이하 | 1.5M 이하 |
| 텍스처 GPU 메모리 | 256MB 이하 | 1GB 이하 |
| JS 힙 | 200MB 이하 | 500MB 이하 |
| 초기 로딩 (첫 조작 가능) | 4G 기준 10초 이하 | 5초 이하 |
| 초기 다운로드 | 30MB 이하 | 30MB 이하 |

## 3. 계측 체계

| 계측 | 도구 | 수집 값 |
|---|---|---|
| 프레임 | `SceneInstrumentation` | frameTime, renderTime, animationsTime, drawCalls(`drawCallsCounter`) |
| GPU | `EngineInstrumentation` | gpuFrameTime (`EXT_disjoint_timer_query_webgl2` 지원 기기만), shaderCompilationTime |
| 메모리 | `performance.memory` (Chromium 전용, 비표준) | usedJSHeapSize |
| 씬 규모 | `scene.getActiveMeshes().length`, `scene.getTotalVertices()` | 활성 메시, 정점 |
| 로딩 | `performance.mark/measure` | 단계별 로딩 시간 |

- 결과는 **고정 시나리오**(정해진 카메라 경로 60초 자동 재생)로 측정해 빌드 간 비교.
- CI에서는 회귀 감지용 수치만 기록 (헤드리스 GPU는 실기기 대표성 없음).

## 4. 최적화 기법

### 드로우콜
- 동일 메시: `InstancedMesh` / `thinInstance`
- 정적 배경: 머티리얼 단위 `Mesh.MergeMeshes`
- 머티리얼 수 최소화: 텍스처 아틀라스, 공유 `PBRMaterial`
- 정적 씬: `scene.freezeActiveMeshes()`, `mesh.freezeWorldMatrix()`, `material.freeze()`

### 텍스처 메모리
- **KTX2 (Basis Universal)** + `KHR_texture_basisu` → GPU 압축 포맷으로 트랜스코딩 (PNG 대비 GPU 메모리 대폭 감소)
- 밉맵 필수, 해상도 상한은 02 문서 예산 적용
- 청크 이탈 시 `texture.dispose()` 로 즉시 해제

### 지오메트리
- GLB 압축: `EXT_meshopt_compression` 또는 `KHR_draco_mesh_compression` (디코더 WASM 비용 측정 후 택 1)
- LOD: `mesh.addLODLevel(distance, lowMesh)`

### CPU
- 고정 스텝 30Hz 시뮬레이션, AI 업데이트는 거리별 빈도 차등
- 매 프레임 객체 생성 금지 (Vector3 임시 객체 재사용 → GC 끊김 방지)

### 적응형 품질
- `SceneOptimizer` 또는 자체 컨트롤러: 프레임 시간 이동평균이 예산 초과 시 해상도 스케일 → 그림자 → 파티클 → 포스트프로세스 순으로 단계 하향
- 품질 프리셋 3종(Low/Medium/High), 사용자 수동 선택 우선

## 5. 번들/로딩

- `@babylonjs/core` 경로별 import (`@babylonjs/core/Meshes/mesh` 등)로 트리셰이킹
- Inspector는 동적 import, 개발 빌드 전용
- 에셋 해시 파일명 + 장기 캐시 헤더, 첫 씬 필수 에셋만 선로딩
