# 03. 신규 웹 프로젝트 아키텍처 설계서

- 작성일: 2026-12-02
- 작업 디렉터리: `living-core-web/` (기존 프로젝트와 **물리적으로 분리**된 신규 디렉터리)
- 전제: 기존 프로젝트 미확보 상태의 설계. 게임 규칙(전투 공식, 성장 곡선)은 원본 확보 후 REFERENCE 추출로 확정한다.

---

## 1. 결론

- **Babylon.js 9.x + TypeScript + Vite** 단일 페이지 앱. 게임 로직은 **엔진 비의존 코어**(순수 TS)와 **Babylon 어댑터**로 분리한다.
- 루프는 **고정 스텝 시뮬레이션(30Hz) + 가변 렌더링**.
- 저장은 **IndexedDB 전용 DB 이름**으로 기존 버전과 분리하며, 원자적 슬롯 교체와 백업 슬롯을 둔다.

## 2. 기술 스택 (npm registry에서 2026-12-02 확인한 최신 버전)

| 패키지 | 확인 버전 | 용도 | 비고 |
|---|---|---|---|
| `@babylonjs/core` | 9.38.1 | 렌더링, 씬, 애니메이션 | ES 모듈 개별 import로 번들 축소 |
| `@babylonjs/loaders` | 9.38.1 | glTF/GLB 로더 | peer: `@babylonjs/core ^9.0.0` |
| `@babylonjs/gui` | 9.38.1 | HUD, 가상 조이스틱 | DOM UI와 병행 검토 |
| `@babylonjs/inspector` | 9.38.1 | 개발 빌드 전용 디버깅 | 프로덕션 번들 제외 |
| `@babylonjs/havok` | 1.3.14 | 물리 (선택) | WASM. 필요 시에만 도입 |
| `vite` | 8.4.1 | 빌드/개발 서버 | engines: Node `^20.19.0 \|\| >=22.12.0` |
| `typescript` | 7.0.2 | 타입 검사 | **[주의]** 7.x 메이저. STEP 1에서 Vite/ESLint 연동 확인 후 버전 고정 |
| `idb` | 8.0.4 | IndexedDB Promise 래퍼 | 선택. 직접 API 사용도 가능 |
| `vitest` | 5.1.2 | 단위 테스트 | 코어 로직 |
| `@playwright/test` | 1.65.2 | E2E, 모바일 에뮬레이션 | 실기기 대체 아님 |

- 렌더러: **WebGL 2.0 기본**. `WebGPUEngine`은 후순위 실험 대상 (Android 기기 편차 큼).
- 실행 환경 확인값: 이 세션 Node `v22.23.5` (Vite 8 요건 충족).

## 3. 디렉터리 구조

```
living-core-web/
├─ docs/step0/              # 본 설계 문서
├─ index.html
├─ vite.config.ts
├─ tsconfig.json
├─ public/
│  └─ assets/               # 변환 완료 GLB, KTX2, 오디오 (해시 파일명)
├─ asset-pipeline/          # 변환 스크립트 (FBX→GLB, PNG→KTX2). 원본은 읽기만 함
├─ src/
│  ├─ main.ts               # 부트스트랩: 기능 감지 → 엔진 생성 → 씬 진입
│  ├─ app/                  # 앱 수명주기, 씬 전환, 탭 가시성 처리
│  ├─ core/                 # 엔진 비의존 순수 TS (테스트 대상)
│  │  ├─ loop/              # 고정 스텝 누산기
│  │  ├─ ecs/               # 엔티티/컴포넌트 저장소 (경량)
│  │  ├─ combat/            # 데미지 계산, 히트 판정 데이터
│  │  ├─ progression/       # 경험치, 레벨, 스탯
│  │  ├─ world/             # 청크 좌표, 탐험 상태
│  │  └─ data/              # 데이터 테이블 스키마 + 검증
│  ├─ render/               # Babylon 어댑터
│  │  ├─ engine/            # Engine 생성, 컨텍스트 손실 복구
│  │  ├─ camera/
│  │  ├─ character/         # GLB 로딩, AnimationGroup 제어
│  │  ├─ terrain/
│  │  └─ fx/
│  ├─ input/                # 키보드/마우스/터치/게임패드 → 액션 매핑
│  ├─ save/                 # IndexedDB 저장소, 마이그레이션
│  ├─ ui/                   # HUD, 메뉴
│  └─ perf/                 # 계측, 품질 자동 조정
└─ tests/
   ├─ unit/                 # vitest (core/, save/)
   └─ e2e/                  # playwright
```

