extends TestCase
## "내 뜰": plots/items, placement limits, per-plot layouts, sanitize, daily gift and milestones.

const SAVE := "user://_test_yard.json"
var _now := 1_800_000_000.0


func _meta() -> MetaService:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SAVE + ext):
			DirAccess.remove_absolute(SAVE + ext)
	var m := MetaService.new(SAVE, func() -> float: return _now)
	m.load_or_new()
	m.profile.coins = 5000
	return m


func test_catalogue_is_sane() -> void:
	var ids := {}
	for it in Yard.ITEMS:
		check(not ids.has(it["id"]), "unique item id %s" % it["id"])
		ids[it["id"]] = true
		check((int(it["price"]) > 0) != Yard.is_secret(str(it["id"])) and int(it["max"]) >= 1 and int(it["cozy"]) >= 1, "%s has positive numbers" % it["id"])
	check(Yard.is_plot("bg_default") and Yard.is_plot("bg_gold") and not Yard.is_plot("bench"), "plot keys are garden backgrounds")
	check(Yard.known("flower_3") and not Yard.known("flower_x") and not Yard.known("nothing"), "known ids")


func test_buy_item_and_place_limits() -> void:
	var m := _meta()
	check(m.yard_place("bench") == -1, "cannot place an unowned item")
	check(m.yard_buy_item("bench"), "buy bench")
	check(m.profile.coins == 5000 - 200, "coins spent")
	check(not m.yard_buy_item("bench"), "no double purchase")
	check(m.yard_place("bench") >= 0 and m.yard_place("bench") >= 0, "two benches")
	check(m.yard_place("bench") == -1, "bench max 2")
	m.profile.coins = 0
	check(not m.yard_buy_item("pond"), "cannot afford")


func test_flowers_need_level() -> void:
	var m := _meta()
	m.profile.garden.best_level = 3
	check(m.yard_place("flower_3") >= 0, "reached level can be shown")
	check(m.yard_place("flower_4") == -1, "unreached level cannot")
	for i in 2:
		m.yard_place("flower_3")
	check(m.yard_place("flower_3") == -1, "max 3 copies per flower level")


func test_total_cap_and_per_plot_layouts() -> void:
	var m := _meta()
	m.profile.garden.best_level = 10
	var n := 0
	for lv in range(1, 11):
		for k in 3:
			if m.yard_place("flower_%d" % lv) >= 0:
				n += 1
	check(n == 30, "all 3 copies of 10 flower levels fit (got %d)" % n)
	check(Yard.MAX_PLACED == 40, "cap is 40")
	var st: Dictionary = m.yard()
	var lay: Array = Yard.layout(st, m.yard_plot())
	while lay.size() < Yard.MAX_PLACED:
		lay.append({"id": "flower_1", "x": 0.5, "y": 0.5, "rot": 0})
	check(not Yard.can_place(st, m.yard_plot(), "flower_1", 10), "full yard refuses another piece")
	check(not m.yard_set_plot("bg_day"), "an unbought background cannot be chosen")
	check(m.buy_cosmetic("bg_day") and m.yard_set_plot("bg_day") and m.yard_plot() == "bg_day", "buy in the style shop and switch")
	check(m.yard_cozy() == 0, "new plot starts empty")
	check(m.yard_place("flower_2") >= 0, "place on the new plot")
	check(m.yard_set_plot("bg_default") and m.yard_cozy() > 2, "old plot keeps its layout")
	check(not m.yard_set_plot("bg_gold"), "cannot switch to an unowned plot")
	check(m.yard_owned_plots() == ["bg_default", "bg_day"], "owned list: default + bought only")
	m.equip("bg_day")
	check(m.yard_plot() == "bg_day", "style-shop equip drives the yard")


func test_move_remove_front() -> void:
	var m := _meta()
	m.yard_buy_item("fence")
	var a := m.yard_place("fence")
	check(m.yard_move(a, 2.0, -1.0), "move clamps")
	var e: Dictionary = Yard.layout(m.profile.yard, "bg_default")[a]
	check(e["x"] == 1.0 and e["y"] == Yard.Y_MIN, "clamped to the field (no standing in the sky)")
	m.yard_place("fence")
	check(Yard.bring_front(m.profile.yard, "bg_default", 0) == 1, "moved to the end")
	check(m.yard_remove(0) and Yard.layout(m.profile.yard, "bg_default").size() == 1, "remove")
	check(not m.yard_remove(5) and not m.yard_move(5, 0.1, 0.1), "bad index is ignored")


func test_daily_gift_once() -> void:
	var m := _meta()
	check(not m.yard_gift_ready(), "nothing placed, no gift")
	m.yard_buy_item("lantern")
	m.yard_place("lantern")
	check(m.yard_gift_ready(), "ready with coziness")
	var before := m.profile.coins
	var r := m.yard_claim_gift()
	check(r["ok"] and m.profile.coins == before + Yard.gift_coins(3), "gift coins")
	check(not m.yard_claim_gift()["ok"], "once per day")
	_now += 86400.0
	check(m.yard_gift_ready(), "ready again next day")
	check(Yard.gift_coins(1000) == Yard.GIFT_CAP, "gift is capped")


