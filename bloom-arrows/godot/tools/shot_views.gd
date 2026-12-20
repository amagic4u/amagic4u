extends SceneTree
## godot -s tools/shot_views.gd -- <out.png> [phase] [scale] [steps e.g. 0,2,4,6,8] [still 1|0] [background colour e.g. FF00FF]
## The gardener in the chosen facing steps (22.5 degrees each), standing (still 1) or walking at one phase (visual review).

class Sheet:
	extends Node2D
	var phase := 0.0
	var sc := 1.45
	var steps: Array = []
	var still := true
	var bg := Color("789F64")
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 2400, 1000), bg)
		var n := steps.size()
		for k in n:
			var pk := GardenerRig.set_for(22.5 * float(steps[k]))
			var v := Vector2(sc * (-1.0 if bool(pk["mirror"]) else 1.0), sc)
			var base := Transform2D(0.0, v, 0.0, Vector2(2400.0 / float(n) * (float(k) + 0.5), 960.0))
			GardenerRig.draw(self, base, phase, 0.0, 0, 0.0, 0.0, 1.0, {"wave": 0.0, "droop": 0.0} if still else {}, String(pk["view"]))
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_line(Vector2(0, 960), Vector2(2400, 960), Color(1, 0, 0, 0.5), 1.0)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	await create_timer(0.2).timeout
	var s := Sheet.new()
	s.phase = float(args[1]) if args.size() > 1 else 0.0
	s.sc = float(args[2]) if args.size() > 2 else 1.45
	var list := String(args[3]) if args.size() > 3 else "0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15"
	for t in list.split(","):
		s.steps.append(int(t))
	s.still = String(args[4]) != "0" if args.size() > 4 else true
	if args.size() > 5:
		s.bg = Color(String(args[5]))
	root.add_child(s)
	root.size = Vector2i(2400, 1000)
	await create_timer(0.5).timeout
	root.get_texture().get_image().save_png(args[0])
	quit()
