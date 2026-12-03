# LIVING CORE WEB — STEP 1 기술 검증 프로토타입

정식 게임 콘텐츠가 아닌 **기술 검증 전용** 독립 프로젝트다. 기존 프로젝트와 코드·저장소를 공유하지 않는다.

## 고정 버전 (package-lock.json에 lockfile 고정)

| 패키지 | 버전 |
|---|---|
| `@babylonjs/core`, `@babylonjs/loaders` | 9.38.1 |
| `vite` | 8.4.1 |
| `typescript` | 7.0.2 |
| `vitest` | 5.1.2 |
| `@types/node` | 22.20.7 |
| E2E 실행기 | 환경에 설치된 `playwright` 1.63.0 + Chromium 158.0.8127.36 (프로젝트 의존성 아님) |

Node 요구: `^20.19.0 || >=22.12.0` (Vite 8). 검증 환경 Node 22.23.5.

## 실행

```bash
cd living-core-web/step1-tech-spike
npm ci                      # lockfile 그대로 설치
npm run dev                 # 개발 서버, http://localhost:5173 (LAN 노출: --host)
npm run build               # tsc 타입검사 + 프로덕션 빌드 -> dist/
npm run preview             # dist/ 서빙, http://localhost:4173
npm run test:unit           # vitest 단위 테스트
node tests/e2e/run-e2e.cjs http://localhost:4173/            # 브라우저 검증 (preview 실행 중이어야 함)
node tests/e2e/run-e2e.cjs http://localhost:4173/ --only=T80 --soak=600   # 10분 장시간 실행
node tests/e2e/run-e2e-supplement.cjs http://localhost:4173/                 # 검증 보완 (패널, Hz 전환, 체크리스트 에뮬레이션)
E2E_OUT=tests/e2e/results/regression-x node tests/e2e/run-e2e.cjs http://localhost:4173/   # 원본 결과 파일을 덮어쓰지 않는 회귀 실행
```

## 검증 패널 (HUD `검증` 버튼, 빌드 0.2.0)

- **자동 테스트**: 시뮬레이션/캐릭터/주기 비교 시나리오 33종(`src/verify/scenarios.ts`, vitest와 동일 코드) + 실행 중 60↔30Hz 전환 측정 + 저장 자체 검사 13건
- **Android 조작 체크리스트** M1-M7b: 사용자가 동작하면 측정값으로 자동 판정, 미수행은 NOT TESTED, 수동 FAIL 표시 가능
- **저장**: Save / Load / Storage test 실행 기록
- **결과 보고**: Artifact `db` capability(`reports` 컬렉션)로 전송, 불가 시 JSON 복사
- 지표 정의: `docs/step1/07-metric-definitions.md`

Artifact 호스트용 단일 번들: `npx vite build --mode artifact && python3 scripts-make-artifact-page.py` -> `dist-artifact/`
(GLB를 base64 `.txt`로 변환해 함께 배포. 해당 호스트가 `.glb` 를 서빙하지 않기 때문)

## Android 실기기 접속 (같은 Wi-Fi)

1. PC에서 `npm run build && npm run preview` (`--host` 포함)
2. 출력된 `Network: http://<PC IP>:4173/` 주소를 Android Chrome에서 연다
3. HTTP LAN 주소는 **비보안 컨텍스트**라 `crypto.subtle` 이 없다 -> 내장 SHA-256 대체 구현으로 자동 전환됨 (HUD의 Storage test 로 확인)
4. 측정 결과: HUD `Report JSON` 버튼으로 JSON 다운로드

## URL 파라미터

| 파라미터 | 값 | 설명 |
|---|---|---|
| `hz` | 60 (기본) / 30 | 시뮬레이션 주기 |
| `stress` | 0-300 | 프레임마다 지정 ms 만큼 CPU 점유 (저사양 모사) |
| `dpr` | 기본 1.5 | 유효 DPR 상한 (렌더 해상도 제한) |
| `shadow` | 기본 2048 / 터치 기기 1024 | 그림자 맵 크기 |
| `touch=1` | | PC에서도 터치 UI 표시 |
| `autopilot=circle` | | 자동 이동 + 3초마다 점프 (장시간 테스트) |
| `hud=0` | | HUD 숨김 |

## 조작

- PC: `WASD` 또는 방향키 이동 (카메라 기준), `Space` 점프
- Android: 화면 왼쪽 절반 드래그 = 동적 조이스틱, 오른쪽 아래 `JUMP`

## 구조

```
src/core/      엔진 비의존 순수 TS (Babylon import 금지)
  loop.ts        고정 스텝 루프 (누적, 최대 프레임 시간 250ms, 프레임당 최대 스텝 60Hz=5 / 30Hz=3)
  input.ts       입력 버퍼 (엣지 입력 래치 -> 유실 방지)
  character.ts   키네마틱 캐릭터 (중력, 점프, 코요테 타임, 점프 버퍼, 착지, 벽 밀어내기, 단차 오르기)
  world.ts       검증용 지형 높이 함수 + 장애물 AABB
  sha256.ts      SHA-256 (Web Crypto, 비보안 컨텍스트용 대체 구현)
src/render/    Babylon.js 어댑터 (씬, 조명, 그림자, GLB, 쿼터뷰 카메라)
src/input/     키보드 / 터치(Pointer Events) 어댑터
src/save/      IndexedDB 저장소 + 브라우저 내 자체 검증
src/perf/      계측 (1초 샘플, 로딩 마크, 환경 정보)
tests/unit/    vitest
tests/e2e/     Playwright 스크립트 + results/ (측정 원본 JSON, 스크린샷)
```

## 저장소 격리

- IndexedDB DB 이름: `livingcore-web-step1-spike` (자체 검증용 `livingcore-web-step1-spike-selftest` 는 실행 후 삭제), 검증 상태 `livingcore-web-step1-spike-verify`
- `localStorage` 미사용. 다른 DB를 열거나 열거하지 않는다.

에셋 출처: [public/assets/models/ATTRIBUTION.md](public/assets/models/ATTRIBUTION.md)