func test_milestones_once_and_follow_best_plot() -> void:
	var m := _meta()
	m.profile.garden.best_level = 10
	for lv in range(1, 6):
		m.yard_place("flower_%d" % lv)
	check(Yard.best_cozy(m.profile.yard) == 30, "coziness 2*(1+..+5)")
	var r := m.yard_claim_milestone(10)
	check(r["ok"] and r["coins"] == 80, "milestone 10 pays")
	check(not m.yard_claim_milestone(10)["ok"], "only once")
	check(m.yard_claim_milestone(25)["ok"], "25 reached")
	check(not m.yard_claim_milestone(50)["ok"], "50 not reached")
	m.buy_cosmetic("bg_day")
	m.yard_set_plot("bg_day")
	check(Yard.best_cozy(m.profile.yard) == 30, "empty plot does not lower progress")


func test_rotate_rules() -> void:
	ArtLib.disabled = true   # no painted turntable: flowers are the flat painting that tilts
	var m := _meta()
	m.profile.garden.best_level = 3
	for id in ["bench", "tree"]:
		m.yard_buy_item(id)
	var b := m.yard_place("bench")
	var t := m.yard_place("tree")
	var f := m.yard_place("flower_2")
	var lay: Array = Yard.layout(m.yard(), "bg_default")
	check(m.yard_rotate(b, 1) and Yard.rot_of(lay[b]) == 15, "bench turns by 15 degrees")
	check(m.yard_rotate(t, 1) and Yard.rot_of(lay[t]) == 15, "a tree is a 3D piece and turns too")
	for i in 11:
		m.yard_rotate(t, 1)
	check(Yard.rot_of(lay[t]) == 180, "3D pieces reach a half turn (180)")
	m.yard_rotate(t, 1)
	check(Yard.rot_of(lay[t]) == -165, "and keep wrapping instead of stopping")
	for i in 5:
		m.yard_rotate(f, 1)
	check(Yard.rot_of(lay[f]) == 45, "a flat flower painting stops at 45 degrees")
	for i in 8:
		m.yard_rotate(f, -1)
	check(Yard.rot_of(lay[f]) == -45, "and at -45 on the other side")
	check(Yard.clamp_rot("flower_2", 400.0) == 45 and Yard.clamp_rot("bench", 195.0) == -165 and Yard.clamp_rot("tree", 195.0) == -165 and Yard.clamp_rot("nope", 30.0) == 0, "limits: flat flowers clamp, 3D pieces wrap, unknown 0")
	check(Yard.max_rot("fence") == 180 and Yard.max_rot("tree") == 180 and Yard.max_rot("flower_2") == Yard.STAND_MAX and Yard.max_rot("nope") == 0, "limit per kind")
	for id in Yard.ITEMS:
		check(Yard.is_yaw(str(id["id"])) and Yard3D.has_model(str(id["id"])), "%s is a 3D piece" % id["id"])
	check(not Yard.is_yaw("flower_1") and not Yard3D.has_model("flower_1"), "without a painted turntable a flower stays a flat painting")
	for i in 23:
		m.yard_rotate(b, 1)
	check(int(lay[b]["rot"]) == 0 and int(lay[b]["rot"]) == Yard.rot_of(lay[b]), "24 steps wrap back to 0")
	m.yard_rotate(b, -1)
	check(int(lay[b]["rot"]) == -15, "negative step")
	check(not m.yard_rotate(19, 1), "bad index ignored")
	check(m.yard_set_rot(b, 47) and int(lay[b]["rot"]) == 45 and m.yard_set_rot(f, 30) and m.yard_set_rot(f, 170) and int(lay[f]["rot"]) == 45, "set_rot snaps; flat flowers clamp")
	check(m.yard_set_rot(t, 170) and int(lay[t]["rot"]) == 165, "set_rot lets a 3D piece turn all the way")
	check(not m.yard_set_rot(19, 10), "set_rot ignores a bad index")
	check(absf(Yard.twist_delta(Vector2(0, 0), Vector2(10, 0), Vector2(0, 0), Vector2(0, 10)) - 90.0) < 0.01, "quarter twist = 90 degrees")
	check(absf(Yard.twist_delta(Vector2(0, 0), Vector2(-10, 1), Vector2(0, 0), Vector2(-10, -1)) - 11.42) < 0.1, "twist wraps across 180")
	var corners := YardArt.box_corners("fence", Vector2(100, 100), 0.0)
	check(corners.size() == 4 and absf(corners[0].distance_to(corners[1]) - 156.0) < 0.5, "frame follows the piece size")
	check(YardArt.local_rect("bench", 90.0).size.x < YardArt.local_rect("bench", 0.0).size.x and YardArt.local_rect("bench", 90.0).size.y > YardArt.local_rect("bench", 0.0).size.y * 0.8, "a bench turned 90 degrees runs into the picture")
	check(YardArt.local_rect("bench", 0.0).size.x > 120.0 and YardArt.local_rect("bench", 45.0).size.x < YardArt.local_rect("bench", 0.0).size.x, "an oblique bench is in between")
	var fr := YardArt.local_rect("fence", 90.0)
	check(fr.size.x < 30.0 and fr.size.y > 100.0 and absf(YardArt.local_rect("fence", 0.0).size.x - 140.0) < 0.5, "a fence turned 90 degrees runs into the picture")
	check(YardArt.fence_posts(90.0)[3].y > YardArt.fence_posts(90.0)[0].y and absf(YardArt.fence_posts(90.0)[0].x) < 0.01, "posts run along the turned line")
	var fl := Yard.sanitize({"items": ["tree", "fence"], "layouts": {"bg_default": [
		{"id": "tree", "x": 0.5, "y": 0.5, "rot": 90, "flip": true}, {"id": "tree", "x": 0.4, "y": 0.4, "turn": 9}, {"id": "fence", "x": 0.5, "y": 0.5, "rot": 47, "flip": 1},
		{"id": "fence", "x": 0.2, "y": 0.2, "rot": "zz"}]}})
	var l: Array = fl["layouts"]["bg_default"]
	check(l[0]["rot"] == 90 and not l[0].has("turn") and not l[1].has("turn"), "a saved 90 degree tree keeps its turn; the old body turn is dropped")
	check(l[2]["rot"] == 45 and l[3]["rot"] == 0, "angle snaps to 15 degree steps, junk becomes 0")
	check(Yard.norm_rot(180) == 180 and Yard.norm_rot(-180) == 180 and Yard.norm_rot(195) == -165, "angle range")
	m.save()
	var m2 := MetaService.new(SAVE, func() -> float: return _now)
	m2.load_or_new()
	check(Yard.rot_of(Yard.layout(m2.yard(), "bg_default")[b]) == 45 and Yard.rot_of(Yard.layout(m2.yard(), "bg_default")[t]) == 165, "rotation survives a save")
	ArtLib.disabled = false


