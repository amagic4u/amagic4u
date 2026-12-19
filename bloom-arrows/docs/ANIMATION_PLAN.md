# 정원사 애니메이션 설계 (프레임 + 파츠), 이미지는 순서대로 생성

목표: 걷기와 물주기가 끊기지 않게 한다. 방식: 관절 파츠를 코드로 연속 보간(현재 구조)하되 파츠를 더 잘게 나누고, 물주기와 인사처럼 연기가 필요한 동작만 그림 포즈로 둔다.
상태: 시트 A(다리 3분할)와 D(`turn_34` 새 그림)를 받음 (2026-12-19). A는 `rig_sheet_v3.png`(머리, 몸통, 팔 2, 허벅지/종아리/부츠 x2, 물뿌리개 한 장 시트)로 조립해 적용 완료(무릎과 발목이 접힘). D(`turn_34`)도 교체 완료(ChatGPT 새 그림, 이전 Meta AI 그림은 `turn_34_metaai.png`로 보관). C(머리, 뒷머리, 리본: `sheet_c_head.png`)도 조립 완료(뒷머리와 리본이 머리에 얹혀 늦게 흔들림). B(팔 2단 + 물뿌리개: `sheet_b_arms.png`)도 조립 완료(어깨, 팔꿈치 관절, 물뿌리개는 손잡이에 매달려 흔들림). 계획한 시트 A-D 전부 적용됨. 아래 순서대로 이미지를 받으면 `tools/make_gardener_rig.py`의 `PART_RULES` / `ASSEMBLY`를 갱신해 조립한다.

## 1. 동작별 방식

| 동작 | 방식 | 이유 |
|---|---|---|
| 옆모습 걷기 | 파츠 리그, 코드 보간 | 프레임 교체가 없어 부드러움. 8단계가 아닌 연속 각도 |
| 물주기 | 파츠 리그, 물뿌리개를 손 기준으로 코드 회전 | 그림 교체 없이 기울임이 연속. 물방울은 코드 |
| 정면 서 있기, 손 흔들기, 환호, 걱정, 슬픔 | 기존 그림 포즈 유지 | 표정 연기가 필요, 이미 있음 |
| 방향 전환 | `turn_34` 그림 한 장 + 코드 크로스페이드 | 반전 사이의 어색함을 가림 |
| 모자 인사 | 저장된 `greet.png` 포즈 (연결 예정) | 대기 동작 추가 |

## 2. 파츠 목록 (옆모습, 오른쪽을 봄)

현재 7개(head, torso, arm_far, arm_near, leg_far, leg_near, can)에서 17개로 늘린다.

| # | 파츠 | 관절(회전 중심) | 코드 움직임 |
|---|---|---|---|
| 1 | head | 목 | 걸음 박자에 늦게 따라 끄덕임 |
| 2 | hair_back | 머리 뒤쪽 위 | 머리보다 한 박자 늦게 흔들림 (보조 움직임) |
| 3 | hat_ribbon | 모자 리본 매듭 | 바람에 나부끼는 작은 진동 |
| 4 | torso | 골반 | 좌우 이동, 반대 비틀기, 상하 흔들림 |
| 5 | arm_near_upper | 어깨 | 큰 흔들림 (물뿌리개 든 쪽은 작게) |
| 6 | arm_near_fore | 팔꿈치 | 위팔 회전에 더해 굽힘 |
| 7 | arm_far_upper | 어깨 | 반대 방향 흔들림 |
| 8 | arm_far_fore | 팔꿈치 | 굽힘 |
| 9 | thigh_near | 엉덩이 | 앞뒤 회전 |
| 10 | shin_near | 무릎 | 발이 뜰 때만 굽힘 |
| 11 | boot_near | 발목 | 딛을 때 평평, 뗄 때 발끝 내림 |
| 12-14 | thigh_far, shin_far, boot_far | 위와 같음 | 반대 위상, 조금 어둡게 |
| 15 | can | 손잡이 | 물 줄 때 기울임, 걸을 때 흔들림 |
| 16 | can_water (코드) | - | 물방울 입자 (그림 불필요) |
| 17 | shadow (코드) | - | 기존 그림자 |

