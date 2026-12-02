# 01. 기존 프로젝트 조사 보고서

- 작성일: 2026-12-02
- 범위: STEP 0 A항 (기존 프로젝트 조사)
- 결론: **기존 LIVING CORE 프로젝트를 이번 세션에서 찾지 못함. 조사 대상 0건.**

---

## 1. 결론

- 이번 세션이 접근 가능한 모든 위치를 조사했으나 **LIVING CORE 원본(코드, 에셋, 저장 데이터, 테스트 자료)은 존재하지 않았다.**
- 따라서 A항의 7개 조사 항목은 **전부 "확인 불가"** 이다. 추정으로 채우지 않았다.
- 기존 프로젝트 원본 위치를 사용자에게서 받아야 A·B항을 완료할 수 있다.

## 2. 조사 경로와 근거

| # | 조사 위치 | 실행 방법 | 결과 (원문 요약) |
|---|---|---|---|
| 1 | 작업 디렉터리 `/home/user/amagic4u` | `git status`, `ls -la`, `find . -type f` | `No commits yet`, `.git` 외 파일 **0개** |
| 2 | 원격 `github.com/amagic4u/amagic4u` | `git ls-remote origin` | ref **0개** |
| 3 | 원격 저장소 메타데이터 | `gh api repos/amagic4u/amagic4u` | `"size":0`, description `"Config files for my GitHub profile."`, `pushed_at 2021-09-16` |
| 4 | 원격 저장소 내용 | `gh api repos/amagic4u/amagic4u/contents` | `"This repository is empty." (HTTP 404)` |
| 5 | 세션이 접근 가능한 저장소 목록 | `list_repos` | `amagic4u/amagic4u` **1개뿐** |
| 6 | GitHub 코드 검색 | `search/code q="LIVING CORE" user:amagic4u` | `total_count: 0` |
| 7 | GitHub 저장소 검색 | `search/repositories q=user:amagic4u` | `amagic4u/amagic4u` 1개 |
| 8 | 사용자 컴퓨터 폴더 (Remote Control) | `list_computer_folders` | `folders: []` (연결된 컴퓨터 없음) |
| 9 | Google Drive | `fullText/title contains 'LIVING CORE'` 등 | 1건 매칭, **무관 문서** (노트북 벤치마크 스프레드시트) |
| 10 | Notion | `notion-search "LIVING CORE"` | 6건 매칭, **전부 무관** (Oracle 설치, TCP 튜닝 등 "core" 단어 매칭) |
| 11 | Claude Code 메모리 | `memory_list` | 저장된 노트 없음 |

## 3. A항 세부 항목별 상태

| 조사 항목 | 상태 | 비고 |
|---|---|---|
| 전체 디렉터리 구조 | **확인 불가** | 원본 없음 |
| HTML/CSS/JS/TS 코드 | **확인 불가** | 원본 없음 |
| 3D/2D 에셋, 이미지, 음원 | **확인 불가** | 원본 없음 |
| 캐릭터·몬스터·애니메이션 | **확인 불가** | 원본 없음 |
| 게임 시스템, 데이터 구조 | **확인 불가** | 원본 없음 |
| 기존 테스트, 검증 문서 | **확인 불가** | 원본 없음 |
| 저장 데이터, 버전 관리 방식 | **확인 불가** | 원본 없음. 특히 기존 IndexedDB/localStorage 키 이름 미확인 → 저장 공간 분리 설계에 직접 영향 |

## 4. 원본 확보 후 실행할 조사 절차 (읽기 전용)

원본이 제공되면 아래 순서로 **수정 없이** 조사한다.

1. **원본 무결성 기준선 확보**
   - `find <원본> -type f -print0 | xargs -0 sha256sum > /scratch/baseline.sha256`
   - 조사 종료 시 동일 명령으로 재계산 후 `diff` → 변경 0건 확인
2. **구조/규모**: 디렉터리 트리, 확장자별 개수·용량 (`find`, `du`)
3. **코드**: 진입점(`index.html`, `main.*`), 모듈 의존 그래프, 사용 라이브러리와 버전(`package.json`, `<script src>`)
4. **에셋**: 형식별 목록(GLB/glTF/FBX/OBJ/PNG/KTX2/OGG/MP3), 폴리곤 수·본 수·애니메이션 클립 이름(glTF는 JSON 청크 파싱), 텍스처 해상도
5. **게임 시스템**: 데이터 테이블(JSON/CSV), 전투 공식, 성장 곡선, 상태 머신
6. **저장 방식**: `localStorage`/`IndexedDB`/`Cache Storage` 사용 코드 검색 → **키 이름·DB 이름·스키마 버전 목록화** (신규와 충돌 방지 근거)
7. **테스트/문서**: 테스트 프레임워크, 커버리지, 검증 문서 유무
8. **라이선스**: 에셋 출처와 재사용 권리 (재사용 판단의 전제)

## 5. 원본 제공 방법 (택 1)

| 방법 | 내용 |
|---|---|
| A. GitHub 저장소 | 저장소 이름(owner/repo) 전달 → 세션에 **읽기 권한**으로 추가 |
| B. 이 저장소에 업로드 | 별도 경로(예: `legacy-original/`)에 원본 그대로 커밋. 신규 코드와 혼합 금지 |
| C. 사용자 컴퓨터 폴더 | Claude 데스크톱 앱 Remote Control로 폴더 공유 후 읽기 전용 조사 |