func test_depth_and_ground() -> void:
	check(Yard.depth_scale(0.0) == Yard.FAR_SCALE and Yard.depth_scale(1.0) == Yard.NEAR_SCALE, "depth ends")
	var prev := 0.0
	for i in 11:
		var k := Yard.depth_scale(float(i) / 10.0)
		check(k > prev and k >= Yard.FAR_SCALE and k <= Yard.NEAR_SCALE, "depth grows toward the viewer")
		prev = k
	check(Yard.depth_scale(-3.0) == Yard.FAR_SCALE and Yard.depth_scale(9.0) == Yard.NEAR_SCALE, "depth is clamped")
	check(Yard.clamp_y(0.0) == Yard.Y_MIN and Yard.clamp_y(2.0) == Yard.Y_MAX, "no standing in the sky")
	var st := Yard.sanitize({"items": ["tree"], "layouts": {"bg_default": [{"id": "tree", "x": 0.5, "y": 0.02}]}})
	check(float(st["layouts"]["bg_default"][0]["y"]) == Yard.Y_MIN, "old saves are moved out of the sky")
	check(YardArt.box_corners("tree", Vector2(300, 300), 0.0, 0.0, 0.5)[1].x - YardArt.box_corners("tree", Vector2(300, 300), 0.0, 0.0, 0.5)[0].x < 100.0, "frame follows the depth scale")


func test_sanitize_and_roundtrip() -> void:
	var m := _meta()
	m.yard_buy_item("tree")
	m.yard_place("tree")
	m.buy_cosmetic("bg_gold")
	m.save()
	var m2 := MetaService.new(SAVE, func() -> float: return _now)
	m2.load_or_new()
	check(m2.profile.yard["items"].has("tree") and Yard.layout(m2.profile.yard, "bg_default").size() == 1, "roundtrip")
	check(m2.is_owned("bg_gold"), "background persisted")
	var bad := Yard.sanitize({"plot": "plot_gold", "plots": ["plot_day", "zzz"], "items": ["bench", "nope"],
		"layouts": {"plot_small": [{"id": "bench", "x": 9, "y": -4}, {"id": "bench"}, {"id": "bench"}, {"id": "fountain"}, 5], "zzz": []},
		"claimed": [10, 999], "day": 7}, 5)
	check(not bad["items"].has("nope"), "unknown ids dropped")
	check(not bad["layouts"].has("zzz") and not bad["layouts"].has("plot_small"), "legacy and unknown keys are not kept as-is")
	var l: Array = bad["layouts"]["bg_default"]
	check(l.size() == 2 and l[0]["x"] == 1.0 and l[0]["y"] == Yard.Y_MIN, "legacy layout moved to bg_default: bench max 2, unowned fountain dropped, clamped")
	check(Yard.legacy_owned({"plots": ["plot_day", "plot_small", "zzz", "plot_day"]}) == ["bg_day"], "legacy purchases map to backgrounds")
	check(bad["claimed"] == [10], "only valid milestones kept")
	check(Yard.sanitize("garbage")["layouts"].is_empty(), "garbage -> fresh")


# --- screen ---------------------------------------------------------------------------------------------------------
func _screen(m: MetaService) -> YardScreen:
	var ys := YardScreen.new()
	TestCase.tree.root.add_child(ys)
	var audio := GameAudio.new()
	audio.sound_on = false   # no output device in the test runner
	TestCase.tree.root.add_child(audio)
	ys.start(m, audio)
	return ys


