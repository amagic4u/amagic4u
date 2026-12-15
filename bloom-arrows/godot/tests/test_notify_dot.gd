extends TestCase
## One shared notification dot: round, inside its parent, and no other square "dots" sneak back in.


func test_dot_sits_inside_the_parent_corner() -> void:
	for sz in [Vector2(76, 76), Vector2(250, 84), Vector2(200, 110)]:
		var p := Control.new()
		p.size = sz
		var d := NotifyDot.attach(p)
		check(Rect2(Vector2.ZERO, sz).encloses(Rect2(d.position, d.size)), "dot stays inside a %s parent" % sz)
		eq(d.size.x, d.size.y, "dot is a circle, not a rectangle")
		p.free()


func test_no_warning_coloured_color_rects_in_screens() -> void:
	for path in ["res://src/screens/home_screen.gd", "res://src/screens/garden_screen.gd", "res://src/screens/yard_screen.gd"]:
		var src := FileAccess.get_file_as_string(path)
		check(not src.contains("ColorRect.new()\n\t\tdot"), path + " builds no ColorRect dots")
		check(not src.contains("_RoundDot"), path + " uses NotifyDot")
	var home := FileAccess.get_file_as_string("res://src/screens/home_screen.gd")
	check(home.contains("NotifyDot.attach"), "home uses the shared dot")
