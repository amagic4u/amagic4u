# Bloom Arrows (Android, offline-first, rewarded-ads BM)

설계 근거: 승인된 계획서 (서버 제외, 보상형 광고 전용, 로컬 저장).

## 구조
- `Assets/BloomArrows/Runtime/` : Unity 비의존 순수 C# 규칙 (asmdef `noEngineReferences`)
  - `Puzzle/` 경로 검증, 효과 BFS, 가용 경로 검사, PuzzleSession, 리필 설정
  - `Meta/` 콤보, 오프라인 보상(로컬), 광고 정책(AdPolicy)
- `Assets/BloomArrows/Tests/EditMode/` : NUnit 테스트 (Unity Test Runner 와 dotnet 양쪽에서 동일 파일 사용)
- `dotnet/CoreTests/` : Unity 없이 테스트 실행용 프로젝트

## 테스트 실행 (Unity 불필요)
    cd dotnet/CoreTests && dotnet test

## 미구현 (다음 단계)
레벨 JSON 로더/레벨 40개, Unity 렌더링/입력(MonoBehaviour), 정원 메타, 일일 미션, 광고 SDK 연동, 공유 카드.
Unity 프로젝트 파일(ProjectSettings, Packages)은 Unity Editor 에서 생성 필요. 이 환경에서는 Unity 실행 불가이므로 Unity 측 코드는 아직 컴파일 검증되지 않음.