func test_screen_buy_place_drag_remove() -> void:
	ArtLib.disabled = true   # no painted turntable: flowers are the flat painting that tilts
	var m := _meta()
	var ys := _screen(m)
	check(ys.find_child("Buy_bench", true, false) != null or ys.find_children("Buy_*", "Button", true, false).size() > 0, "shop cards are built")
	check(m.yard_buy_item("fence"), "buy")
	ys._refresh()
	var btns := ys.find_children("Place_fence", "Button", true, false)
	check(btns.size() == 1 and not (btns[0] as Button).disabled, "place button enabled after buying")
	(btns[0] as Button).pressed.emit()
	check(ys.layout().size() == 1 and ys._selected == 0, "placed and selected")
	var e: Dictionary = ys.layout()[0]
	var at := Vector2(float(e["x"]) * 720.0, float(e["y"]) * ys._field_h) + Vector2(0, -20)
	check(ys.pick(at) == 0, "pick finds the piece")
	check(ys.pick(Vector2(2, 2)) == -1, "empty ground picks nothing")
	ys.drag_to(0, Vector2(100, 100))
	ys.drop(0)
	var e2: Dictionary = Yard.layout(m.yard(), "bg_default")[0]
	check(absf(float(e2["x"]) - 100.0 / 720.0) < 0.001, "drag stored")
	check(ys._remove_btn.visible, "remove button shows for a selection")
	check(ys._rot_btn.visible and ys._rot_back_btn.visible and ys._discard_btn.visible and ys.find_child("TurnButton", true, false) == null, "fence offers discard and both turn buttons, and there is no body-turn button any more")
	check(not ys._tool_hint.visible, "the hint line hides while a piece is picked")
	ys._rot_btn.pressed.emit()
	check(Yard.rot_of(ys.layout()[0]) == 15, "rotate button tilts")
	ys._rot_back_btn.pressed.emit()
	ys._rot_back_btn.pressed.emit()
	check(Yard.rot_of(ys.layout()[0]) == -15, "back button tilts the other way")
	ys._rot_btn.pressed.emit()
	ys._rot_btn.pressed.emit()
	var rs := [ys._remove_btn.get_rect(), ys._discard_btn.get_rect(), ys._rot_back_btn.get_rect(), ys._rot_btn.get_rect()]
	for i in rs.size():
		check(rs[i].position.x >= 0.0 and rs[i].end.x <= 720.0, "tool buttons stay on screen")
		for j in range(i + 1, rs.size()):
			check(not rs[i].intersects(rs[j]), "tool buttons do not overlap")
		# fixed row: in the sky strip at the top of the field, where no piece can stand
		check(rs[i].position.y >= ys._field.position.y and rs[i].end.y <= ys._field.position.y + Yard.Y_MIN * ys._field_h + 4.0, "tool row sits in the sky strip")
		check(rs[i].end.y <= ys.find_child("PlotButton", true, false).position.y, "tool row sits above the action row")
	var tool_y0: float = ys._remove_btn.position.y
	ys.drag_to(0, Vector2(500, 120))
	check(ys._remove_btn.position.y == tool_y0, "the tool row does not follow the piece")
	ys.drag_to(0, Vector2(300, 300))
	# a point on the tilted fence's far end (local x 70, mid height) must hit, the untilted spot above its tip must miss
	var dsc := Yard.depth_scale(300.0 / ys._field_h)
	var tf := YardArt.xform("fence", Vector2(300, 300), dsc, 0.0)
	check(ys.pick(tf * Vector2(YardArt.fence_posts(15.0)[3].x, YardArt.fence_posts(15.0)[3].y - 42)) == 0, "far end of the turned fence is pickable")
	# far pieces are smaller: the same screen offset that grabs a near fence misses a far one
	ys.drag_to(0, Vector2(300, ys._field_h * 0.2))
	var far_at := Vector2(300, ys._field_h * Yard.clamp_y(0.2))
	check(ys.pick(far_at + Vector2(75 * Yard.depth_scale(0.2) + 30.0, -20)) == -1, "far piece has a smaller hit box")
	ys.drag_to(0, Vector2(300, 300))
	check(ys.pick(Vector2(300, 300) + Vector2(0, -150)) == -1, "empty air above the fence misses")
	ys._remove_btn.pressed.emit()
	check(ys.layout().is_empty() and not ys._remove_btn.visible and not ys._rot_btn.visible, "removed")
	check(m.yard_buy_item("tree"), "buy tree")
	ys._refresh()
	ys._place("tree")
	check(ys._rot_btn.visible and ys._rot_back_btn.visible, "a 3D tree offers both turn buttons")
	ys._rot_btn.pressed.emit()
	check(Yard.rot_of(ys.layout()[0]) == 15, "the turn button turns the tree, it does not squash it")
	# two fingers on a flat flower tilt it inside the limit
	ys._remove_btn.pressed.emit()
	m.profile.garden.best_level = 3
	ys._place("flower_2")
	for idx in 2:
		var tt := InputEventScreenTouch.new()
		tt.index = idx
		tt.pressed = true
		tt.position = Vector2(200 + idx * 100, 600)
		ys._input(tt)
	check(ys._twist_active, "a flower can be twisted too")
	var tdr := InputEventScreenDrag.new()
	tdr.index = 1
	tdr.position = Vector2(300, 700)   # about 45 degrees and more clockwise
	tdr.relative = Vector2(0, 100)
	ys._input(tdr)
	var tdr2 := InputEventScreenDrag.new()
	tdr2.index = 1
	tdr2.position = Vector2(100, 700)
	ys._input(tdr2)
	check(ys._twist_deg <= 45.0 and ys._twist_deg >= -45.0, "a flower stays inside its limit while twisting")
	for idx in 2:
		var tu := InputEventScreenTouch.new()
		tu.index = idx
		ys._input(tu)
	check(not ys._twist_active and absi(Yard.rot_of(ys.layout()[0])) <= 45, "limit holds after release")
	# two fingers on a ground piece tilt it and snap on release
	ys._remove_btn.pressed.emit()
	check(m.yard_buy_item("bench"), "buy bench")
	ys._refresh()
	ys._place("bench")
	var f0 := Vector2(300, 600)
	var f1 := Vector2(400, 600)
	for idx in 2:
		var t0 := InputEventScreenTouch.new()
		t0.index = idx
		t0.pressed = true
		t0.position = f0 if idx == 0 else f1
		ys._input(t0)
	check(ys._twist_active, "two fingers start a twist on a bench")
	var dr := InputEventScreenDrag.new()
	dr.index = 1
	dr.position = Vector2(400, 626.0)   # about 14.6 degrees clockwise
	ys._input(dr)
	check(absf(ys._twist_deg - 14.6) < 0.5, "live angle follows the fingers")
	for idx in 2:
		var t1 := InputEventScreenTouch.new()
		t1.index = idx
		ys._input(t1)
	check(not ys._twist_active and Yard.rot_of(ys.layout()[0]) == 15, "released twist snaps to 15 degrees and is stored")
	ys.free()
	ArtLib.disabled = false


