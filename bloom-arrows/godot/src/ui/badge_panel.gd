class_name BadgePanel
extends Control
## Badge grid: 4 columns x 5 rows inside the popup's safe column. Drawn in code (no art files). Tapping a badge asks the
## owner (`selected` signal) to show its description; locked badges show their progress.

signal selected(index: int)

const COLS := 4
const CELL := Vector2(118, 132)
const GAP := Vector2(16, 10)

var meta: MetaService
var chosen := -1


func setup(p_meta: MetaService, origin: Vector2) -> BadgePanel:
	meta = p_meta
	position = origin
	size = Vector2(COLS * CELL.x + (COLS - 1) * GAP.x, 5 * (CELL.y + GAP.y))
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in Achievements.count():
		var e: Array = Achievements.LIST[i]
		var r := cell_rect(i)
		var nm := UIKit.label(Loc.t(str(e[1])), 22, Palette.INK)
		nm.position = r.position + Vector2(0, 76)
		nm.size = Vector2(CELL.x, 28)
		UIKit.fit(nm)
		nm.set_meta("axis", "grid")
		add_child(nm)
		var done := meta.profile.badges.has(e[0])
		var pg := UIKit.label("✓" if done else "%d/%d" % [Achievements.progress(meta.profile, e), int(e[4])], 20, Palette.GOOD if done else Color("6B5B45"))
		pg.position = r.position + Vector2(0, 102)
		pg.size = Vector2(CELL.x, 26)
		UIKit.fit(pg)
		pg.set_meta("axis", "grid")
		add_child(pg)
	return self


func cell_rect(i: int) -> Rect2:
	return Rect2(Vector2((i % COLS) * (CELL.x + GAP.x), (i / COLS) * (CELL.y + GAP.y)), CELL)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in Achievements.count():
			if cell_rect(i).has_point(event.position):
				chosen = i
				selected.emit(i)
				queue_redraw()
				return


func _draw() -> void:
	for i in Achievements.count():
		var e: Array = Achievements.LIST[i]
		var r := cell_rect(i)
		var done := meta.profile.badges.has(e[0])
		if i == chosen:
			draw_rect(r, Color(1, 0.86, 0.45, 0.35), true)
		var c := r.position + Vector2(CELL.x * 0.5, 36)
		BadgeIcon.draw(self, e[0], c, 33.0, done)
