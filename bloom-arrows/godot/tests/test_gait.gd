extends TestCase
## The gardener's walk: the boot that carries her stays on its point of the ground, the step goes on when she turns, nothing teleports.

const DT := 1.0 / 60.0
const W := 720.0
const H := 1557.0


func _keys() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(WalkMesh.KEYS))


## Walks `secs` in screen direction `d` as seen in view `v`: {"dist", "slip" (px the standing boot moved), "lands"}.
func _straight(v: int, d: Vector2, secs: float) -> Dictionary:
	var g := Gait.new()
	var px := 0.725
	var pos := Vector2.ZERO
	g.start(pos)
	var dist := 0.0
	var slip := 0.0
	var lands := 0
	var last := Vector2.ZERO
	var lw := -1
	for i in int(secs * 60.0):
		var m := d.normalized() * Gait.full_speed(d, px) * minf(1.0, i / 25.0) * DT
		pos += m
		dist += m.length()
		g.step(DT, pos, v, px)
		if g.landed >= 0:
			lands += 1
		var boot: Vector2 = pos + (WalkMesh.boot(v, g.stands, g.frame) + g.pull[g.stands]) * px
		if g.resting:
			continue
		if lw >= 0 and g.landed < 0:
			slip += boot.distance_to(last)
		last = boot
		lw = g.stands
	return {"dist": dist, "slip": slip, "lands": lands}


## A whole watering trip on the home screen's path: {"dist", "slip", "jump" (largest move of her body in one frame), "home", "secs", "hop" (largest move of the standing boot)}.
func _trip(tap: Vector2, talk_at := -1) -> Dictionary:
	EffectsPref.reduced = false
	var stand := Vector2(PathGuide.stand_x(960.0, W, H, 360.0), 960.0)
	var f := PathGuide.fit(W, H)
	var pl := PathGuide.water_plan(stand, tap, W, H, 0.0, float(f["y"]) + 540.0 * float(f["k"]))
	var m := Mascot.new()
	m.scale = Vector2(2.3, 2.3)
	m._idle_wait = 999.0
	m.water_at(pl["off"], pl["route"], pl["far_dy"], pl["cross"])
	var out := {"dist": 0.0, "slip": 0.0, "jump": 0.0, "home": false, "secs": 0.0, "hop": 0.0, "far": 0.0, "stood": 0}
	var last := Vector2.ZERO
	var at := Vector2.ZERO
	var known := false
	for i in 2400:
		if i == talk_at:
			m.mood = Mascot.Mood.WORRIED
		if talk_at >= 0 and i == talk_at + 120:
			m.mood = Mascot.Mood.IDLE
		m._step_idle(DT)
		out["jump"] = maxf(out["jump"], m.walk.distance_to(at))
		out["dist"] += m.walk.distance_to(at)
		out["far"] = maxf(out["far"], m.walk.length())
		if talk_at >= 0 and i > talk_at and i <= talk_at + 120 and m.walk == at and m.gait.resting and m.gait.view == 0:
			out["stood"] += 1
		at = m.walk
		if m._idle == Mascot.Idle.NONE:
			out["home"] = m.walk == Vector2.ZERO
			out["secs"] = i * DT
			break
		var g := m.gait
		if g.resting:
			known = false
			continue
		var boot: Vector2 = m.walk + (WalkMesh.boot(g.view, g.stands, g.frame) + g.pull[g.stands]) * m._px()
		if known and g.landed < 0:
			out["slip"] += boot.distance_to(last)
			out["hop"] = maxf(out["hop"], boot.distance_to(last))
		last = boot
		known = true
	m.free()
	return out


func test_every_walking_picture_has_its_boots_measured() -> void:
	var k := _keys()
	for v in 16:
		var n := Turntable.walk_count(v)
		var e: Dictionary = k[str(v)]
		eq((e["a"] as Array).size(), n, "view %d boot a" % v)
		eq((e["b"] as Array).size(), n, "view %d boot b" % v)
		eq((e["hat"] as Array).size(), n, "view %d hat" % v)
		for f in n:
			eq(int(e["w"]), ArtLib.tex("gw_%d_%d" % [v, f]).get_width(), "view %d frame %d width" % [v, f])
	for s in ["gs_0", "gm_wave", "gm_cheer", "gm_oops", "gm_worried", "gm_sad", "gm_blink", "gp_prepare", "gp_water", "gp_prepare_l", "gp_water_l"]:
		if ArtLib.has(s):
			check(k.has(s), "%s is measured" % s)
			eq(int(k[s]["w"]), ArtLib.tex(s).get_width(), "%s width" % s)


