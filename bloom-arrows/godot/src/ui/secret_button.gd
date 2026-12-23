class_name SecretButton
extends Button
## The garden's completion pill: the sign of the puzzle to play next, "정원 완성도 22%" and a thin bar with a tick where the next secret puzzle opens.

var _st: Dictionary = {"percent": 0, "need": 20, "open": false, "kind": 0}


func setup(sz: Vector2) -> void:
	size = sz
	custom_minimum_size = sz
	focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var b := UIKit.box(Color("FBF3DF") if st != "pressed" else Color("EADDBB"), 38, Color("A86F3E"), 6)
		b.shadow_color = Color(0, 0, 0, 0.18)
		b.shadow_size = 6
		b.shadow_offset = Vector2(0, 3)
		add_theme_stylebox_override(st, b)
	tooltip_text = Loc.t("비밀 정원")
	button_down.connect(func(): modulate = Color(0.94, 0.94, 0.94))
	button_up.connect(func(): modulate = Color.WHITE)


func show_status(st: Dictionary) -> void:
	if st == _st:
		return
	_st = st
	queue_redraw()


func _draw() -> void:
	var open: bool = _st["open"]
	var ink := Ink.new(self)
	icon(ink, Vector2(44, size.y * 0.5), 24.0, int(_st["kind"]), 1.0 if open else 0.55)
	var x0 := 80.0
	var w := size.x - x0 - 34.0
	var text := Loc.t("비밀 퍼즐 열림!") if open else Loc.t("정원 완성도 %d%%") % int(_st["percent"])
	var px := UIKit.fit_font(text, 28, int(w), 20)
	draw_string(UIKit.font(), Vector2(x0, 39), text, HORIZONTAL_ALIGNMENT_LEFT, w, px, Palette.INK)
	bar(ink, Rect2(x0, 48, w, 13), int(_st["percent"]), [int(_st["need"])])
	ink.flush()


## The sign of a secret puzzle kind.
static func icon(ci, at: Vector2, r: float, kind: int, alpha: float = 1.0, done: bool = false) -> void:
	if kind == SecretGarden.Kind.MOON:
		if done:
			MoonArt.flower(ci, at, r * 0.92, 1.0, alpha)
		else:
			MoonArt.crescent(ci, at + Vector2(r * 0.12, 0), r * 0.82, alpha)
	elif kind == SecretGarden.Kind.SEED:
		if done:
			SeedArt.flower(ci, at, r * 0.98, alpha)
		else:
			SeedArt.plant(ci, at - Vector2(0, r * 0.2), r * 1.2, 1.0, alpha)
	elif kind == SecretGarden.Kind.DREAM:
		DreamArt.flower(ci, at, r * 0.92, alpha, done)
	else:
		ButterflyArt.draw(ci, at, r, 1.0, alpha, 2 if done else 0)


## Completion bar with ticks at the percentages in `at`.
static func bar(ci, r: Rect2, percent: int, at: Array) -> void:
	ci.draw_style_box(UIKit.box(Color("D9C79C"), int(r.size.y * 0.5)), r)
	var k := clampf(float(percent) / 100.0, 0.0, 1.0)
	if k > 0.0:
		ci.draw_style_box(UIKit.box(Color("6DB553"), int(r.size.y * 0.5)), Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * k), r.size.y)))
	for a in at:
		var x := r.position.x + r.size.x * float(a) / 100.0
		ci.draw_line(Vector2(x, r.position.y - 3), Vector2(x, r.end.y + 3), Color("7A5230"), 4.0)
