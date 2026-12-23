extends TestCase
## Ink collects many shapes and hands them to the graphics chip as one: same names as the engine's own calls.


func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in range(0, p.size(), 3):
		a += absf((p[i + 1] - p[i]).cross(p[i + 2] - p[i])) * 0.5
	return a


func _box(p: PackedVector2Array) -> Rect2:
	var r := Rect2(p[0], Vector2.ZERO)
	for q in p:
		r = r.expand(q)
	return r


func test_shapes_collect_until_the_flush() -> void:
	var n := Node2D.new()
	var ink := Ink.new(n)
	ink.draw_circle(Vector2(50, 50), 30.0, Color.RED)
	near(_area(ink.points), PI * 900.0, 12.0, "disc area")
	var a := ink.points.size()
	ink.draw_rect(Rect2(10, 10, 20, 5), Color.BLUE)
	near(_area(ink.points.slice(a)), 100.0, 0.01, "rect area")
	eq(ink.points.size(), ink.colors.size(), "a colour per corner")
	eq(ink.points.size() % 3, 0, "whole triangles")
	eq(ink.colors[0], Color.RED, "first shape first")
	eq(ink.colors[a], Color.BLUE, "then the second")
	ink.clear()
	eq(ink.points.size(), 0, "empty again")
	n.free()


func test_polygons_with_a_bay_are_filled_right() -> void:
	var n := Node2D.new()
	var ink := Ink.new(n)
	ink.draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(30, 0), Vector2(30, 30), Vector2(15, 10), Vector2(0, 30)]), Color.WHITE)
	near(_area(ink.points), 600.0, 0.01, "the bay stays empty")
	ink.clear()
	ink.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(1, 0)]), Color.WHITE)
	eq(ink.points.size(), 0, "two points are no shape")
	n.free()


func test_the_transform_moves_what_comes_after_it() -> void:
	var n := Node2D.new()
	var ink := Ink.new(n)
	ink.draw_set_transform(Vector2(100, 0), 0.0, Vector2(2, 1))
	ink.draw_circle(Vector2.ZERO, 10.0, Color.WHITE)
	var b := _box(ink.points)
	near(b.get_center().x, 100.0, 0.1)
	near(b.size.x, 40.0, 0.2)
	near(b.size.y, 20.0, 0.2)
	ink.clear()
	ink.draw_set_transform(Vector2.ZERO)
	ink.draw_rect(Rect2(0, 0, 4, 4), Color.WHITE)
	eq(_box(ink.points), Rect2(0, 0, 4, 4), "back at the origin")
	n.free()


func test_lines_have_their_width_and_a_soft_edge_on_request() -> void:
	var n := Node2D.new()
	var ink := Ink.new(n)
	ink.draw_line(Vector2(0, 0), Vector2(100, 0), Color.WHITE, 6.0)
	near(_area(ink.points), 600.0, 0.01)
	ink.clear()
	ink.draw_polyline(PackedVector2Array([Vector2(0, 0), Vector2(100, 0), Vector2(100, 80)]), Color.WHITE, 6.0, true)
	var solid := 0
	var soft := 0
	for c in ink.colors:
		if c.a > 0.99: solid += 1
		elif c.a < 0.01: soft += 1
	check(solid > 0 and soft > 0 and solid + soft == ink.colors.size(), "the edge fades to nothing: %d solid, %d soft" % [solid, soft])
	n.free()


func test_rounded_boxes() -> void:
	var n := Node2D.new()
	var ink := Ink.new(n)
	ink.box(Rect2(10, 10, 100, 60), 20.0, Color.WHITE)
	var b := _box(ink.points)
	check(b.grow(1.0).encloses(Rect2(10, 10, 100, 60)) and Rect2(10, 10, 100, 60).grow(1.0).encloses(b), "it fills its rectangle: %s" % b)
	ink.clear()
	ink.box(Rect2(10, 10, 100, 60), 20.0, Color(0, 0, 0, 0), 5.0, Color.RED)
	for i in range(0, ink.points.size(), 3):
		var mid := (ink.points[i] + ink.points[i + 1] + ink.points[i + 2]) / 3.0
		if Rect2(22, 22, 76, 36).has_point(mid):
			check(false, "a frame has nothing in the middle, got %s" % mid)
			break
	n.free()


func test_a_stamp_is_drawn_once_and_reused_at_other_places() -> void:
	var n := Node2D.new()
	var ink := Ink.new(n)
	var calls := [0]
	var dot := func(i: Ink) -> void:
		calls[0] += 1
		i.draw_circle(Vector2.ZERO, 10.0, Color.RED)
	ink.stamp(["test dot", 10.0], Vector2(50, 50), dot)
	var one := ink.points.size()
	ink.stamp(["test dot", 10.0], Vector2(150, 50), dot)
	eq(calls[0], 1, "drawn once")
	eq(ink.points.size(), one * 2, "shown twice")
	near(_box(ink.points.slice(one)).get_center().x, 150.0, 0.2, "at the new place")
	ink.stamp(["test dot", 12.0], Vector2.ZERO, dot)
	eq(calls[0], 2, "another key is another stamp")
	n.free()


func test_the_same_box_twice_and_the_store_of_stamps_stays_small() -> void:
	var n := Node2D.new()
	var a := Ink.new(n)
	a.box(Rect2(10, 10, 80, 50), 12.0, Color.BLUE, 3.0, Color.WHITE)
	var b := Ink.new(n)
	b.box(Rect2(110, 10, 80, 50), 12.0, Color.BLUE, 3.0, Color.WHITE)
	eq(a.colors, b.colors, "same colours")
	near(b.points[0].x - a.points[0].x, 100.0, 0.001, "moved by 100")
	for i in 1000:
		b.box(Rect2(0, 0, 20.0 + i, 20), 4.0, Color.RED)
	check(Ink._stamps.size() <= Ink.MAX_STAMPS, "%d stamps kept" % Ink._stamps.size())
	n.free()
