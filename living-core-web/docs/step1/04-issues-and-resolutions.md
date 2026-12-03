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
| I12 | 대용량 GLB | Avocado.glb 7.9MB가 전송량의 92% | 원본 텍스처가 PNG 무압축 | STEP 2에서 KTX2(Basis) 및 meshopt 압축 파이프라인 검증 필요 | 미해결 (STEP 2 과제) |
