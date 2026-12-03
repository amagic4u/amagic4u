# 02. 테스트 결과 보고서

- 실행일: 2026-12-02
- 대상: `living-core-web/step1-tech-spike` 최종 빌드 (Babylon.js 9.38.1, Vite 8.4.1, TypeScript 7.0.2)
- 환경: Ubuntu 24.04 컨테이너, Headless Chromium 158.0.8127.36, **SwiftShader 소프트웨어 GPU** (상세: 03 문서 0절)
- 원본 근거: `step1-tech-spike/tests/e2e/results/` (`e2e-results.json` = 최종 통합 실행, 그 외 개별 실행 파일)

> 2026-12-03 검증 보완 결과(빌드 0.2.0)는 [06-verification-supplement.md](06-verification-supplement.md)에 있다. 이 문서의 아래 내용은 STEP 1 최초 결과(빌드 0.1.0)로 보존한다. 단, 단위 테스트 집계는 I14 시점(36건) 기준이다.

## 판정 기준

| 표기 | 의미 |
|---|---|
| **PASS** | 이 환경에서 자동 테스트로 실제 확인 |
| **PASS (emulated)** | 브라우저 에뮬레이션(모바일 터치 또는 visibility 이벤트)으로 확인. 실기기 동작 보장 아님 |
| **FAIL** | 실패 |
| **NOT TESTED** | 수행하지 않음. **Android 실기기 항목은 전부 여기에 해당** |

## 집계

| 구분 | PASS | PASS (emulated) | FAIL | NOT TESTED |
|---|---|---|---|---|
| 단위 테스트 (vitest) | 36 (I14 base64 4건 포함) | 0 | 0 | 0 |
| 브라우저 E2E 최종 통합 실행 (38건) | 33 | 4 (터치 T30-T32, visibility T40) | **1 (T41, 판정 기준 결함, 아래 참조)** | 0 |
| 장시간 실행 (별도) | 1 | 0 | 0 | 0 |
| Android 실기기 | 0 | 0 | 0 | **전 항목** |

---

## A. 프로젝트 기반

| ID | 항목 | 판정 | 근거 |
|---|---|---|---|
| A1 | TypeScript 타입검사 (`strict`) | PASS | `tsc --noEmit` 오류 0 (TS 7.0.2) |
| A2 | Babylon.js 기동 | PASS | T01 |
| A3 | Vite 개발 서버 | PASS | `dev-server-check.json`: ready, WebGL2, 클립 3개, 오류 0 |
| A4 | 프로덕션 빌드 | PASS | `npm run build` 성공. 메인 청크 2,618KB (gzip 649KB) |
| A5 | WebGL 2.0 컨텍스트 | PASS | T01: `webGLVersion: 2`, `WebGL 2.0 (OpenGL ES 3.0 Chromium)` |
| A6 | lockfile 버전 고정 | PASS | `package-lock.json` + `--save-exact`. `npm ci` 재설치 후 빌드·단위 테스트 재통과 |
| A7 | WebGL 2.0 미지원 시 진입 차단 | NOT TESTED | 코드만 존재 (`hasWebGL2()`). 미지원 브라우저 없음 |

## B. 3D 렌더링

| ID | 항목 | 판정 | 근거 |
|---|---|---|---|
| T02 | GLB 모델 로딩 | PASS | Fox (스킨 24 joints, 클립 Survey/Walk/Run), Avocado 6 인스턴스 |
| T03 | PBR 재질 | PASS | `PBRMaterial` 5종 (지형, 벽, 플랫폼, Fox, Avocado) |
| T04 | 텍스처 | PASS | Avocado base color / metallic-roughness / normal, Fox base color, 런타임 DynamicTexture 모두 `isReady()=true` |
| T05 | 조명 및 그림자 | PASS | Hemispheric + Directional, PCF 그림자, 캐스터 16 |
| T06 | 스켈레탈 애니메이션 재생 | PASS | 정지 시 `Survey` 재생 |
| B1 | 지형과 장애물 | PASS | 높이 함수 지형 (80x80 subdiv), 장애물 10 (인스턴싱). T15/T16에서 충돌·추종 확인 |
| B2 | 쿼터뷰 카메라 | PASS | T17: 고정 방위각 -135도, 앙각 고정, 추적 오차 0 |
| B3 | 시각적 렌더링 결과 | PASS (육안) | 스크린샷 `pc-1280x720.png`, `mobile-emulated-pixel7.png` 확인 |

