class_name Palette
extends RefCounted
## Single source of truth for colours. Tile colours are Okabe-Ito (colour-blind safe) and are ALSO
## distinguished by a unique glyph shape, so colour is never the only cue.

const BG := Color("F7EDD9")           # warm cream
const BG_DEEP := Color("EBDDBF")
const PANEL := Color("26324A")        # night-garden board
const PANEL_WELL := Color("2E2218")   # soil wells under the tiles (dark enough for 3:1 against every tile colour)
const SOIL := Color("4A3A2A")
const STONE := Color("A9A598")
const STONE_LIGHT := Color("CBC7BA")
const STONE_DARK := Color("7F7B6F")
const INK := Color("1F2433")          # dark text / glyph
const PAPER := Color("FFFFFF")
const CREAM_TILE := Color("F3EBD8")   # base of special tiles
const ACCENT := Color("F2A7C3")       # petals / buttons
const BUTTON := Color("8FD07A")       # leaf-green primary button
const BUTTON_EDGE := Color("4E9A4A")
const BTN_CREAM := Color("FFF6DE")     # secondary button (cream paper)
const BTN_CREAM_EDGE := Color("C9A878")
const GOOD := Color("2E9E6B")
const WARN := Color("D55E00")

const TILE_COLORS: Array[Color] = [
	Color("E69F00"),  # 0 orange   - circle
	Color("56B4E9"),  # 1 sky      - diamond
	Color("009E73"),  # 2 green    - triangle
	Color("CC79A7"),  # 3 pink     - star
	Color("D55E00"),  # 4 vermilion- clover
]
const GLYPH_NAMES: Array[String] = ["circle", "diamond", "triangle", "star", "clover"]
const PORTAL_TINTS: Array[Color] = [Color("7FE0E8"), Color("FF9BD2"), Color("B8F27F")]


static func tile_color(color_id: int) -> Color:
	return TILE_COLORS[posmod(color_id, TILE_COLORS.size())]


## Glyph colour with the better contrast against the tile colour (dark ink or white).
static func glyph_color(base: Color) -> Color:
	return INK if ColorMath.contrast(base, INK) >= ColorMath.contrast(base, PAPER) else PAPER


static func lighten(c: Color, amount: float) -> Color:
	return c.lerp(Color.WHITE, amount)


static func darken(c: Color, amount: float) -> Color:
	return c.lerp(Color.BLACK, amount)