**의존 방향 규칙**: `core/` 는 `@babylonjs/*` 를 import 하지 않는다. `render/`, `input/`, `save/` 가 `core/` 를 참조한다. ESLint `no-restricted-imports` 로 강제.

## 4. 게임 루프

| 단계 | 설계 |
|---|---|
| 구동 | `engine.runRenderLoop()` 1개만 사용 |
| 시뮬레이션 | 고정 스텝 `dt = 1/30초`, 누산기 방식. 프레임당 최대 5스텝 (초과분 폐기 → 스파이럴 방지) |
| 렌더링 | 매 프레임, 이전/현재 시뮬레이션 상태를 `alpha` 로 보간 |
| 일시정지 | `document.visibilitychange` hidden 시 누산기 리셋 + 시뮬레이션 정지 + 오디오 suspend |
| 결정성 | 전투 난수는 시드 고정 PRNG (재현 테스트 가능) |

## 5. 입력 시스템

- **3계층**: 장치 어댑터 → 액션 매퍼 → 게임 액션(`Move(x,y)`, `Attack`, `Dodge`, `Interact`, `CameraOrbit(dx,dy)`, `Zoom(d)`)
- 장치 어댑터는 **Pointer Events** 기반으로 마우스/터치/펜 통합.

| 장치 | 이동 | 카메라 | 공격/스킬 |
|---|---|---|---|
| PC 키보드+마우스 | WASD | 우클릭 드래그 회전, 휠 줌 | 좌클릭, 숫자키 |
| Android 터치 | 화면 좌측 하단 **동적 가상 조이스틱** | 화면 우측 드래그 | 우측 하단 버튼 |
| 게임패드 (선택) | 좌스틱 | 우스틱 | 버튼 |

- 터치 충돌 방지: 캔버스 `touch-action: none`, 멀티터치는 `pointerId` 별 소유권 할당 (조이스틱 영역에서 시작한 포인터는 끝날 때까지 조이스틱 소유).

## 6. 3D 카메라

- 기본: `ArcRotateCamera` 를 3인칭 추적용으로 사용 (타깃 = 플레이어 루트 노드, 보간 추적).
- 벽 관통 방지: 타깃→카메라 레이캐스트, 충돌 시 반경 축소.
- 모바일: 기본 반경을 PC보다 크게, 회전 감도 별도 설정.
- 미리보기/디버그: `FreeCamera` 토글 (개발 빌드 전용).

## 7. 캐릭터 시스템

| 요소 | 설계 |
|---|---|
| 로딩 | `LoadAssetContainerAsync` 로 GLB를 `AssetContainer` 에 1회 로드 → `instantiateModelsToScene()` 로 복제 |
| 애니메이션 | glTF 클립 → `AnimationGroup`. 상태 머신(Idle/Move/Attack/Hit/Dead)이 그룹 전환, 가중치 블렌딩 |
| 클립 이름 규약 | `idle`, `walk`, `run`, `attack_01`, `hit`, `die` 소문자 고정. 원본 이름은 매핑 테이블로 변환 |
| 몬스터 대량 표시 | 동일 메시는 인스턴싱. 스키닝 대량 시 **애니메이션 프레임 베이크(Baked Vertex Animation)** 검토 |
| 데이터 분리 | 스탯·AI 파라미터는 `core/data` JSON, 비주얼은 `render/character` |

## 8. 전투 시스템

