# 07. 성능 지표 정의

- 작성일: 2026-12-03
- 대상 빌드: `step1-spike-0.2.0` (`living-core-web/step1-tech-spike`)
- 근거 코드: `src/main.ts` (HUD, 샘플링), `src/perf/frameStats.ts` (프레임 링버퍼), `src/core/loop.ts` (고정 스텝), Babylon.js 9.38.1 `Instrumentation/sceneInstrumentation.js`

## 0. 측정 구간 한눈에 보기

한 렌더 프레임(브라우저 `requestAnimationFrame` 콜백 1회) 안의 순서와 각 지표가 덮는 구간:

```
rAF 콜백 시작 ─┬─ 입력 반영 ─ 고정 스텝 0-N회 ─ 보간 ─ scene.render() ─┬─ 콜백 종료 ── (GPU 실행, 합성, vsync 대기) ── 다음 rAF
               │                                      [scene.render CPU]  │
               └──────────────────── [CPU 루프 시간] ─────────────────────┘
               └──────────────────────────────── [프레임 간격] ──────────────────────────────────────────────┘
```

## 1. 지표별 정의

| 지표 | HUD 표기 | 정의 | 포함 | 제외 | 산출 방식 |
|---|---|---|---|---|---|
| **렌더 FPS** | `Render 119.6 FPS` | 최근 1초 동안 실행된 렌더 루프 콜백 수 ÷ 그 프레임들의 간격 합 | 실제로 화면 갱신을 요청한 모든 프레임 | 시뮬레이션 횟수 (별개 지표) | `FrameStats.window(1000).fps` |
| **프레임 간격** | `간격 p50 / p95 / max` | 연속한 두 렌더 루프 콜백 시작 시각의 차이 (ms) | CPU 작업, GPU 대기, 합성, vsync, 다른 탭/OS 개입 | - | `performance.now()` 차분, 최근 1초 백분위 |
| **CPU 루프 시간** | `CPU 루프 0.95ms` | **우리 렌더 루프 콜백의 시작부터 끝까지** 메인 스레드 경과 시간 평균 | 입력 반영, 고정 스텝 시뮬레이션, 보간, 카메라 추적, `scene.render()` 의 명령 제출 | GPU 실행 시간, 버퍼 교체/표시, vsync까지의 유휴 시간, HUD 갱신(1초 타이머) | `FrameStats` `cpuFrameMs` 최근 1초 평균 |
| **scene.render CPU** | `scene.render 0.66ms` | Babylon `SceneInstrumentation.frameTimeCounter.lastSecAverage`. `scene.render()` 시작(`onBeforeAnimationsObservable`)부터 끝(`onAfterRenderObservable`)까지 CPU 시간의 최근 1초 평균 | 애니메이션 평가, 활성 메시 선택, 그림자 맵 패스와 메인 패스의 WebGL 호출 제출 | 시뮬레이션 스텝, GPU 실행, 표시 | Babylon 소스 `sceneInstrumentation.js` 410-445행 확인 |
| **시뮬레이션 목표 주기** | `Sim 30Hz 목표` | 고정 스텝 크기의 역수 (60Hz = 16.67ms, 30Hz = 33.33ms) | - | - | `loop.config.hz` |
| **시뮬레이션 실측 주기** | `실측 30 step/s` | 최근 1초 동안 실제 실행된 고정 스텝 수 | - | 폐기된 시간(clamp, cap) | `loop.stats.steps` 1초 차분 |
| **cap / clamp** | `cap 0 clamp 0` | cap: 프레임당 최대 스텝(60Hz 5, 30Hz 3)에 도달해 잔여분을 폐기한 프레임 누적 수. clamp: 프레임 간격이 250ms를 넘어 초과분을 폐기한 프레임 누적 수 | - | - | `loop.stats.stepCapFrames`, `clampedFrames` |
| **드로우콜** | `draw 12` | 최근 프레임에서 WebGL draw 호출 수 (그림자 패스 포함) | 인스턴싱 원본 1개 = 1회 | - | `sceneInstr.drawCallsCounter.current` |
| **삼각형 수** | `tri 18,786` | 최근 프레임 활성 메시의 인덱스 수 ÷ 3 | 메인 카메라 기준 활성 메시 | 그림자 패스 중복 렌더 | `scene.getActiveIndices() / 3` |
| **힙** | `heap 51MB(근사)` | `performance.memory.usedJSHeapSize` (Chromium 전용 비표준 API) | JS 힙 | **GPU 메모리, 텍스처, WASM, 브라우저 프로세스 메모리** | Chromium은 플래그 없이 **버킷 단위로 양자화된 값**을 반환 (STEP 1 I7). 추세 판단용 근사값이며 장시간 측정은 CDP 정밀값 사용 |
| **GPU 프레임 시간** | `GPU 측정 불가` 또는 ms | `EXT_disjoint_timer_query_webgl2` 타이머 쿼리로 잰 GPU 실행 시간 (`EngineInstrumentation.gpuFrameTimeCounter`, ns → ms) | GPU에서 프레임 명령 실행 | - | 확장 미지원 시 "측정 불가". SwiftShader는 미지원 (STEP 1 I11). **Android Chrome 지원 여부: Information unavailable (실기기 결과로 확인 필요)** |
| **순간이동 수** | `순간이동 0` | 시뮬레이션 1스텝 이동량이 0.6m를 넘은 횟수 (명시적 teleport/load/리스폰 제외) | - | - | `TELEPORT_STEP_M = 0.6` (`src/verify/scenarios.ts`) |