## C. 캐릭터 조작

| ID | 항목 | 판정 | 근거 |
|---|---|---|---|
| T10 | 키보드 이동 | PASS | W 1.5초 → 9.03m, 카메라 전방과 내적 1.0 |
| T11 | 방향 전환 (이동 방향 바라보기) | PASS | yaw 0.7854 (기대 0.7854) |
| T12 | 방향 변경 | PASS | D 입력 후 yaw 2.3562 (기대 2.3562) |
| T13 | 점프와 중력 | PASS | 상승 1.53m (이론 정점 1.62m, 샘플링 간격 차이) |
| T14 | 착지 판정 | PASS | landings +1, grounded, 높이 오차 0 |
| T15 | 지형/장애물 충돌 | PASS | 벽으로 2초 밀기: x=12.8 (벽면-반경), 최대 침투 7e-16m |
| T16 | 지형 추종 | PASS | 언덕 보행 25샘플 모두 접지, 높이 오차 0 |
| T17 | 카메라 추적 | PASS | 정지 1.5초 후 XZ 오차 0 |
| U1 | 단차 0.3m 오르기 / 0.5m 차단 | PASS | 단위 테스트 |
| U2 | 점프 버퍼, 코요테 타임 | PASS (점프 버퍼만) | 단위 테스트 "buffered jump". **코요테 타임 전용 테스트 없음 → NOT TESTED** |
| U3 | 결정성 (동일 입력 → 동일 결과) | PASS | 단위 테스트 500스텝 |
| T30 | 터치 조이스틱 | PASS (emulated) | Pixel 7 에뮬레이션, CDP 터치: 위로 드래그 → 전방 8.66m |
| T31 | 멀티터치 (이동 중 점프) | PASS (emulated) | 동시 포인터 2, 점프 1회 |
| T32 | 제스처로 인한 스크롤/줌 없음 | PASS (emulated) | scrollY 0, visualViewport.scale 1 |
| C1 | **Android 실기기 터치 조작** | **NOT TESTED** | 실기기 없음 |
| C2 | Android 시스템 뒤로가기 제스처, 화면 회전 | NOT TESTED | 미구현 + 실기기 없음 |

## D. 게임 루프

| ID | 항목 | 판정 | 근거 |
|---|---|---|---|
| D1 | Delta time 누적 | PASS | 단위: 144fps/60fps 렌더에서 정확히 60/30 스텝 |
| D2 | 최대 누적 시간 제한 (250ms) | PASS | 단위: 5000ms 입력 → clamp 1회, 4,900ms 이상 폐기 |
| D3 | 프레임 급락 시 누적 폭주 방지 | PASS | T61 + 단위 (5fps 50프레임 동안 프레임당 5스텝 이하) |
| T60 | 60Hz 실시간 유지 | PASS | 15.9fps에서 59.9 steps/s. 10.7fps 이하는 설계대로 슬로모션 |
| T20 | 입력 유실 방지 | PASS | 약 13fps에서 한 태스크 안의 press+release → 점프 1회, presses == consumed |
| T40 | 탭 비활성화 처리 | PASS (emulated) | 숨김 중 스텝 0, 입력 해제, 자동 저장 |
| T41 | 탭 복귀 처리 | **FAIL → 재검증 PASS (emulated)** | 최초 기준 "전 구간 cap 0회"가 FAIL (`stepCapFramesDelta: 1`). 대조 측정에서 탭 전환 없이도 cap이 발동함을 확인 → 기준 결함. 복귀 후 3프레임 기준으로 3회 재실행 모두 cap 0 (`T41-revalidation.md`). **통합 결과 파일에는 FAIL로 남아 있음** |
| T42 | WebGL 컨텍스트 손실/복구 | PASS | `WEBGL_lose_context` 손실 → 복원 → 42프레임 추가 렌더, 오류 0 |
| D4 | 실제 브라우저 탭 전환 | NOT TESTED | 헤드리스에서는 다른 탭 전면화 시에도 `visible` 유지 |
| D5 | 30Hz 대안 비교 계측 | PASS | 03 문서 3절 (60/30Hz x 부하 4단계) |