- 판정: 공격 애니메이션의 **이벤트 프레임**에서 히트박스(구/캡슐) 생성 → `core/combat` 에서 거리·각도 판정. 물리 엔진 비의존.
- 데미지 공식, 크리티컬, 속성 상성: **원본 확보 후 REFERENCE 추출로 확정** (현재 미정).
- 히트스톱, 넉백: 시뮬레이션 스텝 단위로 처리 (프레임레이트 무관).

## 9. 지형과 탐험

| 항목 | 설계 |
|---|---|
| 월드 분할 | 고정 크기 청크 (예: 64m x 64m [추정]) |
| 스트리밍 | 플레이어 주변 3x3 청크 유지, 이탈 청크 `dispose()` |
| 지형 메시 | 하이트맵 기반 또는 GLB 블록. LOD 2단계 |
| 정적 오브젝트 | `thinInstance` 로 나무·바위 대량 배치, `freezeWorldMatrix()` |
| 탐험 상태 | 방문 청크 비트셋, 발견 지점 ID 목록 → 저장 대상 |

## 10. 성장 시스템

- `core/progression`: 경험치 테이블, 레벨업 스탯 증가, 장비 슬롯.
- 수치 테이블은 JSON + 로드 시 스키마 검증 (잘못된 데이터는 기동 실패로 즉시 노출).
- 곡선 값은 원본 확보 후 결정.

## 11. 저장 시스템

| 항목 | 설계 |
|---|---|
| 저장소 | IndexedDB, DB 이름 **`livingcore-web-preview`** (기존 버전 DB 이름과 충돌 여부는 원본 확보 후 검증) |
| 분리 수준 1 (권장) | **별도 오리진**(별도 서브도메인/포트)에 배포 → 브라우저가 저장소를 완전히 분리 |
| 분리 수준 2 | 동일 오리진일 경우 DB 이름·`localStorage` 키 접두사 `lcwp:` 로 논리 분리. 기존 키는 **읽기·쓰기 모두 금지** |
| Object Store | `slots` (keyPath `slotId`), `meta` (스키마 버전, 마지막 정상 슬롯) |
| 원자성 | 저장 1회 = readwrite 트랜잭션 1개. `slot_N` 기록 성공 후 `meta.lastGood` 갱신을 **같은 트랜잭션**에서 수행 |
| 백업 | 슬롯마다 직전 정상본 1개 유지 (`slot_N_prev`) |
| 무결성 | 페이로드 + `schemaVersion` + `savedAt` + SHA-256 체크섬(`crypto.subtle.digest`) |
| 마이그레이션 | `schemaVersion` 별 순수 함수 체인. 실패 시 원본 슬롯 보존, 신규 슬롯에 기록하지 않음 |
| 영속성 요청 | `navigator.storage.persist()` 호출 결과 기록 (거부 시 UI 경고) |
| 내보내기 | JSON 파일 다운로드/가져오기 (IndexedDB 소실 대비 수동 백업) |
| 저장 시점 | 체크포인트, 메뉴 진입, `visibilitychange` hidden 직후 (best-effort) |

저장 레코드 형태 (설계 사양):

```json
{
  "slotId": "slot_1",
  "schemaVersion": 1,
  "savedAt": "2026-12-02T00:00:00.000Z",
  "checksum": "sha256-hex",
  "payload": { "player": {}, "progression": {}, "world": {}, "inventory": {} }
}
```

## 12. PC/Android 입력 대응

- 기동 시 `matchMedia('(pointer: coarse)')` 와 실제 첫 입력 장치로 UI 모드 결정, **런타임 전환 허용** (터치 노트북, 블루투스 키보드 연결 Android).
- 상세: [04-compatibility-review.md](04-compatibility-review.md)

## 13. 성능 측정 체계

- `EngineInstrumentation`(GPU 프레임 시간, 셰이더 컴파일 시간), `SceneInstrumentation`(프레임/렌더/애니메이션 시간, 드로우콜) 사용.
- 개발 빌드 오버레이 + `?perf=1` 쿼리로 프로덕션에서도 활성화, 결과 JSON 다운로드.
- 상세: [05-performance-strategy.md](05-performance-strategy.md)
