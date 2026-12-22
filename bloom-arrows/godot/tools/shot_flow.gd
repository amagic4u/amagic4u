extends SceneTree
## godot -s tools/shot_flow.gd -- <screen> <out.png>   screen: home | garden | garden_full | missions | attendance | result | fail
## Renders meta screens with a throw-away profile (fake clock), for visual review.

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var what: String = a[0]
	var out: String = a[1]
	Loc.set_pref(OS.get_environment("SHOT_LANG") if OS.get_environment("SHOT_LANG") != "" else "ko")   # SHOT_LANG=en for English review
	await create_timer(0.2).timeout
	var audio := GameAudio.new()
	root.add_child(audio)
	var now := 1_800_000_000.0
	var meta := MetaService.new("user://_shot_save.json", func() -> float: return now)
	meta.load_or_new()
	if what != "home":
		meta.profile.seeds = 5
		meta.profile.coins = 340
		meta.profile.highest_cleared = 7
		if what == "home_box":
			meta.profile.highest_cleared = 14
	if OS.get_environment("SHOT_COINS") != "":
		meta.profile.coins = int(OS.get_environment("SHOT_COINS"))
	match what:
		"garden_full", "book", "showcase", "garden_wait", "garden_cap", "garden_ready", "garden_buff", "shop", "garden_deco":
			meta.profile.garden.best_level = 7
			for i in 7:
				meta.profile.garden.plant(i, now, true)
			meta.profile.garden.slots[0]["level"] = 3
			meta.profile.garden.slots[1]["level"] = 2
			meta.profile.garden.slots[2]["level"] = 4
			meta.profile.garden.plant(8, now)
			meta.profile.garden.plant(9, now - 100.0)
			meta.profile.garden.slots[0]["variant"] = 1
			for lv in ["3", "5"]:
				meta.profile.garden.variants_seen[lv] = true
			if what == "garden_full":
				meta.profile.garden.activate_buff(now - 20.0)
	if what == "shop" or what == "garden_deco":
		meta.profile.coins = 2500
		meta.buy_cosmetic("plank_sakura")
		meta.buy_cosmetic("bed_moon")
		if what == "garden_deco":
			var bg := OS.get_environment("SHOT_BG") if OS.get_environment("SHOT_BG") != "" else "bg_day"   # e.g. SHOT_BG=bg_night
			meta.buy_cosmetic(bg)
			meta.buy_cosmetic("fx_fireflies")
			for id in ["plank_sakura", "bed_moon", bg, "fx_fireflies"]:
				meta.equip(id)
		else:
			meta.equip("plank_sakura")
	if what == "settings_on":
		meta.profile.reduced_effects = true
	if what == "garden_wait":
		meta.ad_policy.record_watched(AdPolicy.Placement.GARDEN_BOOST)   # one ad just watched: cooldown running
	elif what == "garden_buff":
		meta.profile.garden.activate_buff(now)
	elif what == "garden_cap":
		for i in 9:
			meta.ad_policy.record_watched(AdPolicy.Placement.GARDEN_BOOST)
		meta.ad_policy.state["last_watched"][str(AdPolicy.Placement.GARDEN_BOOST)] = now - 1000.0   # cap reached, cooldown long over
	if what == "card":
		var img := await ShareCard.render(root, 12, 3, 4820)
		img.save_png(out)
		print("saved ", out)
		quit()
		return
	if what == "fx":
		var m3 := MetaService.new("user://_shot_fx.json", func() -> float: return now)
		m3.load_or_new()
		var gs3 := GameScreen.new()
		root.add_child(gs3)
		gs3.start(LevelLoader.load_stage(3)["level"], audio, m3)
		for i in 30:
			await process_frame
		var c0: Vector2 = gs3.view.cell_center(Vector2i(2, 3))
		for i in 6:
			gs3.fx.burst(c0 + Vector2(i * 40 - 100, 0), Palette.tile_color(i % 5), 7)
			gs3.fx.burst(c0 + Vector2(i * 40 - 100, 0), Color("FFE9A8"), 2, 180.0, 3)
		gs3.fx.ring(c0, Color("FF9F1C"), 30, 220, 1.0)
		gs3.fx.ring(c0, Color("FFD36B"), 10, 150, 1.0)
		gs3.fx.float_text(c0 - Vector2(0, 110), "콤보 ×5", Color("FFD36B"), 49)
		for i in 6:
			await process_frame
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		quit()
		return
	if what == "mission":
		var mm := MetaService.new("user://_shot_mission.json", func() -> float: return now)
		mm.load_or_new()
		mm.mark_seen("basic")
		mm.mark_seen("mission")
		mm.mark_seen("time")
		var gs4 := GameScreen.new()
		root.add_child(gs4)
		var st := int(a[2]) if a.size() > 2 else 7
		gs4.start(LevelLoader.load_stage(st)["level"], audio, mm)
		for i in 30:
			await process_frame
		var b: Board = gs4.session.board
		var shape: int = gs4.session.mission_shape
		var cells: Array = []
		match shape:
			Shapes.Kind.LINE:
				cells = [Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3)]
			Shapes.Kind.L:
				cells = [Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3)]
			_:
				cells = [Vector2i(1, 2), Vector2i(2, 2), Vector2i(2, 3), Vector2i(1, 3)]
		for c in cells:
			b.set_tile(c, Tile.arrow(1))
		gs4.view.queue_redraw()
		await process_frame
		if a.size() > 3 and a[3] == "drag":   # a half-drawn path: shows ribbon, dimmed tiles and next candidates
			var part: Array[Vector2i] = []
			part.assign(cells.slice(0, 3))
			gs4._dragging = true
			gs4._path.assign(part)
			gs4.view.set_path(gs4._path)
			for i in 6:
				await process_frame
		if a.size() > 3 and a[3] == "warn":   # last seconds of a time-limited stage
			gs4.session.time_left = 9.4
			for i in 8:
				await process_frame
		if a.size() > 3 and (a[3] == "hint" or a[3] == "shop"):   # hint trail / out-of-hints sheet
			if a[3] == "shop":
				mm.profile.hints = 0
			gs4._on_hint()
			for i in 10:
				await process_frame
		if a.size() > 3 and a[3] == "do":
			gs4._path.assign(cells)
			gs4._commit()
			for i in 22:
				await process_frame
		root.get_texture().get_image().save_png(out)
		print("saved ", out, " shape=", shape)
		quit()
		return
	if what in ["tip", "demo", "story4"]:
		var m := MetaService.new("user://_shot_tip.json", func() -> float: return now)
		m.load_or_new()
		var gs2 := GameScreen.new()
		root.add_child(gs2)
		var stage := 1 if what == "demo" else (4 if what == "story4" else 6)
		if a.size() > 2:
			stage = int(a[2])   # optional 3rd arg: stage number
		gs2.start(LevelLoader.load_stage(stage)["level"], audio, m)
		for i in 40:
			await process_frame
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		quit()
		return
	if what.begins_with("loading"):
		var lv := LoadingView.new()
		root.add_child(lv)
		if what == "loading_busy":
			lv.set_indeterminate("스테이지를 불러오는 중")
		else:
			lv.set_progress(0.62, "정원을 준비하는 중")
		for i in 20:
			await process_frame
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		quit()
		return
	if what.begins_with("ending"):
		meta.profile.garden.best_level = 7
		var en := IntroStory.new()
		en.pages = Story.ENDING
		en.backdrop_meta = meta
		root.add_child(en)
		en.start()
		for i in int(what.trim_prefix("ending")):
			en._advance()
		for i in 130:
			await process_frame
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		quit()
		return
	if what.begins_with("intro"):
		var hs := HomeScreen.new()
		root.add_child(hs)
		hs.start(meta, audio)
		var intro := IntroStory.new()
		root.add_child(intro)
		intro.start()
		for i in int(what.trim_prefix("intro")):
			intro._advance()
		for i in 30:
			await process_frame
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		quit()
		return
	var ads := AdGate.new(meta, MockRewardedAds.new(null))
	var node: Control
	match what:
		"home", "home_box", "gift", "missions", "weekly", "challenge", "daily", "badges", "attendance", "howto", "howto_info", "settings", "settings_on", "home_timed":
			if what == "home_timed":
				meta.profile.highest_cleared = 14
			elif OS.get_environment("SHOT_CLEARED") != "":
				meta.profile.highest_cleared = int(OS.get_environment("SHOT_CLEARED"))
			node = HomeScreen.new()
			node.ads = ads
			root.add_child(node)
			node.start(meta, audio)
			if OS.get_environment("SHOT_TAP") != "":   # a double tap at "x,y": she walks there (use with SHOT_WATER_T)
				var xy := OS.get_environment("SHOT_TAP").split(",")
				node.send_to_water(Vector2(float(xy[0]), float(xy[1])))
				if OS.get_environment("SHOT_WATER_T") != "":
					node.mascot._idle_t = float(OS.get_environment("SHOT_WATER_T"))
			elif OS.get_environment("SHOT_WATER_T") != "":   # freeze the gardener inside her watering trip at this second
				node.mascot.mood = Mascot.Mood.IDLE
				node.mascot._mood_left = 0.0
				node.mascot._idle = Mascot.Idle.WATER
				node.mascot._idle_t = float(OS.get_environment("SHOT_WATER_T"))
			if what == "settings" or what == "settings_on":
				node._show_settings()
			elif what == "howto":
				node._show_how_to()
			elif what == "howto_info":
				node._show_how_to()
				for n in node.find_children("NextButton", "Button", true, false):
					for _i in HowToPanel.page_count():
						n.pressed.emit()
			elif what == "missions":
				var it: Dictionary = meta.profile.missions["items"][0]
				it["progress"] = it["target"]
				node._show_missions()
			elif what == "badges":
				meta.profile.badges = {"first_clear": true, "combo_5": true}
				if OS.get_environment("SHOT_ALL") != "":
					for e in Achievements.LIST:
						meta.profile.badges[e[0]] = true
				meta.profile.stats["clears"] = 12
				node._show_badges()
			elif what == "challenge":
				var cs: Dictionary = meta.challenge_state()
				cs["best_score"] = 4820
				cs["best_stars"] = 2
				cs["attempts"] = 5
				cs["prev_best"] = 3900
				node._show_challenge()
			elif what == "daily":
				var ds: Dictionary = meta.daily_state()
				ds["best_score"] = 3120
				ds["best_stars"] = 3
				ds["attempts"] = 2
				node._show_daily()
			elif what == "weekly":
				meta.profile.streak = {"count": 7, "last_day": meta.today(), "claimed": [3]}
				WeeklyGoals.ensure_week(meta.profile.weekly, meta.today())
				meta.profile.weekly["items"][0]["progress"] = 15
				node._show_weekly()
			elif what == "attendance":
				meta.profile.attendance = {"streak": 2, "last_day": "2027-01-14"}
				node._show_attendance()
			elif what == "gift":
				node._show_gift(MetaService.DAILY_BOX)
		"secret":   # SHOT_PC = garden completion, SHOT_NUM = boards already cleared, SHOT_KIND = 1 moon, 2 seeds, 3 dream
			meta.profile.garden.best_level = 6
			meta.yard()["items"].append_array(["bench", "bush", "pond", "tree"])
			meta.profile.secret["best"] = int(OS.get_environment("SHOT_PC")) if OS.get_environment("SHOT_PC") != "" else 22
			meta.profile.secret["cleared"] = int(OS.get_environment("SHOT_NUM"))
			node = GardenScreen.new()
			root.add_child(node)
			node.start(meta, audio)
			if OS.get_environment("SHOT_CLOSED") == "":
				node._show_secret()
				node._secret.show_kind(int(OS.get_environment("SHOT_KIND")))
		"secret_game":   # SHOT_MODE: tip / play / fly / result, SHOT_NUM = boards already cleared
			var mode := OS.get_environment("SHOT_MODE")
			meta.profile.garden.best_level = 7
			meta.profile.secret["cleared"] = int(OS.get_environment("SHOT_NUM"))
			meta.profile.secret["best"] = 100 if OS.get_environment("SHOT_NUM") != "" else 0
			if mode != "tip":
				meta.profile.seen_tips["butterfly"] = true
				meta.profile.seen_tips["moonlight"] = true
				meta.profile.seen_tips["seeds"] = true
				meta.profile.seen_tips["dream"] = true
			var sg := GameScreen.new()
			sg.ads = ads
			sg.challenge = true
			sg.secret = true
			root.add_child(sg)
			var sk := int(OS.get_environment("SHOT_KIND"))
			if sk > 0:
				meta.profile.secret["best"] = 100
			sg.start(LevelLoader.load_stage(meta.secret_stage(sk))["level"], audio, meta)
			if mode == "result":
				await create_timer(4.0).timeout
				sg._end(true)
				await create_timer(3.5).timeout
			elif mode == "play" or mode == "fly":
				await create_timer(4.0).timeout   # the 3-2-1 is over
				var hp := Hint.find(sg.session.board, Shapes.Kind.NONE, sg.session.marks)
				if mode == "fly":
					sg._path = hp
					sg._commit()
					await create_timer(0.45).timeout
					for i in int(OS.get_environment("SHOT_MORE")):   # some more moves first
						await create_timer(0.6).timeout
						if sg.session.state != PuzzleSession.State.IN_PROGRESS:
							break
						sg._path = Hint.find(sg.session.board, Shapes.Kind.NONE, sg.session.marks)
						sg._commit()
					await create_timer(0.3).timeout
				else:
					sg.view.set_path(hp)
			node = sg
		"garden", "garden_full", "book", "showcase", "garden_wait", "garden_cap", "garden_ready", "garden_buff", "shop", "garden_deco":
			node = GardenScreen.new()
			root.add_child(node)
			node.start(meta, audio)
			node.set_boost_handler(func(): pass, func() -> Dictionary: return ads.status(AdPolicy.Placement.GARDEN_BOOST))
			if OS.get_environment("SHOT_WATER_T") != "":   # freeze the gardener inside her watering trip at this second
				node.mascot.mood = Mascot.Mood.IDLE
				node.mascot._mood_left = 0.0
				node.mascot._trip_to = node._water_offset()
				node.mascot._idle = Mascot.Idle.WATER
				node.mascot._idle_t = float(OS.get_environment("SHOT_WATER_T"))
			if what == "shop":
				node._show_shop()
			if what == "book" or what == "showcase":
				if what == "book":
					meta.profile.garden.best_level = 7
					meta.profile.garden.variants_seen = {"2": true, "3": true, "4": true}
				node._show_book()
			if what == "showcase":
				node._book.open_showcase(int(a[2]) if a.size() > 2 else 5)
				if a.size() > 3 and int(a[3]) > 0:
					node._book._showcase._toggle_variant()
			if what == "garden_full":
				node._selected.assign([3, 4, 5])
				node._refresh()
		"yard", "yard_plots", "yard_mile", "yard_orders", "yard_flowers", "yard_view":
			meta.profile.garden.best_level = 6
			meta.profile.coins = 1500
			for id in ["fence", "bench", "lantern", "bush", "pond", "tree", "windmill", "mailbox", "scarecrow", "string_lights", "snowman", "campfire", "maple", "xmas_tree", "fountain", "stones", "butterfly_house", "butterfly_lamp", "flower_arch", "moon_rabbit", "primrose_bed", "moon_swing", "sprout_cart", "sunflower_pot", "glass_house", "pinwheels", "rainbow_bridge", "carousel"]:
				meta.yard()["items"].append(id)
			if OS.get_environment("SHOT_BG") != "":
				meta.profile.coins += 3000
				meta.buy_cosmetic(OS.get_environment("SHOT_BG"))
				meta.equip(OS.get_environment("SHOT_BG"))
			node = YardScreen.new()
			root.add_child(node)
			node.start(meta, audio)
			var spots := [["tree", 0.18, 0.40], ["windmill", 0.82, 0.38], ["pond", 0.5, 0.62], ["fence", 0.2, 0.86], ["fence", 0.4, 0.88],
				["bench", 0.78, 0.82], ["lantern", 0.62, 0.45], ["bush", 0.1, 0.62], ["flower_3", 0.3, 0.72], ["flower_5", 0.7, 0.68], ["flower_6", 0.55, 0.85], ["mailbox", 0.34, 0.52], ["scarecrow", 0.9, 0.62], ["xmas_tree", 0.08, 0.55], ["snowman", 0.45, 0.4], ["campfire", 0.3, 0.9], ["string_lights", 0.62, 0.7], ["maple", 0.95, 0.4], ["fountain", 0.5, 0.5], ["stones", 0.8, 0.95]]
			if OS.get_environment("SHOT_FLOWERS") == "1":   # all ten flower levels in two rows, big and near
				meta.profile.garden.best_level = 10
				spots = []
				for lv in range(1, 11):
					spots.append([Yard.flower_id(lv), 0.12 + 0.19 * float((lv - 1) % 5), 0.62 if lv <= 5 else 0.9])
			if OS.get_environment("SHOT_BACK") == "1":   # the tall pieces at the very back of the lawn (their tops reach into the sky)
				spots = [["tree", 0.25, 0.18], ["maple", 0.6, 0.18], ["windmill", 0.88, 0.18], ["scarecrow", 0.08, 0.18]]
			if OS.get_environment("SHOT_SECRET") == "1":   # the three secret garden pieces
				spots = [["butterfly_house", 0.2, 0.6], ["flower_arch", 0.5, 0.55], ["butterfly_lamp", 0.8, 0.6], ["moon_rabbit", 0.2, 0.86], ["moon_swing", 0.5, 0.84], ["primrose_bed", 0.8, 0.86]]
			elif OS.get_environment("SHOT_SECRET") == "2":
				spots = [["sprout_cart", 0.2, 0.7], ["glass_house", 0.55, 0.62], ["sunflower_pot", 0.85, 0.75]]
			elif OS.get_environment("SHOT_SECRET") == "3":
				spots = [["pinwheels", 0.16, 0.72], ["rainbow_bridge", 0.5, 0.86], ["carousel", 0.6, 0.55]]
			for sp in spots:
				var idx: int = Yard.place(meta.yard(), meta.yard_plot(), sp[0], 10)
				if idx >= 0:
					meta.yard_move(idx, sp[1], sp[2])
			# every piece turned by SHOT_ROT steps of 15 degrees (default: a mixed set), flowers lean a little
			var lay: Array = Yard.layout(meta.yard(), meta.yard_plot())
			var steps := int(OS.get_environment("SHOT_ROT")) if OS.get_environment("SHOT_ROT") != "" else -1
			for i in lay.size():
				var rid := str(lay[i]["id"])
				if Yard.is_flower(rid):
					meta.yard_rotate(i, steps if (steps >= 0 and OS.get_environment("SHOT_FLOWERS") == "1") else 2)
				elif steps >= 0:
					meta.yard_rotate(i, steps)
				else:
					meta.yard_rotate(i, [0, 3, -3, 6, 1, 5, -2][i % 7])
			node._selected = 0
			node._refresh()
			if what == "yard_plots":
				node._show_plots()
			elif what == "yard_mile":
				node._show_milestones()
			elif what == "yard_orders":
				node._show_orders()
			elif what == "yard_flowers":
				node._set_tab(YardScreen.TAB_FLOWERS)
			elif what == "yard_view":
				var months := [4, 7, 10, 1]
				var se := int(OS.get_environment("SHOT_SEASON")) if OS.get_environment("SHOT_SEASON") != "" else 0
				meta.profile.seen_tips["yard_view"] = true
				if OS.get_environment("SHOT_BG") != "":
					meta.profile.coins += 3000
					meta.buy_cosmetic(OS.get_environment("SHOT_BG"))
					meta.equip(OS.get_environment("SHOT_BG"))
					node._apply_plot()
				node.enter_view({"month": months[se % 4], "hour": 22 if OS.get_environment("SHOT_NIGHT") == "1" else 12})
				var ticks := int(OS.get_environment("SHOT_TICKS")) if OS.get_environment("SHOT_TICKS") != "" else 150
				for i in ticks:
					node.view_tick(1.0 / 30.0)
				if OS.get_environment("SHOT_CLOSE") == "1":
					node.view_press()
					node.view_release()
					node._v_close_t = 999.0   # keep the buttons up until the capture (frames in software GL are slow)
		"pause":
			var gp := GameScreen.new()
			root.add_child(gp)
			gp.start(LevelLoader.load_stage(int(a[2]) if a.size() > 2 else 3)["level"], audio, meta)
			if a.size() > 3 and a[3] == "howto":
				gp._show_how_to()
			else:
				gp._on_pause()
			node = gp
		"board":
			var gb := GameScreen.new()
			gb.ads = ads
			for k in Tips.TIPS.keys():
				meta.profile.seen_tips[k] = true
			meta.profile.seen_tips["mission"] = true
			root.add_child(gb)
			if OS.get_environment("SHOT_DEPTH") != "":
				TileArt.depth = int(OS.get_environment("SHOT_DEPTH"))
			gb.start(LevelLoader.load_stage(int(OS.get_environment("SHOT_STAGE")) if OS.get_environment("SHOT_STAGE") != "" else 1)["level"], audio, meta)
			if OS.get_environment("SHOT_MOVES") != "":   # HUD urgency states: SHOT_MOVES=3 (warning) or 1 (last move)
				gb.session.moves_left = int(OS.get_environment("SHOT_MOVES"))
			if OS.get_environment("SHOT_PROGRESS") != "":   # fraction of the goal already done, 0-100
				var tgt: int = gb.session.objective.target_count
				var part := int(tgt * float(OS.get_environment("SHOT_PROGRESS")) / 100.0)
				if gb.session.objective.type == PuzzleSession.ObjectiveType.COLLECT_COLOR:
					gb.session.collected = part
				else:
					gb.session.score = part
			gb._refresh_hud()
		"result", "fail", "timeout":
			var gs := GameScreen.new()
			gs.ads = ads
			root.add_child(gs)
			gs.start(LevelLoader.load_stage(1)["level"], audio, meta)
			gs._reward = {"coins": 62, "seeds": 2}
			if OS.get_environment("SHOT_CHAPTER") != "":
				gs._reward["chapter"] = Chapters.bonus(int(OS.get_environment("SHOT_CHAPTER")))
			if OS.get_environment("SHOT_YARD") != "":   # a furnished yard in the window, and a chapter gift line
				meta.profile.garden.best_level = 6
				for yid in ["tree", "windmill", "bench", "lantern", "mailbox", "bush"]:
					meta.yard()["items"].append(yid)
					var yi: int = Yard.place(meta.yard(), meta.yard_plot(), yid, 6)
					if yi >= 0:
						meta.yard_move(yi, 0.1 + 0.16 * float(["tree", "windmill", "bench", "lantern", "mailbox", "bush"].find(yid)), 0.6)
				gs._reward["yard_gift"] = {"id": "pond", "coins": 0, "owned": false}
			meta.profile.seeds = 2
			meta.profile.highest_cleared = 8
			if OS.get_environment("SHOT_PLANT") != "":
				meta.profile.first_flower_planted = true
				meta.profile.garden.plant(0, meta.now(), true)
			gs.session.score = 480
			if what == "fail":
				gs.session.moves_left = 0
				gs.session.state = PuzzleSession.State.FAILED
			elif what == "timeout":
				gs.session.score = 672
				gs.session.moves_left = 4
				gs.session.timed_out = true
				gs.session.state = PuzzleSession.State.FAILED
			gs._show_result(what == "result")
	for i in (150 if what.begins_with("yard") else 5):
		await process_frame
	root.get_texture().get_image().save_png(out)
	print("saved ", out)
	for p in ["user://_shot_save.json", "user://_shot_save.json.bak", "user://_shot_save.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	quit(0)