## E. 성능 계측

| ID | 항목 | 판정 | 근거 |
|---|---|---|---|
| E1 | FPS | PASS (수집) | 값은 소프트웨어 GPU 기준 |
| E2 | 프레임 시간 | PASS (수집) | SceneInstrumentation |
| E3 | 드로우콜 | PASS | 12-14 |
| E4 | 삼각형 수 | PASS | 18,786-20,186 |
| E5 | 메모리 | PASS (수집) | HUD는 버킷값, 장시간 테스트는 CDP 정밀값 |
| E6 | 초기 로딩 시간 | PASS | 3단계 네트워크 조건 |
| T80 | 장시간 실행 성능 변화 | PASS | 10분: GC 후 힙 +1.04MB (증가 둔화), DOM 불변, 프레임 시간 악화 없음 |
| E7 | 측정 환경·브라우저 버전 기록 | PASS | 보고서 JSON `env` 필드 |
| E8 | **Android 실기기 성능** | **NOT TESTED** | |
| E9 | GPU 프레임 시간 | NOT TESTED | timerQuery 미지원 환경 |

## F. 저장 검증 (IndexedDB, 실제 Chromium IndexedDB 사용)

| ID | 항목 | 판정 | 근거 |
|---|---|---|---|
| T50.1 | 저장 및 읽기 | PASS | |
| T50.3 | 스키마 버전 | PASS | `schemaVersion=2` 저장 |
| T50.8 | 스키마 마이그레이션 v1 → v2 | PASS | |
| T50.9 | 미래 스키마 거부 + 원본 보존 | PASS | |
| T50.0 | 체크섬 (Web Crypto = 대체 구현) | PASS | 보안 컨텍스트에서 webcrypto, `http://192.0.2.2` 에서 fallback |
| T50.7 | 체크섬 불일치 감지 → 마지막 정상본 복구 | PASS | 손상본은 quarantine 이동 (삭제 안 함) |
| T50.2 | 마지막 정상본 백업 | PASS | |
| T50.6 | 저장 실패 복구 (재시도) | PASS | 1차 abort → 2차 성공 |
| T50.4 | 트랜잭션 원자성 (abort) | PASS | 슬롯·백업 체크섬 불변 |
| T50.5 | 트랜잭션 원자성 (쓰기 중 오류) | PASS | DataCloneError → 롤백 |
| T50.10 | 백업 없는 손상 → 오류 반환, 레코드 보존 | PASS | |
| F1 | 체크섬을 트랜잭션 시작 전 계산 | PASS (코드 + 동작) | `saveStore.ts` `saveOnce()` 1-2단계에서 await 완료 후 트랜잭션 생성. 트랜잭션 내부 비-IDB await 없음 |
| T51 | 새로고침 후 유지 | PASS | |
| T52 | 저장 공간 격리 | PASS | DB 목록 = `livingcore-web-step1-spike` 만, localStorage 0 |
| F2 | 실제 용량 초과 (`QuotaExceededError`) | NOT TESTED | 쓰기 오류는 DataCloneError로 모사. 실제 할당량 초과는 미재현 |
| F3 | 영구 저장 (`storage.persist()`) | 결과 기록만 | 헤드리스에서 `persisted: false` |
| F4 | Android 실기기 IndexedDB | NOT TESTED | |
