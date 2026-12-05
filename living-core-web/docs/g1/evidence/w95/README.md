# evidence/w95 - W9.5 측정 원본 보존 (G1 rev8)

> 이 폴더는 **원본 자료 보존용**이다. 분석과 판정은 `../../23-w95-measurement-baseline-record.md`가 SSOT다. 이 폴더의 파일은 수정하지 않는다.
> 환경: Headless PC / Software Rendering (환경 A) 한정. PC 실제 GPU와 Android 실기기는 NOT TESTED.

## 1. 구성

| 경로 | 내용 | 구분 |
|---|---|---|
| `analysis/W9.5-measurement-baseline-proposal.md` | W9.5 제안서 원본 | 분석 |
| `analysis/diag_expected.py` | 대각선 기대각 재현 계산 | 분석 |
| `scripts/w9/` | W9 시험 스크립트 | 스크립트 |
| `scripts/w95-harness-1.0/` | W9.5 하네스 (lib, e01, e2, e2b, e2c, e3, e3n, e3t) | 스크립트 |
| `raw/w9/` | W9 원시 데이터와 `err.txt` | 원시 데이터 |
| `raw/w95/` | W9.5 원시 JSON과 로그 | 원시 데이터 |
| `raw/w95/run1-start-0_-5-enemy-contaminated/` | 시작점 (0,-5) 1차 시험. 적 접촉으로 오염됨 | 제외 조건 (삭제하지 않고 분리 보존) |
| `screens/*.tar.gz` | 스크린샷 PNG 묶음 (W9, W9.5) | 원시 데이터 |
| `SHA256SUMS` | 이 폴더 전체 파일의 SHA-256 (자기 자신과 아래 파일 제외) | 무결성 |
| `SHA256SUMS.original-to-preserved.txt` | 원본 임시 영역 대 보존 사본 비교 기록 | 무결성 |

## 2. 파일 대응 (주의)

- `e3_*`, `e3n_*`: **±180 산술평균 버그 판**. 왼쪽 방향 값이 -120 등으로 잘못 표시된다. 삭제하지 않고 보존.
- `e3r_*`, `e3nr_*`: 원형 평균으로 수정한 재측정 판. 분석에는 이 판을 사용.
- 버그 수정 전 `e3.cjs` 원본은 보존되지 않았다. 현재 `e3.cjs`는 수정 후 판이다 (23번 8항).
- `e3t_*`: 터치 up 이상치 확인용. 이상치는 정상 결과에 합치지 않았다.

## 3. 시험용 런타임 주입 (게임 동작이 아님)

스크립트가 게임 런타임에 주입하는 시험 전용 동작: 프레임 로그 (`onAfterRenderObservable`), 투영 함수, 카메라 고정 모드 (`setTarget` 무동작, `radius` 잠금, `__aim`), `teleport`, HUD 숨김, 키보드 이벤트 일괄 발행, CDP 합성 터치. 상세는 23번 4-2항. 고정 카메라 결과는 STEP 2 현행 동작의 증거가 아니다.

## 4. 검증 방법

`cd evidence/w95 && sha256sum -c SHA256SUMS`
