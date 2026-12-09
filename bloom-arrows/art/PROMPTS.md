# 프롬프트 팩 (Gemini)

**공통 규칙:** 먼저 공유 스타일(링크)을 적용한 채 생성하세요. 아래 `[STYLE]` 은 공유 스타일이 이미 적용되어 있으면 생략해도 됩니다.
한 번에 한 장씩 생성하고, 캐릭터는 반드시 **같은 대화 안에서** 포즈만 바꿔 요청하세요(일관성).

공통 문장 (모든 프롬프트 뒤에 붙임):
> `Soft 2D casual mobile game illustration, warm sunny garden palette, clean smooth shading, subtle soft shadow, no text, no letters, no watermark.`

투명 배경이 필요한 항목은 마지막에 이 문장을 추가:
> `Isolated on a flat solid pure green (#00FF00) background, no shadows on the background, crisp edges.`

---

## 1. 정원사 캐릭터 (6장, 같은 인물)
기준 프롬프트 (idle):
> `Cute chibi gardener girl character, full body, straw hat with a red band and a small pink flower, two brown braids with pink ribbons, round friendly face, cream shirt, blue denim overalls with yellow buttons and a flower in the pocket, brown boots, holding a small blue watering can. Front-facing, centered, square canvas.` + 공통 문장 + 투명 문장

이어서 같은 대화에서 (파일명 / 요청):
- `gardener_happy` : `Same character, big happy smile, eyes closed in joy, watering can tilted pouring a few water drops.`
- `gardener_cheer` : `Same character, both arms raised high cheering, holding a small garden trowel up, mouth wide open smiling.`
- `gardener_oops` : `Same character, surprised oops expression, small sweat drop, one hand near the cheek.`
- `gardener_worried` : `Same character, worried eyebrows, small wavy mouth, hands clasped.`
- `gardener_sad` : `Same character, sad drooping eyes, head slightly down, small tear, watering can lowered.`

## 2. 배경 `bg_full` (1080x2400, 세로)
> `Vertical mobile game background, bright sunny garden landscape. Top: soft blue sky with fluffy white clouds and a warm sun at the upper right. Middle: gentle layered green rolling hills, a few round trees, a white picket fence along a hill. Bottom: grassy meadow with colorful small flowers (pink, yellow, white, purple). Keep the center area calm and low-detail so game UI can sit on top. Portrait 9:20 aspect ratio, no characters, no text.` + 공통 문장 (투명 문장 **불필요**)

## 3. 나무 간판 `panel_sign` (256x256, 9분할)
> `A square wooden garden signboard frame seen straight on, warm brown wood planks with grain and small nails in the corners, thick rounded border, the inside is a flat cream paper surface. Perfectly symmetric, flat front view, no ropes, no text.` + 공통 + 투명 문장

## 4. 리본 `ribbon` (768x160)
> `A horizontal green banner ribbon with folded swallow-tail ends, deep forest green with a subtle highlight, flat front view, symmetric, empty with no text.` + 공통 + 투명 문장

## 5. 화단 틀 `frame_bed` (256x256, 가운데 투명)
> `A square wooden raised garden bed frame seen from directly above, four wooden planks forming a border with round corner posts and nails, the whole center area is empty and fully transparent, small green leaves peeking at the corners. Symmetric, flat.` + 공통 + 투명 문장 (가운데도 초록으로 칠해 달라고 요청)

## 6. 타일 5색 `tile_c0..c4` (256x256)
기준:
> `A single rounded-square game tile, soft glossy paper-cut look, thick soft edge, subtle bevel, flat top view, plain surface with no symbols, no arrows, no text. Color: <색>.` + 공통 + 투명 문장

색 지정 (정확한 값이 중요):
- c0 `warm orange (hex E69F00)`  c1 `sky blue (hex 56B4E9)`  c2 `teal green (hex 009E73)`  c3 `orchid pink-purple (hex CC79A7)`  c4 `vermilion red-orange (hex D55E00)`

## 7. 버튼 `button_green`, `button_cream` (192x120)
> `A wide rounded game button with a thick darker bottom edge for a 3D look, glossy top highlight, <leaf green | cream paper> color, plain with no text or icon.` + 공통 + 투명 문장

## 8. 별 / 코인 / 씨앗 (128x128)
- `star_full` : `A golden five-point star with rounded corners and a glossy highlight.`
- `star_empty` : `A dull grey-brown empty five-point star slot, flat, slightly inset.`
- `coin` : `A shiny gold coin with a small flower embossed in the center.`
- `seed` : `A small brown paper seed packet bag tied with string with a tiny sprout drawing.`
(모두 공통 + 투명 문장)

## 9. 앱 아이콘 / 피처 그래픽
- `app_icon` (1024x1024): `App icon, the gardener girl's smiling face with straw hat and pink flower, bright green background with soft petals, centered, no text.`
- `feature_graphic` (1024x500): `Wide banner, gardener girl on the left, colorful arrow tiles and flowers on the right, sunny garden, game key art, no text.` (제목 글자는 게임 쪽에서 넣음)

---

### 확인할 것 (출시 전)
- Gemini 이용약관의 **상업적 사용** 조항, 생성 당시 계정 유형과 날짜를 기록해 두세요. 이미지에는 SynthID 워터마크가 들어갈 수 있습니다(눈에 보이지 않음).
- 결과물의 저작권 보호 범위는 불확실할 수 있습니다 [가능성]. 다른 사람이 같은 이미지를 쓸 수도 있습니다.
