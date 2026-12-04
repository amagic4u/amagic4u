# 11. 저장·버전·백업·복구 규격

## 1. 목적·책임
- 영구 데이터의 **저장 구조, 원자성, 버전 마이그레이션, 백업, 격리, 복구**를 정의한다. 구조 계승 원본은 `step2-blade/src/save/saveStore.ts` (21번 재사용 목록, DB 이름·스키마는 신규).

## 2. 저장 영역

| 영역 | 내용 | 갱신 시점 |
|---|---|---|
| `meta` | 포맷 버전, contentVersion, 최근 쓰기 정보 | 매 커밋 |
| `profile` | 설정 외 계정 단위 (플레이 시간, 도감 등) | 이벤트 시 |
| `progress` | 월드 상태, 정화, 해금, 공명 단계, 레벨, 트리 | 완료 시점 |
| `roster` | 캐릭터별 진화, 장착 스킬/모듈, 슬롯 | 변경 시 |
| `inventory` | 장비 인스턴스, 재화 stored | 정산 시 |
| `run` | 진행 중 원정 (RunState) | 체크포인트 |
| `settings` | 키 매핑, 품질, 접근성 (게임 영구 진행과 분리) | 변경 시 |

- 영역 분리 이유: 일부 손상 시 **영역 단위 복구**, 설정 손상이 진행에 영향 없도록.
- 파생값 저장 금지, ID + 최소 값만.

## 3. 봉투 (SaveEnvelope)

`{ slotId, area, schemaVersion, contentVersion, savedAt, writeSeq, checksum(SHA-256), body }`
- `writeSeq`: 단조 증가 쓰기 순번 (최신 판정, 시각 신뢰 불가 대비). `savedAt`은 참고용.
- 체크섬은 `body` 직렬화 바이트의 SHA-256 (원본 `sha256.ts` 재사용).

## 4. 저장 백엔드 추상화

```
interface SaveBackend {
  read(area): Promise<Envelope|null>
  commit(batch: Envelope[]): Promise<CommitResult>   // 다중 영역 원자적 커밋
  readBackup(area), listQuarantine(), quarantine(area, reason)
  estimateQuota(): Promise<...>
}
```
- 구현: IndexedDB 백엔드 (기본), 파일 백엔드 (Capacitor 파일 시스템 후보, U7). Android 웹뷰 저장소 퇴거 위험 때문 (G0 16).
- **다중 영역 원자성**: IndexedDB는 단일 트랜잭션에서 다중 스토어 쓰기. 파일 백엔드는 **write-ahead journal** (저널 쓰기 -> 데이터 쓰기 -> 저널 삭제), 재시작 시 저널 재생.
- 정산 같은 다중 영역 변경은 반드시 `commit(batch)` 하나로.

## 5. 쓰기 절차 (영역 단위)

1. 직렬화 + 체크섬 계산 -> 2. 현재 본문을 **백업 슬롯**으로 복사 (이전 정상본) -> 3. 새 본문 쓰기 -> 4. 읽기 검증 (체크섬 재계산) -> 5. 성공 시 `writeSeq` 확정.
- 실패 시 재시도 (횟수·간격 [미결정]), 모두 실패 시 오류 상태 + 사용자 알림, 게임 진행은 메모리 상태로 계속하되 **재시도 큐 유지**.

## 6. 로드 절차와 복구

```
read current -> 체크섬 OK? -> schemaVersion 최신? -> 마이그레이션 체인 적용 -> 도메인 검증 -> 사용
 -> 체크섬 실패/파싱 실패: backup 시도 -> 성공 시 "recovered" 표시(사용자 알림), 실패 시 quarantine + 영역 초기화 여부 확인
```
- LoadOutcome 상태: `empty | ok | recovered | error` (원본 계승).
- **영역 단위**: `settings` 손상은 설정만 초기화, `run` 손상은 run만 폐기하고 stored 보존, `progress` / `inventory` 손상은 백업 복구 우선, 실패 시 격리 후 사용자에게 선택지 제시.
- 격리(quarantine)된 데이터는 삭제하지 않고 보존, 내보내기 가능 [설계]. 사용자 확인 없이 삭제 금지.

## 7. 마이그레이션
- `schemaVersion` N -> N+1 **한 단계씩의 순수 함수 체인**, 각 단계에 단위 테스트와 고정 입력/기대 출력 픽스처.
- 마이그레이션 전에 **원본을 백업 영역에 보관**. 실패 시 원본 유지.
- `contentVersion` 불일치: 콘텐츠 ID 별칭 표로 처리, 미해결 ID는 격리.
- 다운그레이드(구버전 앱이 신버전 저장 열기): 읽기 거부 + 안내 (덮어쓰기 금지).

## 8. DB 이름
- 새 게임은 새 DB 이름 사용 (기존 `livingcore-web-step2-blade` 와 분리, 21번 충돌 목록). 구체 이름은 G2 [미결정, 접두어 규칙만 확정: `livingcore-` + 프로젝트].
- 기존 STEP 2 저장 데이터는 **자동 이관하지 않는다** (보존 원칙). 가져오기 기능 필요 여부 [미결정].

## 9. 오류·예외
- 쿼터 초과, 저장소 퇴거(브라우저가 데이터 삭제), 읽기 전용 모드, 프라이빗 모드 -> 각각 명시적 오류 코드, 사용자 안내. `navigator.storage.persist()` 요청 여부 [설계, 효과는 NOT VERIFIED].
- 시계 이상 (시스템 시간 역행) -> `writeSeq`로 판정.

## 10. 성능 영향
- 저장은 메인 스레드 블로킹 최소화 (비동기), 큰 영역은 분할. 저장 중 프레임 영향은 G1.5/G2 측정 [NOT VERIFIED].
- 정기 자동 저장 간격은 두지 않고 **이벤트 기반** (구역 입구, 정화, 설정 변경, 백그라운드 진입).

## 11. 검증 방법 (장애 주입, 원본 방식 계승 + 확장)
- **구체 시나리오 S1-S15와 기대 결과는 20번 4-2항이 소유** (runId 멱등성 포함).
- 쓰기 중 중단 (abort-after-write / throw-during-write) -> 복구 100%.
- 체크섬 변조, 부분 쓰기, 백업만 존재, 모두 손상, 마이그레이션 중 중단, 다중 영역 커밋 중 중단 (저널 재생).
- **Android 실기기 강제 종료 시험은 NOT TESTED** (필수 통과 조건, G0 16 E1-E10).

## 12. 저장·복구 영향 (이 문서 자체)
- 모든 다른 문서의 저장 항목은 이 구조에 맞춰 영역 지정 (21번 SSOT 표).

## 13. 미결정
- 재시도 정책, DB 이름, 기존 STEP 2 데이터 가져오기, `persist()` 사용, 인벤토리 크기 상한 (06번), 백업 세대 수 (1세대는 계승, 추가는 측정 후).
