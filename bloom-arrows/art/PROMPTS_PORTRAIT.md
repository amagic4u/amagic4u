# 초상화 표정 프롬프트 (HUD, 4장)
사용법: 현재 초상화(`art/source/sheet_hud.png`에서 자른 원형 화환 소녀)를 **참조 이미지로 첨부**하고, 아래 블록을 한 장씩 그대로 붙여넣습니다. 블록마다 공통 스타일 문장이 모두 포함되어 있어 따로 붙일 필요가 없습니다.
가공: `hud_portrait_<mood>.png` (idle, happy, cheer, worried) 256px, 마젠타 제거는 `tools/slice_sheets.py` 방식. 파일이 없으면 게임은 기존 `hud_portrait` 한 장과 코드 움직임을 씁니다.
상업적 사용 조건은 생성 도구 약관 확인 필요 [미확인].

## idle

```
Use the attached reference image as the exact character and composition: a young gardener girl with a straw hat and two braids, shown as a round bust portrait inside a circular wreath of green vines and small flowers. Keep the same face shape, hair, hat, overalls, wreath, framing, size and camera distance in every picture. Background: one flat solid pure magenta color #FF00FF everywhere outside the wreath, no gradient, no shadow on the background, no magenta inside the character. Square 1:1 image, character centered with a small margin.

Expression: calm and friendly, eyes open and looking forward, a small gentle smile, relaxed shoulders.

Style: Soft hand-painted watercolor storybook illustration with gentle gouache texture, warm sunlit palette, clean smooth edges, cute rounded friendly proportions, subtle soft shading from the upper left, thin warm-brown outline, no text, no letters, no watermark, no frame other than the wreath described below.
```

## happy

```
Use the attached reference image as the exact character and composition: a young gardener girl with a straw hat and two braids, shown as a round bust portrait inside a circular wreath of green vines and small flowers. Keep the same face shape, hair, hat, overalls, wreath, framing, size and camera distance in every picture. Background: one flat solid pure magenta color #FF00FF everywhere outside the wreath, no gradient, no shadow on the background, no magenta inside the character. Square 1:1 image, character centered with a small margin.

Expression: eyes closed in happy crescents, a wide warm smile, rosy cheeks.

Style: Soft hand-painted watercolor storybook illustration with gentle gouache texture, warm sunlit palette, clean smooth edges, cute rounded friendly proportions, subtle soft shading from the upper left, thin warm-brown outline, no text, no letters, no watermark, no frame other than the wreath described below.
```

## cheer

```
Use the attached reference image as the exact character and composition: a young gardener girl with a straw hat and two braids, shown as a round bust portrait inside a circular wreath of green vines and small flowers. Keep the same face shape, hair, hat, overalls, wreath, framing, size and camera distance in every picture. Background: one flat solid pure magenta color #FF00FF everywhere outside the wreath, no gradient, no shadow on the background, no magenta inside the character. Square 1:1 image, character centered with a small margin.

Expression: very excited, eyes sparkling and wide open, big open-mouth smile, one small hand raised and waving next to the wreath, tiny golden sparkles are NOT drawn.

Style: Soft hand-painted watercolor storybook illustration with gentle gouache texture, warm sunlit palette, clean smooth edges, cute rounded friendly proportions, subtle soft shading from the upper left, thin warm-brown outline, no text, no letters, no watermark, no frame other than the wreath described below.
```

## worried

```
Use the attached reference image as the exact character and composition: a young gardener girl with a straw hat and two braids, shown as a round bust portrait inside a circular wreath of green vines and small flowers. Keep the same face shape, hair, hat, overalls, wreath, framing, size and camera distance in every picture. Background: one flat solid pure magenta color #FF00FF everywhere outside the wreath, no gradient, no shadow on the background, no magenta inside the character. Square 1:1 image, character centered with a small margin.

Expression: worried, eyebrows tilted upward in the middle, small wobbly mouth, one light-blue sweat drop on the temple, eyes looking slightly to the side.

Style: Soft hand-painted watercolor storybook illustration with gentle gouache texture, warm sunlit palette, clean smooth edges, cute rounded friendly proportions, subtle soft shading from the upper left, thin warm-brown outline, no text, no letters, no watermark, no frame other than the wreath described below.
```