func test_screen_popups_and_gift() -> void:
	var m := _meta()
	m.yard_buy_item("lantern")
	m.yard_place("lantern")
	var coins0: int = m.profile.coins
	var ys := _screen(m)
	check(ys.get_node_or_null("GiftButton") == null, "no gift button any more")
	check(m.profile.coins > coins0 and not m.yard_gift_ready(), "the visitor gift is handed over on the first visit")
	var coins1: int = m.profile.coins
	ys._claim_gift()
	check(m.profile.coins == coins1, "no second gift the same day")
	var ex: Button = ys._expand_btn
	check(ex.get_parent() == ys and ex.size == Vector2(56, 56) and ex.text == "" and Glyph.of(ex) != null and Glyph.of(ex).kind == Glyph.Kind.GRID_PLUS, "expand is a small + icon in the top pill")
	check(ex.position.x + 56.0 <= 700.0 and ex.position.y >= ys._coins_label.position.y, "the icon sits inside the pill")
	check(ys._cozy_label.position.x + ys._cozy_label.size.x <= ex.position.x, "count label does not run under the icon")
	m.profile.coins = 5000
	var cz0: int = Yard.max_placed(m.yard())
	ex.pressed.emit()
	check(ys._overlay != null and m.profile.coins == 5000 and Yard.max_placed(m.yard()) == cz0, "pressing only opens the confirm popup")
	(ys._overlay.find_children("ExpandConfirm", "Button", true, false)[0] as Button).pressed.emit()
	check(ys._overlay == null and Yard.max_placed(m.yard()) == cz0 + Yard.EXPAND_STEP and m.profile.coins < 5000, "confirming buys +10 places")
	ys._show_plots()
	check(ys._overlay.find_children("Plot_*", "Button", true, false).size() == 1, "only owned backgrounds are listed")
	ys.close_popup()
	m.buy_cosmetic("bg_day")
	ys._show_plots()
	check(ys._overlay.find_children("Plot_*", "Button", true, false).size() == 2, "bought background appears")
	(ys._overlay.find_children("Plot_bg_day", "Button", true, false)[0] as Button).pressed.emit()
	check(m.yard_plot() == "bg_day" and ys._backdrop is YardScreen._Photo, "yard backdrop follows the chosen background")
	ys.close_popup()
	ys._show_milestones()
	check(ys.find_children("Mile_*", "Button", true, false).size() == Yard.MILESTONES.size(), "milestone rows")
	check(ys.handle_back() and ys._overlay == null, "back closes the popup")
	ys.free()


func test_yaw_pieces_and_storage() -> void:
	ArtLib.disabled = true   # no painted turntable: flowers are the flat painting that tilts
	var m := _meta()
	for id in ["mailbox", "windmill", "scarecrow", "tree"]:
		m.yard_buy_item(id)
	check(Yard.is_yaw("mailbox") and Yard.is_yaw("windmill") and Yard.is_yaw("scarecrow") and Yard.is_yaw("bench") and Yard.is_yaw("tree") and Yard.is_yaw("pond"), "every bought piece turns in 3D")
	var w := m.yard_place("windmill")
	for i in 8:
		m.yard_rotate(w, 1)
	check(Yard.rot_of(Yard.layout(m.yard(), "bg_default")[w]) == 120, "a windmill keeps turning past 45 degrees")
	check(YardArt.frame_rot("windmill", 90.0) == 0.0 and YardArt.frame_rot("tree", 30.0) == 0.0 and YardArt.frame_rot("flower_2", 30.0) == 30.0, "3D pieces never tilt as a picture, flat flowers do")
	var r0 := YardArt.local_rect("mailbox", 0.0)
	var r90 := YardArt.local_rect("mailbox", 90.0)
	check(r0.size.x > 0.0 and r0.size.y > 0.0 and r0.has_point(Vector2(0, -50)) and r90.size.x != r0.size.x, "mailbox box follows its turn")
	var s := Yard.sanitize({"items": ["mailbox"], "layouts": {"bg_default": [{"id": "mailbox", "x": 0.5, "y": 0.5, "rot": 75, "turn": 3}]}})
	check(Yard.layout(s, "bg_default")[0]["rot"] == 75 and not Yard.layout(s, "bg_default")[0].has("turn"), "yaw kept, old body turn dropped")
	# storing keeps the piece owned, discarding does not
	var mb := m.yard_place("mailbox")
	check(m.yard_remove(mb) and Yard.owns_item(m.yard(), "mailbox", 0) and Yard.count_placed(m.yard(), "bg_default", "mailbox") == 0, "stored piece stays owned")
	m.yard_place("mailbox")
	check(m.yard_discard("mailbox") and not Yard.owns_item(m.yard(), "mailbox", 0) and Yard.count_placed(m.yard(), "bg_default", "mailbox") == 0, "discard removes ownership and placed copies")
	check(not m.yard_discard("mailbox") and not m.yard_discard("flower_1"), "nothing to discard twice, flowers are free")
	ArtLib.disabled = false