걷기 한 걸음의 관절 각도(오른쪽을 볼 때, 라디안은 `GardenerRig` 상수로 조정) [추정, 폰에서 조정]

| 위상 | 앞다리 엉덩이 | 앞다리 무릎 | 뒷다리 엉덩이 | 뒷다리 무릎 | 몸통 높이 |
|---|---|---|---|---|---|
| 접지 (발이 앞에 닿음) | 앞 30도 | 0도 | 뒤 25도 | 5도 | 가장 낮음 |
| 하강 | 앞 15도 | 15도 | 뒤 15도 | 20도 | 낮음 |
| 통과 (다리가 교차) | 0도 | 5도 | 0도 | 60도 (뒤쪽이 앞으로 옴) | 가장 높음 |
| 상승 | 뒤 15도 | 5도 | 앞 15도 | 25도 | 높음 |

## 3. 이미지 생성 순서

공통 규칙: 모든 시트는 기준 이미지(현재 `rig_sheet.png`)를 첨부한다. 캐릭터는 옆모습(오른쪽), 마젠타 #FF00FF 단색 배경, 파츠끼리 떨어뜨림, 각 파츠는 똑바로 세운 중립 자세, 관절 끝은 둥글고 다음 파츠 안으로 10퍼센트 겹칠 여유를 그린다. 로고, 글자, 워터마크 없음. 크기를 맞추기 위해 모든 시트에 몸통(torso)을 같은 크기로 넣는다 (조립 때는 첫 시트의 몸통만 쓴다).

| 순서 | 시트 | 내용 | 받은 뒤 할 일 |
|---|---|---|---|
| 1 | A: 몸통과 다리 | torso, thigh/shin/boot (가까운 다리, 먼 다리) | 다리 조립과 걷기 확인 |
| 2 | B: 팔과 물뿌리개 | torso(기준), arm upper/fore (가까운 팔, 먼 팔), can | 팔 조립, 물주기 코드 회전 |
| 3 | C: 머리 | torso(기준), head, hair_back, hat_ribbon | 머리 보조 움직임 |
| 4 | D: `turn_34` | 3/4 방향 전환 포즈 | 전환 크로스페이드 교체 |

한 번에 한 시트씩 받아 조립하고 폰에서 확인한 뒤 다음 시트로 간다. 시트 A만 받아도 걷기는 곧바로 좋아진다.

## 4. 프롬프트

화풍 문장은 각 프롬프트에 전부 풀어서 넣었다.

### A: 몸통과 다리
```
Draw a parts sheet of the SAME chibi gardener character as in the attached reference image, for a 2D jointed puppet animation, all parts in side profile facing RIGHT. Lay the parts out separately with clear gaps, none touching or overlapping, each part upright in a neutral straight pose: (1) the torso alone, in the cream blouse with puff sleeve stubs and the green overalls with brass buttons, ending at the hips, without head, arms and legs; (2) the NEAR leg split into three pieces: thigh (green overall leg, upper part), shin (lower leg with the rolled cuff), and brown lace-up boot seen from the side; (3) the FAR leg split into the same three pieces, drawn a little darker as if in shade. The joint ends of the thigh and shin are rounded and each piece has about 10 percent extra length at its joint end so the pieces can overlap when rotated. Same character, same colours and same proportions as the reference. Isolated on a flat solid pure magenta (#FF00FF) background, no ground, no shadow, crisp edges, wide 3:2 canvas, no logo, no text, no letters, no watermark, no tool badge. Soft watercolor storybook illustration, gentle painterly brush texture, warm sunny garden palette, clean outlines in a slightly darker shade of each colour, soft shading with light coming from the upper left, matching the style of the attached reference image.
```

