class_name HudLayout
extends RefCounted
## Single source of truth for the game HUD band (portrait, stage, score, goal, moves, combo, vine bar).
## The goal lives inside the vine bar (medallion, caption, stars), so there is no separate goal row.
## Pure geometry (no nodes) so tests can check it. `top` = notch inset. All rects are in column coordinates.

const HUD_DY := 14.0                         # whole HUD hangs this far below the top inset (room for the frame's flowers)
const FRAME_X := 16.0
const FRAME_W := 688.0
const FRAME_H := 203.0                        # outer edge of the wooden bars
const PORTRAIT_CENTER := Vector2(96.0, 75.0 + HUD_DY)    # centre of the round portrait; it sits fully inside the paper
const PORTRAIT_SCALE := 0.78                    # Gardener art is ~120 px across at 1.0 -> ~94 px, clear of the bars and the vine row
const TEXT_X := 156.0                           # left edge of the text column, right of the portrait
const PLATE_X := 500.0                          # left edge of the moves plate (160 wide, right edge 660 = right edge of the vine row)
const PLATE_W := 160.0
const TEXT_W := PLATE_X - TEXT_X - 8.0          # 336


static func rects(top: float) -> Dictionary:
	var d := top + HUD_DY
	return {
		"band": Rect2(FRAME_X, top + HUD_DY + 2.0, FRAME_W, FRAME_H),
		"stage": Rect2(TEXT_X, 30.0 + d, TEXT_W, 40.0),
		"score": Rect2(TEXT_X, 80.0 + d, 176.0, 34.0),
		"combo": Rect2(336.0, 78.0 + d, 116.0, 38.0),
		"moves_plate": Rect2(PLATE_X, 22.0 + d, PLATE_W, 92.0),   # dark wood plate; title, divider and number all sit inside it
		"moves_title": Rect2(PLATE_X, 23.0 + d, PLATE_W, 22.0),
		"moves": Rect2(PLATE_X, 50.0 + d, PLATE_W, 62.0),
		"vine": Rect2(70.0, 130.0 + d, 590.0, 46.0),
		"time": Rect2(150.0, 192.0 + d, 420.0, 40.0),   # wooden clock plate hanging over the bottom bar of the frame (timed stages only)
	}
