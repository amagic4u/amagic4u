class_name HudLayout
extends RefCounted
## Single source of truth for the game HUD band (portrait, stage, score, goal, moves, combo, vine bar).
## Pure geometry (no nodes) so tests can check it. `top` = notch inset. All rects are in column coordinates.

const BAND_X := Metrics.GAP_XS + 6.0   # 14
const BAND_W := 692.0
const BAND_RISE := 28.0   # the paper starts this far above the first text row: its art has a soft top margin
const BAND_H := 262.0 + BAND_RISE
const PORTRAIT_CENTER := Vector2(70.0, 66.0)   # centre of the round portrait (radius ~60 with its frame)
const TEXT_X := 136.0                           # left edge of the text column, right of the portrait
const MOVES_X := 452.0                          # left edge of the moves block (216 wide, centre 560)
const TEXT_W := MOVES_X - TEXT_X - Metrics.GAP_XS   # 308


static func rects(top: float) -> Dictionary:
	return {
		"band": Rect2(BAND_X, 12.0 + top - BAND_RISE, BAND_W, BAND_H),
		"stage": Rect2(TEXT_X, 30.0 + top, TEXT_W, 40.0),
		"score": Rect2(TEXT_X, 72.0 + top, TEXT_W, 36.0),
		"goal": Rect2(TEXT_X, 112.0 + top, TEXT_W, 40.0),
		"moves_title": Rect2(MOVES_X, 30.0 + top, 216.0, 28.0),
		"moves": Rect2(MOVES_X, 58.0 + top, 216.0, 64.0),
		"combo": Rect2(MOVES_X, 124.0 + top, 216.0, 32.0),
		"vine": Rect2(28.0, 160.0 + top, 664.0, 80.0),
		"time": Rect2(140.0, 234.0 + top, 440.0, 38.0),
	}
