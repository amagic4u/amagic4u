class_name HudLayout
extends RefCounted
## Single source of truth for the game HUD band (portrait, stage, score, goal, moves, combo, vine bar).
## The goal lives inside the vine bar (medallion, caption, stars), so there is no separate goal row.
## Pure geometry (no nodes) so tests can check it. `top` = notch inset. All rects are in column coordinates.

const HUD_DY := 14.0                         # whole HUD hangs this far below the top inset (room for the frame's flowers)
const FRAME_X := 16.0
const FRAME_W := 688.0
const FRAME_H := 203.0                        # outer edge of the wooden bars
const PORTRAIT_CENTER := Vector2(109.0, 103.0 + HUD_DY)   # centre of the round portrait: a tall left column, vertically centred on the paper
const PORTRAIT_SCALE := 1.1                     # Gardener art is ~120 px across at 1.0 -> ~132 px
const TEXT_X := 186.0                           # left edge of the right-hand information column
const PLATE_X := 500.0                          # left edge of the moves plate (160 wide, right edge 660 = right edge of the goal row)
const PLATE_W := 160.0
const TEXT_W := PLATE_X - TEXT_X - 8.0          # 306


static func rects(top: float) -> Dictionary:
	var d := top + HUD_DY
	return {
		"band": Rect2(FRAME_X, top + HUD_DY + 2.0, FRAME_W, FRAME_H),
		"stage": Rect2(TEXT_X, 30.0 + d, TEXT_W, 40.0),
		"score": Rect2(TEXT_X, 80.0 + d, 176.0, 34.0),
		"combo": Rect2(370.0, 78.0 + d, 116.0, 38.0),
		"moves_plate": Rect2(PLATE_X, 22.0 + d, PLATE_W, 92.0),   # dark wood plate; title, divider and number all sit inside it
		"moves_title": Rect2(PLATE_X, 23.0 + d, PLATE_W, 22.0),
		"moves": Rect2(PLATE_X, 50.0 + d, PLATE_W, 62.0),
		"vine": Rect2(TEXT_X, 130.0 + d, 660.0 - TEXT_X, 46.0),
		"time": Rect2(150.0, 192.0 + d, 420.0, 40.0),   # wooden clock plate hanging over the bottom bar of the frame (timed stages only)
	}
