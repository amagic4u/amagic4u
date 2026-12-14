class_name HudLayout
extends RefCounted
## Single source of truth for the game HUD band (portrait, stage, score, goal, moves, combo, vine bar).
## The goal lives inside the vine bar (medallion, caption, stars), so there is no separate goal row.
## Pure geometry (no nodes) so tests can check it. `top` = notch inset. All rects are in column coordinates.

const HUD_DY := 14.0                         # whole HUD hangs this far below the top inset (room for the frame's flowers)
const FRAME_X := 16.0
const FRAME_W := 688.0
const FRAME_H := 203.0                        # outer edge of the wooden bars
const PORTRAIT_CENTER := Vector2(109.0, 104.0 + HUD_DY)   # centre of the round portrait: a tall left column, vertically centred on the paper
const PORTRAIT_SCALE := 1.1                     # Gardener art is ~120 px across at 1.0 -> ~132 px
const TEXT_X := 186.0                           # left edge of the right-hand information column
const PLATE_X := 500.0                          # left edge of the moves plate (160 wide, right edge 660 = right edge of the goal row)
const PLATE_W := 160.0
const TEXT_W := PLATE_X - TEXT_X - 8.0          # 306


static func rects(top: float) -> Dictionary:
	var d := top + HUD_DY
	# One grid: content runs from y 33 to y 175 (12 px of paper above and below, portrait centred on it);
	# left edges of plaque, score and goal medal all at TEXT_X; right edges of moves plate and goal row both at 660.
	return {
		"band": Rect2(FRAME_X, top + HUD_DY + 2.0, FRAME_W, FRAME_H),
		"stage": Rect2(TEXT_X, 33.0 + d, TEXT_W, 42.0),               # wooden plaque, top-aligned with the moves plate
		"score": Rect2(TEXT_X, 80.0 + d, 176.0, 30.0),
		"combo": Rect2(368.0, 76.0 + d, 124.0, 38.0),                  # centred on the score line, clear of the plate; wide enough for "콤보 x10.5"
		"moves_plate": Rect2(PLATE_X, 33.0 + d, PLATE_W, 82.0),       # dark wood plate; title, divider and number sit inside it
		"moves_title": Rect2(PLATE_X, 35.0 + d, PLATE_W, 26.0),
		"moves": Rect2(PLATE_X, 65.0 + d, PLATE_W, 50.0),             # the number is centred in this box (no per-font lift)
		"vine": Rect2(TEXT_X, 127.0 + d, 660.0 - TEXT_X, 46.0),        # its medal (R 25) reaches 2 px beyond: bottom edge 175 = content bottom
		"chapter": Rect2(FRAME_X + FRAME_W * 0.5 - 150.0, 258.0 + top, 300.0, 40.0),   # small chapter pill in the gap between the HUD frame and the board
		"time": Rect2(TEXT_X, 189.0 + d, 660.0 - TEXT_X, 46.0),   # same left/right edges as the goal bar; wooden clock plate hanging over the bottom bar of the frame (timed stages only)
	}
