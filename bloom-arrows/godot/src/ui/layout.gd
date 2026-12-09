class_name Layout
extends RefCounted
## Responsive layout for portrait phones and tablets.
## Project uses stretch aspect "expand": the logical viewport is never smaller than 720x1280, and grows in
## width (wide screens, tablets) or height (tall 20:9 / 21:9 phones). UI is built for a 720-wide "content column"
## centred horizontally; scenery fills the whole viewport. Notches and gesture bars shrink the usable area.

const COLUMN_W := 720.0
const MIN_H := 1280.0
const MAX_INSET_TOP := 120.0
const MAX_INSET_BOTTOM := 80.0

## Test hook: when not null, replaces the OS safe-area insets (logical px: x = top, y = bottom).
static var debug_insets: Variant = null


## Pure computation. `vis` = logical viewport size, `win` = window size in physical px,
## `safe` = OS safe area in physical px (Rect2i, screen coordinates), `screen` = physical screen size.
## Returns {w, h, ox (column x offset), top, bottom, scale}.
static func compute(vis: Vector2, win: Vector2i, safe: Rect2i, screen: Vector2i, mobile: bool) -> Dictionary:
	var w := maxf(vis.x, COLUMN_W)
	var h := maxf(vis.y, MIN_H)
	var scale := maxf(0.001, minf(float(win.x) / w, float(win.y) / h)) if win.x > 0 and win.y > 0 else 1.0
	var top := 0.0
	var bottom := 0.0
	if mobile and safe.size.x > 0 and safe.size.y > 0:
		top = clampf(float(safe.position.y) / scale, 0.0, MAX_INSET_TOP)
		bottom = clampf(float(screen.y - safe.end.y) / scale, 0.0, MAX_INSET_BOTTOM)
	return {"w": w, "h": h, "ox": (w - COLUMN_W) * 0.5, "top": top, "bottom": bottom, "scale": scale}


static func of(viewport: Viewport) -> Dictionary:
	var vis := Vector2(float(ProjectSettings.get_setting("display/window/size/viewport_width", 720)),
		float(ProjectSettings.get_setting("display/window/size/viewport_height", 1280)))
	if viewport != null:
		vis = viewport.get_visible_rect().size
	var d := compute(vis, DisplayServer.window_get_size(), DisplayServer.get_display_safe_area(),
		DisplayServer.screen_get_size(), OS.has_feature("mobile"))
	if debug_insets != null:
		d["top"] = float((debug_insets as Vector2).x)
		d["bottom"] = float((debug_insets as Vector2).y)
	return d


## Makes a Control a 720-wide column centred in the viewport. Returns the layout dictionary.
static func apply(c: Control) -> Dictionary:
	var d := of(c.get_viewport())
	c.position = Vector2(d["ox"], 0.0)
	c.size = Vector2(COLUMN_W, d["h"])
	return d
