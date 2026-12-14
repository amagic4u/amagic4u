# 꽃길 정원 - Google Play 등록정보 초안

> 모든 문구는 초안. 수치/약관 관련 항목은 [미확인]이며 Play Console 화면에서 최종 확인 필요.

## 1. 기본 정보

| 항목 | 값 |
|---|---|
| 앱 이름 (30자 이내) | 꽃길 정원 |
| 패키지 | com.leeeshub.bloomarrowsgarden (업로드 후 변경 불가) |
| 카테고리 | 게임 > 퍼즐 |
| 광고 포함 | 예 (보상형 광고, 이용자가 버튼을 눌렀을 때만 표시) |
| 인앱 구매 | 없음 |
| 개인정보처리방침 URL | 공개 GitHub Pages 주소 (사용자 호스팅, `Tips.PRIVACY_URL`과 동일하게) |

## 2. 짧은 설명 (80자 이내)

- 한국어: `같은 모양을 이어 꽃을 피우고, 나만의 정원과 뜰을 꾸며요.` 
- English: `Connect matching tiles to bloom flowers and decorate your own garden.`

## 3. 자세한 설명 (한국어)

```
같은 모양의 블록을 손가락으로 이어 꽃을 피우는 힐링 퍼즐이에요.

[이렇게 즐겨요]
- 같은 모양 블록 3개 이상을 쭉 이어 보세요. 길게 이을수록 보상이 커져요.
- 폭탄, 무지개, 점프, 우물 같은 특별한 칸으로 시원하게 터뜨려요.
- 보너스 미션: 직선, L자, 네모 모양을 만들면 갈퀴, 폭탄, 무지개 칸이 생겨요.
- 100개의 스테이지, 그 이후에도 끝없이 이어지는 정원.

[정원을 가꿔요]
- 퍼즐로 모은 씨앗을 심고, 같은 꽃을 합쳐 더 큰 꽃으로 키워요.
- 도감을 채우고 변종 꽃을 찾아보세요.
- "내 뜰"에서 나무, 울타리, 우체통, 풍차 같은 아이템을 놓고 돌려 보며 나만의 정원을 꾸며요.
- 계절과 낮밤이 바뀌는 풍경을 감상할 수 있어요.

[부담 없이]
- 광고는 보고 싶을 때만 보는 보상형이에요. 안 봐도 끝까지 즐길 수 있어요.
- 인터넷 없이도 플레이할 수 있어요.
- 매일 미션, 7일 출석, 주간 챌린지로 가볍게 이어가요.
- 화면 효과 줄이기 설정으로 느린 폰에서도 부드럽게.
```

## 4. 자세한 설명 (English)

```
A relaxing puzzle: drag to connect matching tiles and make flowers bloom.

HOW YOU PLAY
- Connect 3 or more matching tiles. The longer the path, the bigger the reward.
- Pop boards with special tiles: bomb, rainbow, jump, well and more.
- Bonus missions: draw a line, an L or a square to earn a rake, bomb or rainbow tile.
- 100 stages, then an endless garden that keeps going.

GROW YOUR GARDEN
- Plant the seeds you earn, then merge flowers into bigger ones.
- Fill your flower book and look for rare variants.
- Decorate "My Yard" with trees, fences, a mailbox, a windmill and more. Rotate every item to your taste.
- Watch the scenery change with the seasons and time of day.

NO PRESSURE
- Ads are optional rewarded ads only. You can finish the game without watching any.
- Works offline.
- Daily missions, a 7-day attendance reward and a weekly challenge keep it light.
- A "reduce effects" switch keeps it smooth on slower phones.
```

## 5. 그래픽 자산 (사용자 준비 또는 후속 제작)

| 자산 | 규격 | 상태 |
|---|---|---|
| 앱 아이콘 | 512 x 512 PNG | 게임 내 아이콘 재사용 가능 [확인 필요] |
| 피처 그래픽 | 1024 x 500 | 미제작 (클레이 타일 + 정원 배경으로 구성 제안) |
| 휴대전화 스크린샷 | 최소 2장, 권장 4-8장 (세로) | `tools/shot_flow.gd`로 생성 가능: 보드, 정원, 내 뜰, 도감, 미션 |

## 6. 데이터 보안 양식 답안 초안 [미확인: Google AdMob 데이터 공개 안내와 대조 필요]

| 질문 | 답 | 근거 |
|---|---|---|
| 앱이 사용자 데이터를 수집하거나 공유하나요 | 예 | 광고 SDK가 광고 식별자 등을 처리 |
| 수집 데이터 유형 | 기기 또는 기타 ID (광고 ID), 앱 상호작용/진단 [추정] | AdMob 보상형 광고 |
| 이름, 이메일, 위치, 연락처, 결제 정보 | 수집 안 함 | 앱 자체 수집 없음 |
| 데이터 사용 목적 | 광고 또는 마케팅, 앱 기능 아님 | AdMob |
| 제3자와 공유 | 예 (Google AdMob) | 광고 제공 |
| 전송 중 암호화 | 예 [SDK 기준, 확인 필요] | |
| 이용자가 삭제 요청 가능 | 앱 데이터는 기기 로컬 저장, 앱 삭제 시 제거 | 서버 저장 없음 |
| 세이브 데이터 | 기기 내부에만 저장, 서버 전송 없음 | |

## 7. 콘텐츠 등급 / 대상 연령 (설문 응답 가이드)

- 폭력, 성적 콘텐츠, 도박, 약물: 없음. 사용자 간 상호작용/위치 공유: 없음.
- 대상 연령: 어린이 전용(만 13세 미만 대상) 앱으로 선언하지 않는 쪽을 권장 [추정]. 선택에 따라 광고 정책(Families)이 달라지므로 Play Console 정책 확인 후 확정.

## 8. 출시 전 사용자 확인 목록

1. 개발자 계정 유형 판매자(트레이더) 선언 (사용자 결정).
2. AI 생성 에셋(이미지, 음악) 상업적 사용 약관 확인과 생성 도구/날짜 기록 (`LICENSES.md`).
3. 앱 이름 "꽃길 정원" 중복/상표 확인.
4. 비공개 테스트 12명 이상, 연속 14일 (개인 계정 신규 기준).
5. AdMob 앱 승인 상태와 실제 보상형 단위 ID 확인 (`AdConfig.REWARDED_UNIT`은 입력됨, 디버그 빌드는 항상 테스트 단위 사용).
6. 업로드마다 `versionCode` 증가.