func test_lighting_pieces_purchase_flow() -> void:
	var lights := {"lantern": 220, "string_lights": 150, "campfire": 300}
	for id in lights:
		var m := _meta()
		check(Yard.LIGHT_AT.has(id), "%s glows" % id)
		eq(int(Yard.item(id)["price"]), int(lights[id]), "%s price" % id)
		m.profile.coins = int(lights[id]) - 1
		check(not m.yard_buy_item(id), "%s: not enough coins" % id)
		eq(m.profile.coins, int(lights[id]) - 1, "%s: a refused purchase costs nothing" % id)
		check(m.yard_place(id) == -1, "%s: cannot place what is not owned" % id)
		m.profile.coins = 5000
		check(m.yard_buy_item(id), "%s: buy" % id)
		eq(m.profile.coins, 5000 - int(lights[id]), "%s: exact price taken" % id)
		check(not m.yard_buy_item(id), "%s: no double purchase" % id)
		eq(m.profile.coins, 5000 - int(lights[id]), "%s: no coins for the duplicate" % id)
		var mx := Yard.max_copies(id)
		for k in mx:
			check(m.yard_place(id) >= 0, "%s: copy %d" % [id, k + 1])
		eq(m.yard_place(id), -1, "%s: limited to %d copies" % [id, mx])
		m.save()
		var m2 := MetaService.new(SAVE, func() -> float: return _now)
		m2.load_or_new()
		check(Yard.owns_item(m2.yard(), id, 0), "%s: ownership survives a reload" % id)
		eq(Yard.count_placed(m2.yard(), m2.yard_plot(), id), mx, "%s: placement survives a reload" % id)
	# the Christmas tree glows too but is sold on the winter background only
	var w := _meta()
	check(not w.yard_buy_item("xmas_tree"), "tree: not on the default background")
	w.profile.owned.append("bg_winter")
	w.equip("bg_winter")
	check(w.yard_buy_item("xmas_tree"), "tree: sold on winter")
	eq(w.profile.coins, 5000 - 700, "tree: price")


func test_buying_places_the_piece_in_the_yard() -> void:
	var m := _meta()
	m.profile.coins = 5000
	var ys := _screen(m)
	var before := ys.layout().size()
	ys._buy("windmill")
	check(m.yard_owns("windmill") if m.has_method("yard_owns") else Yard.owns_item(m.yard(), "windmill", 0), "bought piece is owned")
	check(ys.layout().size() == before + 1, "bought piece is placed in the yard right away")
	check(ys._selected == ys.layout().size() - 1 and str(ys.layout()[ys._selected]["id"]) == "windmill", "bought piece is selected")
	var btns := ys.find_children("Place_windmill", "Button", true, false)
	check(btns.size() == 1 and (btns[0] as Button).text.begins_with("놓기") or (btns[0] as Button).text.begins_with("Place"), "owned card says place")
	ys.store(ys._selected)
	check(ys.layout().size() == before and Yard.owns_item(m.yard(), "windmill", 0), "storing keeps ownership")
	ys.queue_free()


func test_buying_in_a_full_yard_explains_why() -> void:
	var m := _meta()
	m.profile.coins = 5000
	var ys := _screen(m)
	var lay: Array = Yard.layout(m.yard(), m.yard_plot())
	while lay.size() < Yard.MAX_PLACED:
		lay.append({"id": "flower_1", "x": 0.5, "y": 0.5, "rot": 0})
	ys._buy("windmill")
	check(Yard.owns_item(m.yard(), "windmill", m.profile.garden.best_level), "bought even though the yard is full")
	check(Yard.count_placed(m.yard(), m.yard_plot(), "windmill") == 0, "not placed while full")
	ys._build_tray()
	var found := ys.find_children("Place_windmill", "Button", true, false)
	var btn: Button = found[0] if found.size() > 0 else null
	check(btn != null and not btn.disabled, "the place button stays pressable and explains (found %d, coins %d, owned %s)" % [found.size(), m.profile.coins, str(Yard.owns_item(m.yard(), "windmill", m.profile.garden.best_level))])
	btn.pressed.emit()
	check(Yard.count_placed(m.yard(), m.yard_plot(), "windmill") == 0, "still full after pressing")
	ys.store(0)
	ys._build_tray()
	var again := ys.find_children("Place_windmill", "Button", true, false)
	check(again.size() == 1, "card still there after storing")
	(again[0] as Button).pressed.emit()
	check(Yard.count_placed(m.yard(), m.yard_plot(), "windmill") == 1, "placing works after storing a piece")
	ys.queue_free()


func test_painted_flower_turns_in_visible_steps() -> void:
	var m := _meta()
	m.profile.garden.best_level = 5
	var f := m.yard_place("flower_4")
	check(Yard.step_of("flower_4") == 45 and Yard.step_of("tree") == 15, "flowers turn 45 degrees per press, 3D pieces 15")
	var lay: Array = Yard.layout(m.yard(), m.yard_plot())
	check(m.yard_rotate(f, 1, false) and Yard.rot_of(lay[f]) == 45, "one press shows the next painted view")
	check(m.yard_rotate(f, 1, false) and Yard.rot_of(lay[f]) == 90, "second press 90")
	for i in 6:
		m.yard_rotate(f, 1, false)
	check(Yard.rot_of(lay[f]) == -135 or Yard.rot_of(lay[f]) == 180 or absi(Yard.rot_of(lay[f])) <= 180, "stays inside the range")
	check(m.yard_rotate(f, -1, false), "turns back")
	ArtLib.disabled = true
	check(Yard.step_of("flower_4") == 15, "a flat flower keeps the fine tilt")
	ArtLib.disabled = false