## 2. 사용자 관측값 해석 (2026-12-03 보고, 이전 빌드 0.1.0 HUD)

| 관측값 | 0.1.0 HUD에서의 실제 의미 | 주의 |
|---|---|---|
| FPS 119.6 | `engine.getFps()` (Babylon 내부 프레임 간격 기반) | 120Hz 화면 갱신률과 일치 [추정]. 시뮬레이션 횟수와 무관 |
| Frame 0.66ms | **`scene.render()` CPU 시간만**. 프레임 전체 시간이나 GPU 시간이 아님 | 120fps의 프레임 예산 8.33ms 대비 CPU 제출 비용이 작다는 뜻일 뿐, GPU 부하는 알 수 없음 |
| Simulation 30Hz | 설정값(목표 주기). 0.1.0 HUD의 `N/s` 가 실측값 | 0.2.0부터 목표와 실측을 분리 표기 |
| Draw Calls 12 | 그림자 패스 포함 드로우콜 | PC 측정값(12-14)과 일치 |
| Triangles 18,786 | 활성 삼각형 | PC 모바일 에뮬레이션 값(18,786)과 동일 |
| Heap 51MB | 버킷 단위 근사값 | 정밀값 아님 |
| WebGL2 / Adreno 830 | `WEBGL_debug_renderer_info` 기반 렌더러 문자열 | Adreno 830 탑재 기기 모델명은 보고되지 않음 → **Information unavailable** |

위 값은 **화면 관측값**이며 독립 검증 결과로 사용하지 않는다. 0.2.0 검증 패널의 보고서(기기 정보 + 원시 측정값)가 수신되면 06 문서에 반영한다.

## 3. 측정 조건 기록 항목 (보고서 `env`)

User-Agent, UA Client Hints(모델, OS 버전, 브라우저 전체 버전: 교차 출처 프레임에서는 브라우저가 제공하지 않을 수 있음), GL 렌더러/벤더/버전, 하드웨어 스케일링 레벨(DPR 상한 1.5), 렌더 해상도, 그림자 맵 크기, 화면 방향, 화면/뷰포트 크기, `hardwareConcurrency`, `deviceMemory`, 보안 컨텍스트 여부, 텍스처 압축 지원(ASTC/ETC2/S3TC/BPTC), 타이머 쿼리 지원 여부.