## Seen from behind, a boot that is farther ahead is painted higher up: the boot that lands comes down behind her step by step, while the other one
## is lifted and put down ahead of her. (The sheet was drawn with two of its cells swapped: tools/import_v4_sheets.py, CELL_ORDER.)
func test_walking_away_the_boots_take_turns() -> void:
	var n: int = (WalkMesh.keys(8)["a"] as Array).size()
	eq(n, 8, "the back view walks in eight pictures")
	if n != 8:
		return
	for w in 2:
		var start := 4 * w
		for i in range(1, 4):
			var now := WalkMesh.boot(8, w, start + i).y
			check(now >= WalkMesh.boot(8, w, start).y + 15.0, "boot %d, picture %d: it stands nearer to us than where it landed" % [w, start + i])
			check(WalkMesh.boot(8, 1 - w, start + i).y < now - 15.0, "boot %d, picture %d: the other one is in the air" % [w, start + i])
		check(WalkMesh.boot(8, 1 - w, start).y > WalkMesh.boot(8, w, start).y + 15.0, "picture %d: boot %d lands ahead of the other one" % [start, w])


func test_the_measured_boots_ship_with_the_game() -> void:
	check(ResourceLoader.exists(WalkMesh.KEYS), "it is a resource, so the export takes it along")
	var cfg := ConfigFile.new()
	eq(cfg.load("res://export_presets.cfg"), OK)
	for i in 2:
		check(not String(cfg.get_value("preset.%d" % i, "exclude_filter", "")).contains("data/"), "preset %d does not leave the data out" % i)


func test_the_standing_boot_does_not_slide_on_a_straight_walk() -> void:
	for c in [[0, 0.0, 1.0], [2, 0.92, 0.39], [4, 1.0, 0.0], [6, 0.92, -0.39], [8, 0.0, -1.0], [13, -0.92, -0.39], [9, -1.0, 0.0], [10, -0.92, 0.39]]:
		var r := _straight(c[0], Vector2(c[1], c[2]), 6.0)
		check(float(r["slip"]) < float(r["dist"]) * 0.05, "view %d: the standing boot moved %.0f px on a walk of %.0f px" % [c[0], r["slip"], r["dist"]])
		check(absi(int(r["lands"]) - int(6.0 * Gait.BEAT * 2.0)) <= 2, "view %d: an even beat (%d steps)" % [c[0], r["lands"]])


## Seen from behind her legs can cross while she walks aslant: the leg nearer to us must lie over the other one, never the other way round.
func test_the_nearer_leg_is_drawn_over_the_other_one() -> void:
	for n in WalkMesh.keys(8)["a"].size():
		var g := WalkMesh._grid(8, n)
		var near: String = "a" if WalkMesh.boot(8, 0, n).y > WalkMesh.boot(8, 1, n).y else "b"
		var far := "b" if near == "a" else "a"
		var ix: PackedInt32Array = g["idx"]
		var last_far := -1
		var first_near := ix.size()
		for t in range(0, ix.size(), 3):
			var wn := 0.0
			var wf := 0.0
			for j in 3:
				wn += float(g[near][ix[t + j]])
				wf += float(g[far][ix[t + j]])
			if wn > 1.5 and wn > wf:
				first_near = mini(first_near, t)
			elif wf > 1.5 and wf > wn:
				last_far = t
		check(last_far >= 0 and last_far < first_near, "picture %d: far leg up to %d, near leg from %d" % [n, last_far, first_near])


## She may head up to 30 degrees off the painted direction: then the painted stride and the way she goes differ most.
func test_the_standing_boot_does_not_slide_when_she_walks_aslant() -> void:
	for spec in [[0, 22.5], [2, 22.5], [2, 67.5], [6, 112.5], [8, 157.5], [8, 202.5], [10, 292.5], [13, 247.5]]:
		var r := _straight(spec[0], Turntable.screen_dir(spec[1]), 6.0)
		check(r["slip"] < 0.04 * r["dist"], "view %d heading %.1f: slid %.0f of %.0f px" % [spec[0], spec[1], r["slip"], r["dist"]])


func test_the_standing_boot_stays_put_on_a_whole_trip_with_turns() -> void:
	for tap in [Vector2(560.0, 700.0), Vector2(150.0, 860.0), Vector2(360.0, 600.0), Vector2(700.0, 940.0)]:
		var r := _trip(tap)
		check(r["home"], "she comes home from %s" % tap)
		check(float(r["slip"]) < float(r["dist"]) * 0.15, "%s: the standing boot moved %.0f px on a trip of %.0f px" % [tap, r["slip"], r["dist"]])
		check(float(r["hop"]) < 12.0, "%s: it never hops (%.1f px)" % [tap, r["hop"]])
		check(float(r["jump"]) < 8.0, "%s: her body never jumps (%.1f px in a frame)" % [tap, r["jump"]])


