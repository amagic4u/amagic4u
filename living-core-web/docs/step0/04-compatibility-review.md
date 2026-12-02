# 04. PC/Android 호환성 검토서

- 작성일: 2026-12-02
- 상태: **문서 검토만 수행. 실기기 테스트 0건.** 아래 모든 항목은 PASS/FAIL 판정 전 상태(`미검증`)다.

---

## 1. 결론

- 최소 요구: **WebGL 2.0 지원 브라우저**. 미지원 시 진입 차단 + 안내 화면 (WebGL 1 폴백은 범위 외).
- Android는 **Chrome 최신 안정판**을 1순위로 지원. 삼성 인터넷, Firefox Android는 2순위.
- 실기기 매트릭스 측정은 STEP 1 첫 마일스톤에서 수행한다.

## 2. 지원 대상 매트릭스 (목표, 미검증)

| 등급 | 플랫폼 | 브라우저 | 목표 FPS | 상태 |
|---|---|---|---|---|
| T1 | Windows 10/11 PC | Chrome, Edge 최신 | 60 | 미검증 |
| T1 | Android 12 이상, 중급 GPU [추정] | Chrome 최신 | 30 | 미검증 |
| T2 | macOS | Chrome, Safari 최신 | 60 | 미검증 |
| T2 | Android | 삼성 인터넷, Firefox | 30 | 미검증 |
| T3 | Android 저사양 | Chrome | 30 (저품질 프리셋) | 미검증 |
| 범위 외 | iOS Safari | - | - | 요구사항 미포함 |

> 실기기 모델명은 보유 기기 확인 후 기입한다. 임의 모델명은 기재하지 않음.

## 3. 기동 시 기능 감지 항목

| 항목 | 감지 방법 | 미지원 시 처리 |
|---|---|---|
| WebGL 2.0 | `canvas.getContext('webgl2')` 성공 여부 | 진입 차단 |
| 텍스처 압축 | `engine.getCaps()` 의 `astc`, `etc2`, `s3tc`, `bptc` | KTX2(Basis) 트랜스코딩 대상 자동 선택 |
| 최대 텍스처 크기 | `getCaps().maxTextureSize` | 2048 미만이면 저품질 프리셋 |
| 부동소수 렌더 타깃 | `getCaps().textureFloatRender`, `textureHalfFloatRender` | 포스트프로세스 축소 |
| IndexedDB | `indexedDB.open` 시험 호출 | 세션 한정 모드 + 내보내기 권장 경고 |
| 저장 용량 | `navigator.storage.estimate()` | 여유 부족 경고 |
| 디바이스 메모리 | `navigator.deviceMemory` (Chromium 계열만, 값 상한 존재) | 값 없으면 중간 프리셋 |

## 4. 입력 호환성

| 이슈 | 대응 |
|---|---|
| 브라우저 기본 제스처(스크롤, 핀치 줌, 당겨서 새로고침) | 캔버스 `touch-action: none`, `overscroll-behavior: none`, viewport `user-scalable=no` |
| 롱프레스 컨텍스트 메뉴/텍스트 선택 | `contextmenu` 이벤트 차단, `user-select: none`, `-webkit-touch-callout: none` |
| 멀티터치 (이동+카메라 동시) | `pointerId` 소유권 테이블 |
| 시스템 뒤로가기 제스처 | 화면 가장자리 데드존 확보, `history` 상태로 메뉴 닫기 처리 |
| 화면 회전 | 가로 고정 권장. `screen.orientation.lock` 은 전체화면에서만 동작 → 실패 시 회전 안내 |
| 전체화면 | 사용자 제스처 안에서 `requestFullscreen()` |
| 노치/컷아웃 | `viewport-fit=cover` + `env(safe-area-inset-*)` 로 HUD 배치 |

## 5. 렌더링 호환성

| 이슈 | 대응 |
|---|---|
| 고 DPR (Android 2.5-4) | `engine.setHardwareScalingLevel()` 로 내부 해상도 제한 (예: 유효 DPR 1.5 상한 [추정]) |
| 셰이더 정밀도 | 모바일 `mediump` 오차 → 큰 월드 좌표에서 떨림. 플로팅 오리진(원점 재설정) 검토 |
| 셰이더 컴파일 끊김 | 로딩 화면에서 주요 머티리얼 사전 컴파일 (`forceCompilationAsync`) |
| WebGL 컨텍스트 손실 | `engine.onContextLostObservable` / `onContextRestoredObservable` 처리, 복원 실패 시 저장 후 재시작 안내 |
| 오디오 자동재생 정책 | 첫 사용자 입력에서 오디오 엔진 unlock |

## 6. 검증 계획 (STEP 1에서 수행)

1. Playwright 모바일 에뮬레이션: 레이아웃·입력 이벤트 흐름만 확인 (GPU 성능 판정에 사용 금지).
2. 실기기: Chrome 원격 디버깅(`chrome://inspect`)으로 FPS, 메모리, 콘솔 오류 수집.
3. 결과는 `docs/step1/compat-results.md` 에 기기·브라우저 버전·측정값·PASS/FAIL로 기록.
