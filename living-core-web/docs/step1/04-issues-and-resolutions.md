# 04. 기술적 문제 및 해결 내역

STEP 1 수행 중 실제로 발생한 문제만 기록한다.

| # | 문제 | 증상 / 근거 | 원인 | 해결 | 상태 |
|---|---|---|---|---|---|
| I1 | 번들 과대 | `import ... from "@babylonjs/core"` 사용 시 메인 청크 **7,597 KB (gzip 1,684 KB)** | 루트 진입점이 엔진 전체를 포함 | 경로별 import (`@babylonjs/core/Meshes/Builders/boxBuilder` 등)로 전환 → **2,618 KB (gzip 649 KB)**, 셰이더는 지연 청크로 분리 | 해결 |
| I2 | 경로별 import 후 기동 실패 | `TypeError: this.engine.captureGPUFrameTime is not a function` | 경로별 import는 엔진 확장을 자동 등록하지 않음 | `import "@babylonjs/core/Engines/Extensions/engine.query"` 추가 + 설정부 try/catch | 해결 |
| I3 | Artifact 호스트가 `.glb` 거부 | 게시 오류: `model/gltf-binary` 미지원 형식 | 호스트 서빙 형식 제한 | artifact 빌드 전용으로 GLB→base64 `.txt` 변환, 브라우저에서 `data:` URL로 디코드 후 `LoadAssetContainerAsync(bytes, scene, { pluginExtension: ".glb" })` | 해결 (일반 호스팅은 `.glb` 그대로) |
| I4 | Avocado 텍스처가 `scene.textures` 에 없음 | 텍스처 검사 FAIL (T04 1차) | `instantiateModelsToScene` 는 컨테이너 텍스처를 씬 목록에 등록하지 않음. **렌더링은 정상** | 검사 기준을 머티리얼 슬롯(`albedoTexture`, `metallicTexture`, `bumpTexture`)과 `isReady()` 로 변경 | 해결 (테스트 기준 오류) |
| I5 | 단위 테스트 2건 실패 | 플랫폼 착지, 0.3m 단차 오르기 | 테스트 설계 오류: 1초간 이동해 4m 플랫폼을 지나쳐 낙하 / 장애물 높이가 "발자국 내 최고 지형 + h" 기준이라 진입 지점에서는 0.35m 초과 | 이동 시간 단축, 단차 테스트는 진입 지점 기준 상승 높이를 지정한 별도 장애물 사용 (0.3m 통과, 0.5m 차단 두 경우 모두 검증) | 해결 |
| I6 | 비보안 컨텍스트에서 Web Crypto 없음 | `http://<LAN IP>` 접속 시 `crypto.subtle === undefined` | 브라우저 보안 정책 (Android 실기기 LAN 테스트에 직접 영향) | 순수 TS SHA-256 대체 구현 + FIPS 180-4 벡터 및 `node:crypto` 대조 테스트. `http://192.0.2.2:4173` 에서 `backend=fallback` 으로 저장 검증 13/13 통과 | 해결 |
| I7 | 힙 측정값 고정 | `performance.memory` 가 23.4/31.6MB에서 변하지 않음 | Chromium은 `--enable-precise-memory-info` 없이 버킷 단위 값을 반환 | 장시간 테스트는 CDP `Performance.getMetrics` 의 `JSHeapUsedSize` 사용 + 매 샘플 전 GC 강제 | 해결 (HUD 값은 참고용으로만) |
| I8 | 전송량 과대 측정 | Playwright `response.body()` 합계 18.47MB | 압축 해제 후 본문 합산 | CDP `Network.loadingFinished.encodedDataLength` 로 재측정 → **8.61MB** | 해결 |
| I9 | 헤드리스 탭 전환 재현 불가 | 다른 탭을 앞으로 가져와도 `visibilityState` 가 `visible` 유지 | 헤드리스 Chromium 특성 | `visibilityState` 재정의 + `visibilitychange` 이벤트 발송으로 처리 로직만 검증, 결과에 "(emulated event)" 명시 | 부분 해결 (실제 탭 전환은 NOT TESTED) |
| I10 | 렌더링 FPS 측정 불가 | 1280x720에서 3.7-5.2 FPS | 컨테이너에 GPU 없음, SwiftShader 소프트웨어 렌더링. CPU 측 프레임 시간은 1.6-3.4ms | 실기기 측정 절차를 01 문서 3절에 정리 | **미해결** (실기기 필요) |
| I11 | GPU 프레임 시간 미수집 | `caps.timerQuery = false` | SwiftShader가 `EXT_disjoint_timer_query_webgl2` 미지원 | 실기기에서 재확인 | 미해결 |
| I13 | 라이선스 표기 추가 후 캔버스 클릭 차단 (회귀) | 최종 E2E에서 `page.click('#renderCanvas')` 30초 타임아웃, `.credits subtree intercepts pointer events`. 이후 브라우저 미종료로 테스트 프로세스 정지 | HUD 안에 표기를 넣어 640x360에서 HUD가 화면 중앙까지 확장 | 표기를 HUD 밖 하단 중앙 `pointer-events: none` 으로 이동, JUMP 버튼을 표기 위로 이동, 테스트 러너에 강제 종료 처리 추가 | 해결 |
| I14 | **Artifact 링크에서 모델 로딩 실패** (사용자 보고 "에러가 나는데?", 2026-12-03) | 실제 Artifact 뷰어 환경에서 프레임 내부 점검: `fetch('data:application/octet-stream;base64,...')` → `TypeError: Failed to fetch`. 같은 프레임에서 `.b64.txt` fetch, blob URL 이미지, IndexedDB, Web Crypto는 정상 | Artifact 샌드박스 CSP가 `data:` URL fetch(connect-src)를 차단. I3 우회책이 이 경로에 의존. STEP 1 E2E는 일반 호스팅(`.glb`) 빌드만 검증해 누락 | `src/core/base64.ts` 신설: `Uint8Array.fromBase64` (지원 시) 또는 1M 문자 단위 `atob` 디코드. `scene.ts` 에서 `fetch(data:)` 제거. 단위 테스트 4건 추가 (RFC 4648 벡터, 오류 입력, Fox.glb SHA-256 왕복, 청크 경계). `data:` fetch를 차단하는 CSP 로컬 서버 + WebGL2에서 artifact 빌드 기동: Fox/Avocado 로딩, 텍스처 `ready=true`, 오류 0. Artifact 재게시 (Version 4) | 해결 (실제 claude.ai 화면의 3D 렌더링은 점검 환경 WebGL 비활성으로 **미확인**) |
| I15 | **시뮬레이션 주기에 따라 물리량이 달라짐** (보완 검증 중 발견) | semi-implicit Euler(`v += g·dt; y += v·dt`)는 정점이 이론값보다 약 `v0·dt/2` 낮음: 60Hz 약 -0.075m, 30Hz 약 -0.15m. 기존 T13 상승 1.53m (이론 1.62m) | 적분 방식의 이산화 오차 | 수직: 등가속도 정확해 `y += v0·dt + g·dt²/2`. 수평: 스텝 평균 속도(사다리꼴). 결과: 정점 30Hz·60Hz 모두 1.6194m, 체공 0.7333s, 측정 중력 -25.0000 (H01-H05). 회귀 T13 상승 1.613m | 해결 |
| I16 | `Report JSON` 버튼이 Artifact에서 동작 안 함 | 다운로드(`a[download]`)는 Artifact 샌드박스에서 차단 (STEP 1 조사 시 확인한 문서 기준) | 샌드박스 정책 | 검증 패널의 **결과 전송**(Artifact `db` capability, 컬렉션 `reports`) + **JSON 복사**(클립보드 불가 시 텍스트 상자 선택)로 대체. 버튼은 `검증`으로 교체 | 해결 (실제 Artifact 화면에서의 전송 동작은 미확인) |
| I17 | 60/30Hz 버튼이 페이지 새로고침 방식 | `location.href` 에 `?hz=` 를 붙여 재로딩 → 캐릭터 상태 초기화, 같은 상태에서 비교 불가 | 초기 설계 | `FixedStepLoop.reconfigure()` 로 실행 중 전환. 잔여 누적 시간은 폐기(최대 1 스텝), 보간 기준을 현재 상태로 맞춰 역방향 점프 방지. L05, R01, P10으로 확인 | 해결 |
| I18 | 보완 E2E 첫 실행 4건 FAIL | P10 (60Hz 실측 51 step/s), P21 (정규식 불일치), M3/M4 (판정 없음) | **모두 테스트 설계 오류**: P10은 에셋 로딩 직후 끊김 구간을 측정. P21은 이스케이프된 문자열에 정규식 불일치 (위치는 정상 복원). M3은 CDP `touchEnd` 가 남은 손가락까지 모두 떼는 의미라 조이스틱이 해제됨. M4는 소프트웨어 렌더링에서 CDP 터치 1회 약 500ms가 걸려 "2초 내 8회" 조건 미충족 | P10: 에셋 로딩 완료 후 측정. P21: 정규식 수정. M3: 한 손가락만 떼기는 `touchMove` 로 남은 손가락만 전달. M4: `dpr=0.5` 로 렌더 부하를 낮추고 대기 제거. 재실행 FAIL 0. 앱 코드 변경 없음 | 해결 |
| I19 | C10 기대값 계산 오류 | 연타 3초 기대 점프 수를 `floor(3/0.72)=4` 로 계산, 실제 5회. 허용 오차 ±1이 오류를 가려 PASS | 기대값 공식 오류 (t=0 첫 점프 누락) | `ceil(3/0.72)=5` 로 수정하고 허용 오차 제거 (정확히 5회) | 해결 |
| I12 | 대용량 GLB | Avocado.glb 7.9MB가 전송량의 92% | 원본 텍스처가 PNG 무압축 | STEP 2에서 KTX2(Basis) 및 meshopt 압축 파이프라인 검증 필요 | 미해결 (STEP 2 과제) |