func test_the_step_goes_on_when_the_view_changes() -> void:
	var order := [0, 1, 2, 3, 4, 5, 6, 7, 8, 14, 13, 12, 9, 11, 10, 15, 0]
	var g := Gait.new()
	g.start(Vector2.ZERO)
	for i in 30:
		g.step(DT, Vector2.ZERO, 0, 0.725, 1.0, Vector2(0.0, 1.0))
	var worst := 0.0
	for k in range(1, order.size()):
		for i in 7:
			var before: Vector2 = g.ground[g.stands]
			g.step(DT, Vector2.ZERO, order[k], 0.725, 1.0, Vector2(0.0, 1.0))
			if g.landed < 0:
				worst = maxf(worst, before.distance_to(g.ground[g.stands]))
	check(worst < 40.0, "on a full turn on the spot the standing boot stays about where it is (%.0f px)" % worst)


func test_called_on_the_way_she_stops_and_then_goes_on() -> void:
	var plain := _trip(Vector2(560.0, 700.0))
	var talk := _trip(Vector2(560.0, 700.0), 110)
	check(talk["home"], "she still finishes the trip")
	eq(snappedf(float(talk["far"]), 1.0), snappedf(float(plain["far"]), 1.0), "she reaches the flowers all the same")
	check(float(talk["jump"]) < 8.0, "she does not slide home (%.1f px in a frame)" % talk["jump"])
	check(int(talk["stood"]) > 30, "she stands facing us while she talks (%d frames)" % talk["stood"])


func test_she_speeds_up_and_slows_down() -> void:
	EffectsPref.reduced = false
	var m := Mascot.new()
	m.scale = Vector2(2.3, 2.3)
	m._idle_wait = 999.0
	m.water_at(Vector2(0.0, 300.0))
	var speeds := PackedFloat32Array()
	var at := Vector2.ZERO
	for i in 600:
		m._step_idle(DT)
		speeds.append(m.walk.distance_to(at) / DT)
		at = m.walk
		if int(m._trip_part()["n"]) == 2:
			break
	var top := 0.0
	var worst := 0.0
	for i in range(1, speeds.size()):
		top = maxf(top, speeds[i])
		worst = maxf(worst, absf(speeds[i] - speeds[i - 1]))
	check(top > 60.0, "she walks (%.0f px/s)" % top)
	check(worst < top * 0.2, "the speed never changes at once (%.0f of %.0f px/s)" % [worst, top])
	m.free()


func test_her_boots_stay_on_the_ground_while_she_breathes() -> void:
	var still := WalkMesh.bend("gs_0", 0, Vector2.ZERO, Vector2.ZERO)
	var bent := WalkMesh.bend("gs_0", 0, Vector2.ZERO, Vector2.ZERO, Vector2(6.0, 12.0), 30.0)
	var moved := 0.0
	for i in still.size():
		if still[i].y > -45.0:
			check(still[i].distance_to(bent[i]) < 0.6, "a boot point moved %.2f px" % still[i].distance_to(bent[i]))
		moved = maxf(moved, still[i].distance_to(bent[i]))
	check(moved > 10.0, "her upper body does move")


func test_the_hat_keeps_its_size_between_standing_and_walking() -> void:
	var a := WalkMesh.hat("gs_0")
	var b := WalkMesh.hat(0, 3)
	eq(b, a, "the front walking pictures are shown with the standing head")
	var g := WalkMesh.bend(0, 3, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, 0.0, a)
	var p := WalkMesh.bend(0, 3, Vector2.ZERO, Vector2.ZERO)
	check(g[WalkMesh.COLS].x - g[0].x > (p[WalkMesh.COLS].x - p[0].x) * 1.05, "the head row is widened")
	eq(g[g.size() - 1], p[p.size() - 1], "the feet are not")


func test_reduced_effects_keep_her_at_home() -> void:
	var was := EffectsPref.reduced
	EffectsPref.reduced = true
	var m := Mascot.new()
	m.walk = Vector2(40.0, -80.0)
	m._step_idle(DT)
	eq(m.walk, Vector2.ZERO)
	check(m.gait.resting)
	EffectsPref.reduced = was
	m.free()
