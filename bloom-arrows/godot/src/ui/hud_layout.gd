class_name HudLayout
extends RefCounted
## Single source of truth for the game HUD band (portrait, stage, score, goal, moves, combo, vine bar).
## The goal lives inside the vine bar (medallion, caption, stars), so there is no separate goal row.
## Pure geometry (no nodes) so tests can check it. `top` = notch inset. All rects are in column coordinates.

const HUD_DY := 14.0                         # whole HUD hangs this far below the top inset (room for the frame's flowers)
const FRAME_X := 16.0
const FRAME_W := 688.0
const FRAME_H := 203.0                        # outer edge of the wooden bars
const PORTRAIT_CENTER := Vector2(70.0, 66.0 + HUD_DY)   # centre of the round portrait (radius ~60 with its frame)
const TEXT_X := 136.0                           # left edge of the text column, right of the portrait
const MOVES_X := 452.0                          # left edge of the moves block (216 wide, centre 560)
const TEXT_W := MOVES_X - TEXT_X - Metrics.GAP_XS   # 308


static func rects(top: float) -> Dictionary:
	var d := top + HUD_DY
	return {
		"band": Rect2(FRAME_X, top + HUD_DY + 2.0, FRAME_W, FRAME_H),
		"stage": Rect2(TEXT_X, 30.0 + d, TEXT_W, 40.0),
		"score": Rect2(TEXT_X, 76.0 + d, 188.0, 34.0),
		"combo": Rect2(332.0, 74.0 + d, 116.0, 38.0),
		"moves_plate": Rect2(MOVES_X + 28.0, 22.0 + d, 160.0, 92.0),   # dark wood plate; title, divider and number all sit inside it
		"moves_title": Rect2(MOVES_X, 23.0 + d, 216.0, 22.0),
		"moves": Rect2(MOVES_X, 50.0 + d, 216.0, 62.0),
		"vine": Rect2(70.0, 130.0 + d, 590.0, 46.0),
		"time": Rect2(140.0, 194.0 + d, 440.0, 32.0),   # hangs over the bottom bar of the frame (timed stages only)
	}
