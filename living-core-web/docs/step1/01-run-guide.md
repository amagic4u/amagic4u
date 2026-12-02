# 01. 실행 방법 (PC / Android)

## 1. 바로 열기: Artifact 링크

- URL: https://claude.ai/artifact/KbXQbtf9zwLDafZMYMc5yx
- **비공개 링크**: 소유자(사용자 계정)만 열 수 있다. 다른 사람이 보려면 페이지의 Share 메뉴에서 공유해야 한다.
- PC 브라우저 / Android Chrome 모두 claude.ai 로그인 상태에서 연다.
- 빌드: `vite build --mode artifact` 단일 번들 (`app.js` 4.1MB) + GLB를 base64 `.txt` 로 변환한 파일 (Avocado 10.8MB, Fox 0.2MB)
- **[상태] 게시만 완료. 이 링크를 브라우저에서 직접 열어 보지는 못했다 → NOT TESTED.** 동일 파일을 로컬 HTTP 서버에서 열었을 때 기동, GLB 로딩, 저장 자체 검증 11/11 통과까지만 확인했다.
- Artifact 샌드박스 제약 [호스트 문서 기준]: 파일 다운로드 차단 → `Report JSON` 버튼이 동작하지 않을 수 있음. 측정 JSON이 필요하면 2절 방식으로 실행.

## 2. PC 로컬 실행

```bash
git clone https://github.com/amagic4u/amagic4u.git
cd amagic4u && git checkout ccr-cc6e90cc-t9a9zd
cd living-core-web/step1-tech-spike
npm ci
npm run build
npm run preview          # http://localhost:4173
```

- 개발 모드: `npm run dev` → http://localhost:5173
- 요구: Node `^20.19.0 || >=22.12.0`, WebGL 2.0 지원 브라우저

## 3. Android 실기기 (같은 Wi-Fi)

1. PC에서 2절 `npm run preview` 실행 (이미 `--host` 포함)
2. 터미널의 `Network: http://<PC IP>:4173/` 를 Android Chrome 주소창에 입력
3. 방화벽에서 TCP 4173 허용 필요할 수 있음
4. HTTP LAN 주소는 비보안 컨텍스트 → SHA-256은 내장 구현으로 자동 전환 (검증 완료, 02 문서 T50 비보안 컨텍스트 결과)
5. 측정: HUD 수치 확인, `Storage test` 버튼, `Report JSON` 다운로드 (일반 HTTP 서버에서는 다운로드 동작)

### Android 측정 절차 (STEP 1 잔여 작업)

| 순서 | 동작 | 기록 |
|---|---|---|
| 1 | 페이지 열고 30초 대기 | HUD FPS, frame, draw, tri |
| 2 | 조이스틱으로 1분 이동 + 점프 | 체감 입력 지연, 오동작 |
| 3 | 홈 버튼 → 10초 후 복귀 | 캐릭터 순간이동 없음, 일시정지 동작 |
| 4 | `Storage test` | `11/11 PASS` 여부 |
| 5 | `?autopilot=circle` 로 10분 방치 | 발열, FPS 변화 |
| 6 | `?hz=30` 반복 | 60Hz와 비교 |
| 7 | `Report JSON` | 파일 첨부 |

## 4. 단위·브라우저 테스트

```bash
npm run test:unit                                     # vitest 32건
npm run preview &                                     # 별도 터미널
node tests/e2e/run-e2e.cjs http://localhost:4173/     # Playwright (전역 설치 playwright 사용)
node tests/e2e/run-e2e.cjs http://localhost:4173/ --only=T80 --soak=600
```