### B: 팔과 물뿌리개
```
Draw a parts sheet of the SAME chibi gardener character as in the attached reference image, for a 2D jointed puppet animation, all parts in side profile facing RIGHT. Lay the parts out separately with clear gaps, none touching or overlapping, each part upright in a neutral straight pose: (1) the torso alone, same size and design as in the reference (cream blouse with puff sleeve stubs, green overalls with brass buttons, ending at the hips, no head, arms or legs); (2) the NEAR arm split into two pieces: upper arm with the cream puff sleeve, and forearm with the hand open as if holding a handle; (3) the FAR arm split into the same two pieces, drawn a little darker as if in shade; (4) the silver watering can alone, side view, spout pointing to the right, handle on the left, with a small gap between the handle and the body where a hand can hold it. Joint ends are rounded and each piece has about 10 percent extra length at its joint end so the pieces can overlap when rotated. Same character, same colours and same proportions as the reference. Isolated on a flat solid pure magenta (#FF00FF) background, no ground, no shadow, crisp edges, wide 3:2 canvas, no logo, no text, no letters, no watermark, no tool badge. Soft watercolor storybook illustration, gentle painterly brush texture, warm sunny garden palette, clean outlines in a slightly darker shade of each colour, soft shading with light coming from the upper left, matching the style of the attached reference image.
```

### C: 머리
```
Draw a parts sheet of the SAME chibi gardener character as in the attached reference image, for a 2D jointed puppet animation, all parts in side profile facing RIGHT. Lay the parts out separately with clear gaps, none touching or overlapping: (1) the torso alone, same size and design as in the reference (cream blouse with puff sleeve stubs, green overalls with brass buttons, ending at the hips, no head, arms or legs); (2) the head alone with the straw hat, the pink rose, the white daisy and the face, the front curls of the curly auburn hair, a short neck stub, WITHOUT the long curls that hang down at the back; (3) the back hair alone: the long curly auburn locks that hang down behind the head, as one piece with the top end rounded where it attaches under the hat; (4) the brown hat ribbon tail alone, as a small piece with the knot end on the left. Each piece has about 10 percent extra length at its joint end so the pieces can overlap when rotated. Same character, same colours and same proportions as the reference. Isolated on a flat solid pure magenta (#FF00FF) background, no ground, no shadow, crisp edges, wide 3:2 canvas, no logo, no text, no letters, no watermark, no tool badge. Soft watercolor storybook illustration, gentle painterly brush texture, warm sunny garden palette, clean outlines in a slightly darker shade of each colour, soft shading with light coming from the upper left, matching the style of the attached reference image.
```

### D: `turn_34`
```
Draw the SAME chibi gardener character as in the attached reference images, in a three-quarter turn pose: the body and face are turned about 45 degrees, halfway between facing the viewer and facing right, with the head about one third of the total height. Character details must stay identical: curly auburn hair, straw hat with a pink rose, a white daisy and a brown ribbon, cream blouse with puff sleeves, green overalls with brass buttons, brown lace-up boots, and a silver watering can held in the hand on the right side of the picture. One full-body figure, relaxed standing pose with one boot slightly forward, as if just starting to turn. Place the character in the upper left of the canvas and leave empty space on the lower right. Isolated on a flat solid pure magenta (#FF00FF) background, no ground, no shadow on the background, crisp edges, no logo, no text, no letters, no watermark, no tool badge. Soft watercolor storybook illustration, gentle painterly brush texture, warm sunny garden palette, clean outlines in a slightly darker shade of each colour, soft shading with light coming from the upper left, matching the style of the attached reference images.
```

## 5. 코드 작업 (이미지를 받는 순서에 맞춤)

1. 시트 A 도착: `PART_RULES`에 thigh/shin/boot 추가, `ASSEMBLY`에 무릎과 발목 피벗, `GardenerRig.DRAW_ORDER`와 `angles()`에 무릎/발목 각도 추가.
2. 시트 B 도착: 팔을 2단으로, 물뿌리개를 손 기준 회전으로 바꾸고 물주기 그림 포즈(`water`) 대신 리그로 물 붓기.
3. 시트 C 도착: 머리카락과 리본의 지연 보조 움직임.
4. 시트 D 도착: `turn_34` 교체.
5. 폰 프레임 진단: 걷는 중 FPS와 `>50ms` 횟수(왼쪽 위 모서리 5번 탭)를 기록해 끊김이 프레임 때문인지 구분.