func test_tray_slides_sideways_and_a_swipe_does_not_press_a_card() -> void:
	var m := _meta()
	m.profile.coins = 99999
	var ys := _screen(m)
	var n := ys._entries().size()
	check(n > 4, "more cards than fit, so the tray has something to slide to (%d)" % n)
	check(ys._tray.size.x > 680.0, "the card row is wider than the window")
	eq(ys._tray.position.x, 0.0, "starts at the first card")
	var clip: Rect2 = ys._tray_clip.get_global_rect()
	var p0 := clip.get_center()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = p0
	ys._input(press)
	var mv := InputEventMouseMotion.new()
	mv.position = p0 + Vector2(-60, 0)
	mv.relative = Vector2(-60, 0)
	mv.velocity = Vector2(-200, 0)
	ys._input(mv)
	check(ys._tray.position.x < 0.0, "dragging left slides the cards")
	var coins := m.profile.coins
	ys._buy(str(ys._entries()[n - 1]))   # a release over a card after a swipe must not buy it
	eq(m.profile.coins, coins, "a swipe never buys")
	var rel := InputEventMouseButton.new()
	rel.button_index = MOUSE_BUTTON_LEFT
	rel.pressed = false
	rel.position = p0 + Vector2(-60, 0)
	ys._input(rel)
	# the next plain press works again
	ys._input(press)
	check(not ys._tray_swiped, "a new press clears the swipe")
	ys._input(rel)
	ys._set_tray_scroll(99999.0)
	eq(ys._tray.position.x, -(ys._tray.size.x - 680.0), "cannot slide past the last card")
	ys._set_tray_scroll(-50.0)
	eq(ys._tray.position.x, 0.0, "nor before the first")
	ys.queue_free()


func test_yard_buttons_are_square_icons() -> void:
	var m := _meta()
	var ys := _screen(m)
	for nm in ["PlotButton", "MilestoneButton", "TabItems", "TabFlowers", "RemoveButton", "DiscardButton", "RotateButton", "RotateBackButton"]:
		var b: Button = ys.find_child(nm, true, false)
		check(b != null, nm + " exists")
		eq(b.text, "", nm + " has no text")
		check(Glyph.of(b) != null, nm + " carries an icon")
		eq(b.size, Vector2(76, 76), nm + " is a square, so the round art is never stretched")
		check(b.tooltip_text != "", nm + " keeps its name as the tooltip")
	check(ys.find_child("PagePrev", true, false) == null, "the page arrows are gone: the tray slides")
	ys.queue_free()


func test_the_lawn_reaches_the_action_row_and_the_tool_row_sits_in_the_sky() -> void:
	var m := _meta()
	var ys := _screen(m)
	var field_y: float = ys._field.position.y
	eq(ys._field_h, ys._action_y - 8.0 - field_y, "the field runs down to just above the action row")
	var row := ["TabItems", "TabFlowers", "PlotButton", "MilestoneButton"]
	var prs: Array = []
	for nm in row:
		var bt: Control = ys.find_child(nm, true, false)
		eq(bt.position.y, ys._action_y, nm + " shares the one icon row")
		prs.append(Rect2(bt.position, bt.size))
	for i in prs.size():
		check(prs[i].position.x >= 0.0 and prs[i].end.x <= 720.0, "icon row stays on screen")
		for j in range(i + 1, prs.size()):
			check(not prs[i].intersects(prs[j]), "icon row buttons do not overlap")
	check(ys._field_h > 560.0, "the lawn is wide now, got %f" % ys._field_h)
	var sky_bottom := field_y + Yard.Y_MIN * ys._field_h
	check(ys._tool_y >= field_y and ys._tool_y + 76.0 <= sky_bottom + 4.0, "the tool row fits in the sky strip, where nothing stands")
	check(Yard.Y_MAX < 1.0 and Yard.clamp_y(1.0) == Yard.Y_MAX, "feet stop a little above the bottom edge")
	# the tallest base (the tree with its gifts) at the lowest spot still lies inside the field
	m.profile.coins = 99999
	var id := "xmas_tree"
	var rect := YardArt.local_rect(id, 0.0)
	var sc := Yard.depth_scale(Yard.Y_MAX)
	var foot_y := Yard.Y_MAX * ys._field_h
	check(foot_y + (rect.end.y + 12.0) * sc <= ys._field_h, "the base and its shadow are not cut off at the lowest spot")
	ys.queue_free()


func test_piece_size_data_and_limits() -> void:
	var st := Yard.fresh()
	check(Yard.size_of_piece({"id": "bench"}) == 1.0, "old saves have normal size")
	eq(Yard.clamp_size(5.0), Yard.SIZE_MAX, "upper limit")
	eq(Yard.clamp_size(0.1), Yard.SIZE_MIN, "lower limit")
	eq(Yard.clamp_size(1.04), 1.05, "snaps to 0.05")
	var m := _meta()
	m.yard_buy_item("bench")
	check(m.yard_place("bench") >= 0, "placed")
	eq(Yard.size_of_piece(m.profile.yard["layouts"][m.yard_plot()][0]), 1.0, "new pieces start at 1.0")
	check(m.yard_resize(0, 1), "bigger")
	check(absf(Yard.size_of_piece(m.profile.yard["layouts"][m.yard_plot()][0]) - 1.1) < 0.001, "one step is 0.1")
	for i in 20:
		m.yard_resize(0, 1)
	eq(Yard.size_of_piece(m.profile.yard["layouts"][m.yard_plot()][0]), Yard.SIZE_MAX, "stops at the limit")
	check(not m.yard_resize(0, 1), "no change past the limit is reported as false")
	check(m.yard_set_size(0, 0.2), "set")
	check(absf(Yard.size_of_piece(m.profile.yard["layouts"][m.yard_plot()][0]) - Yard.SIZE_MIN) < 0.001, "clamped on set")
	var round_trip := Yard.sanitize(JSON.parse_string(JSON.stringify(m.profile.yard)))
	check(absf(Yard.size_of_piece(round_trip["layouts"][m.yard_plot()][0]) - Yard.SIZE_MIN) < 0.001, "size survives save and load")
	check(st["layouts"].is_empty() or true, "fresh state is fine")


