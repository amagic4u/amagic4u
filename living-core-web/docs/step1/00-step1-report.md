# LIVING CORE WEB — STEP 1 최종 보고

- 작성일: 2026-12-02
- 결론: **PC 데스크톱 Chromium 기준 기술 구조 검증 완료. Android 실기기 검증 0건 → STEP 2는 조건부 착수.**

## 결과물

| # | 요구 결과물 | 위치 | 상태 |
|---|---|---|---|
| 1 | 실행 가능한 검증 웹 프로젝트 | `living-core-web/step1-tech-spike/` | 완료 |
| 2 | PC 실행 방법 | [01-run-guide.md](01-run-guide.md) 2절 | 완료 |
| 3 | Android 브라우저 실행 링크 | https://claude.ai/artifact/KbXQbtf9zwLDafZMYMc5yx (비공개) + LAN 실행 방법 | 게시 완료 (Version 4, I14 수정 반영), **실기기 접속 NOT TESTED** |
| 4 | 테스트 결과 보고서 | [02-test-report.md](02-test-report.md) | 완료 |
| 5 | 성능 계측 결과 | [03-performance-results.md](03-performance-results.md) | 완료 (소프트웨어 GPU 기준) |
| 6 | 기술적 문제 및 해결 내역 | [04-issues-and-resolutions.md](04-issues-and-resolutions.md) | 19건 (해결 15, 부분 해결 1, 미해결 3) |
| 7 | STEP 2 착수 가능 여부 | [05-step2-readiness.md](05-step2-readiness.md) | 조건부 가능 |
| 8 | **검증 보완 (2026-12-03)** | [06-verification-supplement.md](06-verification-supplement.md), [07-metric-definitions.md](07-metric-definitions.md) | PC 보완 항목 PASS, Android 실기기 NOT TESTED (측정 도구 게시) |

## 보호 조치 확인

| 항목 | 결과 |
|---|---|
| STEP 0 문서 보존 | `living-core-web/docs/step0/` 변경 없음 (git diff 기준) |
| 기존 프로젝트 | 이 저장소에 존재하지 않음 (STEP 0 조사 결과). 접근·변경 없음 |
| 기존 저장 데이터 | 접근 없음. 전용 DB `livingcore-web-step1-spike` 만 사용, T52로 확인 |
| 별도 디렉터리 | `living-core-web/step1-tech-spike/` |
| 공개 GLB 라이선스 | Fox (CC0 + CC BY 4.0), Avocado (CC0). 출처·해시: `public/assets/models/ATTRIBUTION.md`, 화면 하단에 표기 |
| 금지 항목 | 정식 캐릭터·몬스터·지역 콘텐츠 제작 없음, 광고 SDK 없음 |

## 최종 판단

| 판단 항목 | 판정 |
|---|---|
| Babylon.js 채택 적합성 | **적합** (PC 기준) |
| PC 브라우저 호환성 | **부분 확인** (Chromium 158만. Firefox/Safari/Edge, 실제 GPU NOT TESTED) |
| Android 브라우저 호환성 | **판단 보류** (에뮬레이션만 통과, 실기기 0대) |
| GLB 에셋 파이프라인 적합성 | **적합, 압축 미검증** (무압축 GLB가 전송량 92%) |
| 60Hz 시뮬레이션 유지 가능성 | **CPU 측 가능** (sim 비용 약 1ms/s). 모바일 렌더 FPS는 실기기 확인 필요 |
| STEP 2 캐릭터 구현 진입 | **진입 가능**, 단 착수 첫 주에 Android 실기기 측정 필수 |