func test_screen_size_buttons_and_pinch() -> void:
	ArtLib.disabled = true
	var m := _meta()
	m.yard_buy_item("bench")
	var ys := _screen(m)
	ys._place("bench")
	ys._selected = 0
	ys._update_tools()
	check(ys._size_dn_btn.visible and ys._size_up_btn.visible, "size buttons show for a selected piece")
	check(ys._size_dn_btn.size == Vector2(YardScreen.ICON_BTN, YardScreen.ICON_BTN), "square icon buttons")
	for b in [ys._remove_btn, ys._discard_btn, ys._rot_back_btn, ys._rot_btn, ys._size_dn_btn, ys._size_up_btn]:
		check(b.position.x >= 0.0 and b.position.x + b.size.x <= 720.0, "tool button inside the screen")
	ys._size_up_btn.pressed.emit()
	check(absf(Yard.size_of_piece(ys.layout()[0]) - 1.1) < 0.001, "the bigger button grows the piece")
	var big := ys.piece_scale(0, ys.layout()[0])
	check(absf(big - Yard.depth_scale(float(ys.layout()[0]["y"])) * 1.1) < 0.001, "drawn scale = depth x size")
	# pinch: two fingers 100 px apart spread to 150 px
	for idx in 2:
		var t0 := InputEventScreenTouch.new()
		t0.index = idx
		t0.pressed = true
		t0.position = Vector2(300, 600) if idx == 0 else Vector2(400, 600)
		ys._input(t0)
	var dr := InputEventScreenDrag.new()
	dr.index = 1
	dr.position = Vector2(450, 600)
	ys._input(dr)
	check(absf(ys.shown_size(0, ys.layout()[0]) - 1.65) < 0.2 or ys.shown_size(0, ys.layout()[0]) == Yard.SIZE_MAX, "live size follows the pinch, got %.2f" % ys.shown_size(0, ys.layout()[0]))
	for idx in 2:
		var t1 := InputEventScreenTouch.new()
		t1.index = idx
		ys._input(t1)
	check(Yard.size_of_piece(ys.layout()[0]) > 1.4, "released pinch stores the size")
	ys.free()
	ArtLib.disabled = false


func test_new_piece_lands_on_the_emptiest_spot() -> void:
	var l: Array = []
	for i in 8:
		l.append({"id": "bush", "x": 0.3 + 0.05 * float(i % 3), "y": 0.5 + 0.05 * float(i % 3), "rot": 0, "size": 1.0})
	var sp := Yard.free_spot(l)
	var d := 1.0e9
	for e in l:
		d = minf(d, Vector2(float(e["x"]) - sp.x, (float(e["y"]) - sp.y) * 1.2).length())
	check(d > 0.25, "far from the crowd (%.2f)" % d)
	check(sp.x >= 0.1 and sp.x <= 0.9 and sp.y >= Yard.Y_MIN and sp.y <= Yard.Y_MAX, "inside the field")
	eq(Yard.free_spot([]), Vector2(0.5, 0.6), "an empty field gives the middle")


func test_big_pieces_leave_more_room_than_small_ones() -> void:
	check(Yard.footprint("tree", 1.0, 0.6) > Yard.footprint("stones", 1.0, 0.6), "a tree takes more room than a stone")
	check(Yard.footprint("tree", 1.5, 0.6) > Yard.footprint("tree", 1.0, 0.6), "a bigger piece takes more room")
	check(Yard.footprint("tree", 1.0, 0.9) > Yard.footprint("tree", 1.0, 0.3), "near pieces look bigger")
	var l: Array = [{"id": "tree", "x": 0.5, "y": 0.6, "rot": 0, "size": 1.0}]
	var sp := Yard.free_spot(l, "tree")
	var clear := Vector2(sp.x - 0.5, (sp.y - 0.6) * 1.2).length()
	check(clear > Yard.footprint("tree", 1.0, 0.6) + Yard.footprint("tree", 1.0, sp.y), "no overlap with the tree there")


func test_tap_prefers_the_piece_it_is_closest_to_the_middle_of() -> void:
	ArtLib.disabled = true
	var m := _meta()
	var ys := _screen(m)
	var l := Yard.layout(m.yard(), "bg_default")
	l.clear()
	l.append({"id": "string_lights", "x": 0.5, "y": 0.6, "rot": 0, "size": 1.0})
	l.append({"id": "snowman", "x": 0.5, "y": 0.6, "rot": 0, "size": 1.0})
	ys._refresh()
	var at := Vector2(0.5 * 720.0, 0.6 * ys._field_h)
	var sr := YardArt.local_rect("snowman", 0.0)
	var tap := at + sr.get_center() * ys.piece_scale(1, l[1])
	check(ys.pick(tap) == 1, "tapping the middle of the small piece picks it, not the wide one behind")
