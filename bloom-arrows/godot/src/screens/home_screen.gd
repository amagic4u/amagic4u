class_name HomeScreen
extends Control
## Title/home: play next stage, garden, daily missions, attendance, settings. Red dots show claimable rewards.

signal play_requested
signal challenge_requested
signal daily_requested
signal garden_requested
signal story_requested
signal ending_requested
signal language_changed

var meta: MetaService
var ads: AdGate
var _box_btn: Button
var audio: GameAudio
var mascot: Mascot
var _stand := Vector2.ZERO        # where her soles are on screen (home position)
var _walk_top := 0.0              # highest screen y she may be sent to water at
var _last_tap_ms := -10000
var _last_tap := Vector2.ZERO
var _overlay: Control
var _lay: Dictionary = {}
var _card_y := 0.0   # top of the open popup card (content is positioned relative to it)
var _top := 0.0
var _mid := 0.0   # vertical shift of centre content
var _by := 0.0    # vertical shift of bottom content
var _badges := {}
var _challenge_btn: Button
var _challenge_dot: Control
var _coins: Label
var _seeds: Label
var _seed_icon_x := 250.0
var _play: Button
var _boost_btn: Button
var _card: HomeCard
var _boost_row: Control
var _boost_toggle: ToggleSwitch
var _boost_label: Label
var _boost_price: Control
var _boost_price_label: Label
var _boost_ad: Label
## Clock on the start button: as tall as the label glyphs (about 44 px) and centred on the glyphs, which sit above the
## geometric centre of the thick-bottomed button.
const CLOCK_PX := 54.0
const CLOCK_CY := 62.5
var _time_clock: Control
var _play_label: Label


const ROW_H := 76.0   # gift / challenge row above the card
const CHALLENGE_H := 1018.0   # content ends 922 below the card top + PopupStyle.BOTTOM_PAD
const DAILY_H := 650.0   # content ends 554 below the card top + PopupStyle.BOTTOM_PAD

func start(p_meta: MetaService, p_audio: GameAudio) -> void:
	meta = p_meta
	audio = p_audio
	theme = UIKit.make_theme()
	_lay = Layout.apply(self)
	_top = _lay["top"]
	var extra: float = _lay["h"] - Layout.MIN_H
	_mid = extra * 0.45
	_by = extra - _lay["bottom"]
	add_child(Backdrop.new())
	_build()
	audio.play_music("calm")
	_refresh()


func _build() -> void:
	var logo := TitleLogo.new()
	logo.subtitle = Loc.t("같은 꽃씨를 이어 정원을 가꿔요")
	logo.position = Vector2((720.0 - logo.size.x) * 0.5, 104.0 + _top + _mid * 0.6)
	add_child(logo)

	# resource res_box: same height and baseline as the two round buttons on its right
	var top := Panel.new()
	var res_box := StyleBoxFlat.new()
	res_box.bg_color = Color(Color("FBF3DF"), 0.94)
	res_box.border_color = Color("A86F3E")
	res_box.set_border_width_all(6)
	res_box.set_corner_radius_all(38)
	res_box.anti_aliasing = true
	res_box.shadow_color = Color(0, 0, 0, 0.18)
	res_box.shadow_size = 6
	res_box.shadow_offset = Vector2(0, 3)
	top.add_theme_stylebox_override("panel", res_box)
	top.position = Vector2(Metrics.EDGE, 24 + _top)
	top.size = Vector2(424, 76)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	var row_y := 24.0 + _top
	_coins = UIKit.label("", 32, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_coins.position = Vector2(90, row_y)
	var ci := UIKit.icon("coin", 46.0)
	if ci != null:
		ci.position = Vector2(34, row_y + 15)
		add_child(ci)
	_coins.size = Vector2(_seed_icon_x - 90.0 - 6.0, 76)
	add_child(_coins)
	_seeds = UIKit.label("", 32, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_seeds.position = Vector2(_seed_icon_x + 50.0, row_y)
	var si := UIKit.icon("seed", 46.0)
	if si != null:
		si.position = Vector2(_seed_icon_x, row_y + 15)
		add_child(si)
	_seeds.size = Vector2(Metrics.EDGE + 424.0 - 16.0 - _seeds.position.x, 76)
	add_child(_seeds)
	var how := UIKit.button("?", Vector2(76, 76), Palette.PAPER, Palette.INK, 36)
	how.position = Vector2(720.0 - Metrics.EDGE - 84.0 - Metrics.GAP_S - 76.0, 24 + _top)
	how.pressed.connect(_show_how_to)
	add_child(how)
	var gear := Glyph.picture_button("btn_settings", 84.0)   # painted gear, round like the "?" next to it
	gear.name = "SettingsButton"
	gear.position = Vector2(720.0 - Metrics.EDGE - 84.0, 20 + _top)
	gear.pressed.connect(_show_settings)
	add_child(gear)

	mascot = Mascot.new()
	# She stands on the stone path of the background, in the middle of it, just above the gift/challenge row
	# (so she never stands on a button). The path bends, so its centre is looked up for her row on this screen.
	const FEET_DY := 113.0   # mascot origin -> soles, at scale 2.3 (measured on a screenshot: soles on the contact shadow)
	const BASE_SCALE := 2.3
	const BODY_H := 232.0    # sprite height at scale 1 (head to soles)
	const FEET_GAP := 28.0   # soles -> top of the gift/challenge buttons (shadow included)
	const SHADOW_R := 96.0   # contact shadow half width at scale 2.3
	var with_boost := meta.booster_available(meta.next_stage())
	var tab_y := 1046.0 + _by
	var card_top := tab_y - 12.0 - HomeCard.height_for(with_boost)
	var gift_y := card_top - 26.0 - ROW_H
	var feet_y := gift_y - FEET_GAP
	var head_min := 304.0 + _top + _mid * 0.6   # below the title logo, with room for the speech bubble
	var sc := clampf((feet_y - head_min) / BODY_H, 1.25, BASE_SCALE)   # small enough on a short screen that the speech bubble leaves her face free
	var feet_x := clampf(PathGuide.stand_x(feet_y, float(_lay["w"]), float(_lay["h"]), float(_lay["w"]) * 0.5) - float(_lay["ox"]), 190.0, 530.0)
	var shadow := GroundShadow.new()
	shadow.radius = SHADOW_R * sc / BASE_SCALE
	shadow.position = Vector2(feet_x, feet_y - 4.0)
	shadow.z_index = 2
	add_child(shadow)
	mascot.position = Vector2(feet_x, feet_y - FEET_DY * sc / BASE_SCALE)
	mascot.scale = Vector2(sc, sc)
	mascot.z_index = 3
	mascot.bubble_above = true
	mascot.bubble_min_y = 296.0 + _top + _mid * 0.6   # below the title logo
	add_child(mascot)
	mascot.follow = shadow   # the contact shadow walks with her
	mascot._follow_x = shadow.position.x
	mascot._follow_y = shadow.position.y
	_stand = Vector2(feet_x, feet_y)
	_walk_top = head_min + BODY_H * sc * 0.78   # up here she is about 78 percent tall: her head stays under the title
	var wx := feet_x + float(_lay["ox"])
	var water_to := [   # two places to water, in turn: the flower bed on the left and the pot on the right
		Vector2(PathGuide.water_dx(feet_y, float(_lay["w"]), float(_lay["h"]), wx), 0.0),
		PathGuide.water_offset_right(feet_y, float(_lay["w"]), float(_lay["h"]), wx)]
	mascot.water_provider = func() -> Array: return water_to
	mascot.react(Mascot.Mood.HAPPY, _greeting(), 4.0)

	_box_btn = UIKit.ad_button(Loc.t("선물 상자"), Vector2(250, ROW_H), Palette.PAPER, 28)
	_box_btn.position = Vector2(720.0 - Metrics.EDGE - 250.0, gift_y)
	_box_btn.pressed.connect(_on_box)
	add_child(_box_btn)

	_challenge_btn = UIKit.button(Loc.t("이번 주 챌린지"), Vector2(250, ROW_H), Palette.PAPER, Palette.INK, 28)
	_challenge_btn.name = "ChallengeButton"
	_challenge_btn.position = Vector2(Metrics.EDGE, gift_y)
	if HomeUnlocks.is_open("challenge", meta.profile.highest_cleared):
		_challenge_btn.pressed.connect(_show_challenge)
	else:
		_challenge_btn.text = Loc.t("%d판 클리어 후") % HomeUnlocks.need("challenge")
		_challenge_btn.modulate = Color(0.78, 0.78, 0.78, 0.88)
		_challenge_btn.pressed.connect(func(): _say_locked("challenge"))
	add_child(_challenge_btn)
	_challenge_dot = NotifyDot.attach(_challenge_btn)

	# one card: stage line, start-booster row (from stage 10) and the start button
	_card = HomeCard.new()
	_card.build(720.0 - 2.0 * Metrics.EDGE, with_boost)
	_card.position = Vector2(Metrics.EDGE, card_top)
	add_child(_card)
	var rc: Dictionary = HomeCard.rects(_card.size.x, with_boost)
	if with_boost:
		_build_boost_row(rc["boost"])
	var pr: Rect2 = rc["play"]
	_play = UIKit.button("", pr.size, Palette.ACCENT, Palette.INK, 44)
	_play.position = pr.position
	_play.pressed.connect(func():
		play_requested.emit())
	_card.add_child(_play)
	if not EffectsPref.reduced:   # the start button breathes softly: it is the one thing to press
		_play.pivot_offset = _play.size * 0.5
		var bt := create_tween().set_loops()
		bt.tween_property(_play, "scale", Vector2(1.018, 1.018), 1.3).set_trans(Tween.TRANS_SINE)
		bt.tween_property(_play, "scale", Vector2.ONE, 1.3).set_trans(Tween.TRANS_SINE)
	var pi := _PlayIcon.new()   # white disc with a play triangle on the left
	pi.size = Vector2(56, 56)
	pi.position = Vector2(30, (pr.size.y - 56.0) * 0.5 - 6.0)
	pi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play.add_child(pi)
	_time_clock = _PlayClock.new()   # clock on the start button marks a timed stage
	_time_clock.position = Vector2(34, CLOCK_CY - CLOCK_PX * 0.5)
	_time_clock.size = Vector2(CLOCK_PX, CLOCK_PX)
	_time_clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_time_clock.visible = false
	_play.add_child(_time_clock)
	_play_label = UIKit.label("", 44, Palette.INK, HORIZONTAL_ALIGNMENT_CENTER)   # own label: the button's text cannot be lifted without growing the button
	_play_label.size = Vector2(_play.size.x, 60.0)
	_play_label.position = Vector2(0.0, 13.0)   # the middle of the green face (the wooden rim below it is thick)
	_play.add_child(_play_label)

	var tab_w := (720.0 - 2.0 * Metrics.EDGE - 2.0 * Metrics.GAP_M) / 3.0
	var defs := [[Loc.t("정원"), "garden", HomeTab.Kind.GARDEN, Vector2(Metrics.EDGE, tab_y)], [Loc.t("미션"), "missions", HomeTab.Kind.MISSIONS, Vector2(Metrics.EDGE + tab_w + Metrics.GAP_M, tab_y)], [Loc.t("출석"), "attendance", HomeTab.Kind.ATTENDANCE, Vector2(Metrics.EDGE + 2.0 * (tab_w + Metrics.GAP_M), tab_y)]]
	for d in defs:
		var key: String = d[1]
		var open := HomeUnlocks.is_open(key, meta.profile.highest_cleared)
		var b := HomeTab.make(d[2], d[0] if open else Loc.t("%d판 클리어 후") % HomeUnlocks.need(key), Vector2(tab_w, 108))
		b.position = d[3]
		if not open:
			b.modulate = Color(0.78, 0.78, 0.78, 0.88)
		b.pressed.connect(func(): _on_tab(key))
		add_child(b)
		var dot := NotifyDot.attach(b, 26.0, 10.0)
		dot.visible = false
		_badges[key] = dot


func _greeting() -> String:
	if meta.should_prompt_garden():
		return Loc.t("씨앗이 생겼어요! 정원으로 가요")
	if meta.profile.highest_cleared == 0:
		return Loc.t("처음이에요? 같이 시작해요!")
	if meta.secret_news():
		return Loc.t("정원에 비밀 퍼즐이 열렸어요!")
	return Loc.t("오늘도 꽃을 피워 볼까요?")


func _refresh() -> void:
	_coins.text = Loc.t("코인 %d") % meta.profile.coins
	_seeds.text = Loc.t("씨앗 %d") % meta.profile.seeds
	UIKit.fit(_coins)
	UIKit.fit(_seeds)
	_play_label.text = Loc.t("게임 시작")
	_card.stage_label.text = Loc.t("스테이지 %d") % meta.next_stage()
	UIKit.fit(_card.stage_label, 18)
	var _ch := Chapters.of(meta.next_stage())
	_card.chapter_label.text = (Loc.t("제 %d장  %s") % [_ch, Loc.t(Chapters.chapter_name(_ch))]) if _ch > 0 else ""
	_card.chapter_label.add_theme_font_size_override("font_size", 26)
	_card.chapter_label.set_meta("base_px", 26)
	UIKit.fit(_card.chapter_label, 16)
	var _lv := LevelLoader.load_stage(maxi(meta.next_stage(), 1))
	_time_clock.visible = _lv["ok"] and _lv["level"].time_limit > 0
	# the clock sits right next to the (centred) label
	var tw := UIKit.font().get_string_size(_play_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	_time_clock.position.x = (_play.size.x - tw) * 0.5 - CLOCK_PX - 14.0
	_time_clock.position.y = _play_label.position.y + 30.0 - CLOCK_PX * 0.5
	DailyMissions.ensure_today(meta.profile.missions, meta.today())
	var claimable := false
	for it in meta.profile.missions["items"]:
		if DailyMissions.is_complete(it) and not it["claimed"]:
			claimable = true
	_box_btn.visible = ads != null and ads.can_offer(AdPolicy.Placement.DAILY_BOX)
	_refresh_booster()
	WeeklyGoals.ensure_week(meta.profile.weekly, meta.today())
	_badges["missions"].visible = claimable or WeeklyGoals.any_claimable(meta.profile.weekly) or Streak.claimable(meta.profile.streak, meta.today()) > 0
	_challenge_dot.visible = WeeklyChallenge.any_claimable(meta.challenge_state()) or DailyBoard.claimable(meta.daily_state())
	_badges["attendance"].visible = Attendance.can_claim(meta.profile.attendance, meta.today())
	_badges["garden"].visible = meta.should_prompt_garden() or not meta.profile.garden.find_merge(meta.now()).is_empty() or meta.secret_news()
	for key in _badges:   # a locked button gives no "reward waiting" dot
		if not HomeUnlocks.is_open(key, meta.profile.highest_cleared):
			_badges[key].visible = false


## "Moves +3" chip next to the start button (from stage 10): armed it adds moves to the next stage; coins are taken at the start.
func _refresh_booster() -> void:
	if _boost_row == null:
		return
	var stage := meta.next_stage()
	_boost_row.visible = meta.booster_available(stage)
	if not _boost_row.visible:
		meta.disarm_booster()
		return
	var m := MetaService.BOOSTER_MOVES
	var afford := meta.can_afford(MetaService.BOOSTER_PRICE)
	var ad_ok := ads != null and ads.can_offer(AdPolicy.Placement.BOOSTER, "booster")
	_boost_label.text = Loc.t("이동 +%d 추가") % m
	UIKit.fit(_boost_label, 18)
	_boost_toggle.set_on(meta.booster_armed)
	var show_ad := not meta.booster_armed and not afford and ad_ok
	_boost_price.visible = not show_ad
	_boost_ad.visible = show_ad
	_boost_price_label.add_theme_color_override("font_color", Palette.INK if (afford or meta.booster_armed) else Palette.WARN)


## Start-booster row inside the card: boot badge, label, ON/OFF switch and the coin price (or the ad mark). One
## transparent button (named BoosterButton) covers the row.
func _build_boost_row(br: Rect2) -> void:
	_boost_row = Control.new()
	_boost_row.position = br.position
	_boost_row.size = br.size
	_card.add_child(_boost_row)
	var bg := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("F1E2BF")
	sb.border_color = Color("DCC48C")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(int(br.size.y * 0.5))
	sb.anti_aliasing = true
	bg.add_theme_stylebox_override("panel", sb)
	bg.size = br.size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boost_row.add_child(bg)
	var boot := _BootBadge.new()
	boot.size = Vector2(46, 46)
	boot.position = Vector2(8, (br.size.y - 46.0) * 0.5)
	_boost_row.add_child(boot)
	var price_w := 128.0
	var tog_w := ToggleSwitch.SIZE_PX.x * 0.8
	_boost_label = UIKit.label("", 28, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_boost_label.add_theme_font_override("font", UIKit.bold_font())
	_boost_label.position = Vector2(64, 0)
	_boost_label.size = Vector2(br.size.x - 64.0 - price_w - tog_w - 28.0, br.size.y)
	_boost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_boost_row.add_child(_boost_label)
	_boost_toggle = ToggleSwitch.new()
	_boost_toggle.scale = Vector2(0.8, 0.8)
	_boost_toggle.position = Vector2(br.size.x - price_w - tog_w - 12.0, (br.size.y - ToggleSwitch.SIZE_PX.y * 0.8) * 0.5)
	_boost_row.add_child(_boost_toggle)
	_boost_price = Control.new()
	_boost_price.position = Vector2(br.size.x - price_w - 8.0, 5.0)
	_boost_price.size = Vector2(price_w, br.size.y - 10.0)
	_boost_price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boost_row.add_child(_boost_price)
	var pill := Panel.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color("FBF1D8")
	psb.border_color = Color("E5CD94")
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(24)
	psb.anti_aliasing = true
	pill.add_theme_stylebox_override("panel", psb)
	pill.size = _boost_price.size
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boost_price.add_child(pill)
	var ci := UIKit.icon("coin", 34.0)
	if ci != null:
		ci.position = Vector2(12, (_boost_price.size.y - 34.0) * 0.5)
		_boost_price.add_child(ci)
	_boost_price_label = UIKit.label(str(MetaService.BOOSTER_PRICE), 28, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_boost_price_label.add_theme_font_override("font", UIKit.bold_font())
	_boost_price_label.position = Vector2(52, 0)
	_boost_price_label.size = Vector2(price_w - 58.0, _boost_price.size.y)
	_boost_price_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_boost_price.add_child(_boost_price_label)
	_boost_ad = UIKit.label(Loc.t("광고"), 26, Color("2F5A1F"), HORIZONTAL_ALIGNMENT_CENTER)
	_boost_ad.add_theme_font_override("font", UIKit.bold_font())
	_boost_ad.position = _boost_price.position
	_boost_ad.size = _boost_price.size
	_boost_ad.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_boost_ad.visible = false
	_boost_row.add_child(_boost_ad)
	_boost_btn = Button.new()
	_boost_btn.name = "BoosterButton"
	_boost_btn.flat = true
	_boost_btn.size = br.size
	_boost_btn.focus_mode = Control.FOCUS_NONE
	_boost_btn.pressed.connect(_on_booster)
	_boost_row.add_child(_boost_btn)


## Double tap on the garden picture: she walks there and waters. Taps on buttons never get here (they consume them).
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var now := Time.get_ticks_msec()
		if now - _last_tap_ms <= DOUBLE_TAP_MS and event.position.distance_to(_last_tap) <= DOUBLE_TAP_PX:
			_last_tap_ms = -10000
			send_to_water(event.position)
		else:
			_last_tap_ms = now
			_last_tap = event.position


const DOUBLE_TAP_MS := 450
const DOUBLE_TAP_PX := 70.0


func send_to_water(p: Vector2) -> bool:
	if mascot == null:
		return false
	var f := PathGuide.fit(float(_lay["w"]), float(_lay["h"]))
	var top_y := float(f["y"]) + 540.0 * float(f["k"])   # the farthest row of the path she may walk to
	var on_trip: bool = mascot._idle == Mascot.Idle.WATER
	var plan := PathGuide.water_plan(_stand, p, float(_lay["w"]), float(_lay["h"]), float(_lay["ox"]), top_y, mascot.walk if on_trip else Vector2.ZERO)
	return mascot.water_at(plan["off"], plan["route"], float(plan["far_dy"]), float(plan["cross"]), plan["lead"], float(plan["lead_cross"]))


func _on_booster() -> void:
	if meta.booster_armed:
		meta.disarm_booster()
	elif meta.can_afford(MetaService.BOOSTER_PRICE):
		meta.arm_booster()
		audio.play("tick")
	elif ads != null and ads.can_offer(AdPolicy.Placement.BOOSTER, "booster"):
		ads.request(AdPolicy.Placement.BOOSTER, "booster", func():
			meta.arm_booster(true)
			audio.play("bloom")
			_refresh())
	else:
		mascot.react(Mascot.Mood.WORRIED, Loc.t("코인이 %d 필요해요") % MetaService.BOOSTER_PRICE, 2.5)
	_refresh()


func _on_box() -> void:
	if ads == null:
		return
	ads.request(AdPolicy.Placement.DAILY_BOX, "", func():
		var r := meta.claim_daily_box()   # paid out the moment the ad ends; the basket only shows it
		audio.play("bloom")
		_show_gift(r)
		_refresh())


## The gift basket: no card, no dim. The basket appears above the gift button, what the box gave drops in,
## then it floats away on its own. It never blocks a tap.
const GIFT_W := 260.0
const GIFT_H := 250.0
const GIFT_HOLD := 1.7

var _gift: Control = null


func _show_gift(r: Dictionary) -> void:
	_end_gift()
	var coins := int(r.get("coins", 0))
	var seeds := int(r.get("seeds", 0))
	var fx := Control.new()
	fx.name = "GiftFx"
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.size = Vector2(GIFT_W, GIFT_H)
	var cx := _box_btn.position.x + _box_btn.size.x * 0.5
	var px := clampf(cx - GIFT_W * 0.5, Metrics.EDGE, 720.0 - Metrics.EDGE - GIFT_W)
	fx.position = Vector2(px, _box_btn.position.y - GIFT_H - 6.0)
	fx.z_index = 15
	add_child(fx)
	_gift = fx
	var items: Array = [["coin", coins], ["seed", seeds]]
	items = items.filter(func(it): return int(it[1]) > 0)
	var mouth := Vector2(GIFT_W * 0.5, 150.0)
	var n := items.size()
	var quick := meta.profile.reduced_effects
	var icons: Array = []
	for i in n:
		var ic := UIKit.icon(str(items[i][0]), 64.0)
		if ic == null:
			continue
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rest := Vector2(mouth.x + (float(i) - float(n - 1) * 0.5) * 76.0 - 32.0, mouth.y - 34.0)
		fx.add_child(ic)
		icons.append(ic)
		if quick:
			ic.position = rest
			continue
		ic.position = rest + Vector2(0, -64)
		ic.modulate.a = 0.0
		ic.pivot_offset = Vector2(32, 32)
		ic.scale = Vector2(0.4, 0.4)
		var tw := ic.create_tween()
		tw.tween_interval(0.12 + 0.28 * float(i))
		tw.tween_property(ic, "modulate:a", 1.0, 0.08)
		tw.parallel().tween_property(ic, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(ic, "position", rest, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var basket := _Basket.new()
	basket.name = "GiftBasket"
	basket.size = Vector2(200, 108)
	basket.position = Vector2(mouth.x - 100.0, mouth.y - 8.0)
	basket.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.add_child(basket)
	var txt := _reward_text(coins, seeds, "")
	var l := UIKit.label(txt, UIKit.fit_font(txt, 34, GIFT_W + 40.0, 24), Color("FFF4D6"))
	l.name = "GiftText"
	l.add_theme_color_override("font_outline_color", Color("5A3A1E"))
	l.add_theme_constant_override("outline_size", 9)
	l.position = Vector2(-20, 0)
	l.size = Vector2(GIFT_W + 40.0, 56)
	fx.add_child(l)
	if quick:
		get_tree().create_timer(GIFT_HOLD).timeout.connect(func():
			if is_instance_valid(fx):
				_end_gift(fx))
		return
	var out := fx.create_tween()
	out.tween_interval(0.9 + GIFT_HOLD)
	out.tween_property(fx, "modulate:a", 0.0, 0.35)
	out.parallel().tween_property(fx, "position:y", fx.position.y - 24.0, 0.35)
	out.tween_callback(_end_gift.bind(fx))


func _end_gift(which: Control = null) -> void:
	if _gift == null or not is_instance_valid(_gift):
		_gift = null
		return
	if which != null and which != _gift:
		return
	_gift.queue_free()
	_gift = null


## A wicker basket drawn in code (body, weave, rim and handle).
class _Basket extends Control:
	func _draw() -> void:
		var brown := Color("B9824A")
		var dark := Color("7A5230")
		var w := size.x
		var h := size.y
		var handle := PackedVector2Array()
		for i in 21:
			var a := PI + PI * float(i) / 20.0
			handle.append(Vector2(w * 0.5 + cos(a) * w * 0.32, 14.0 + sin(a) * 44.0))
		draw_polyline(handle, dark, 7.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(8, 16), Vector2(w - 8, 16), Vector2(w - 34, h), Vector2(34, h)]), brown)
		for k in 4:
			var yy := 34.0 + 24.0 * float(k)
			var inset := 8.0 + (yy - 16.0) / (h - 16.0) * 26.0
			draw_line(Vector2(inset, yy), Vector2(w - inset, yy), dark, 2.5, true)
		for k in 7:
			var xx := 30.0 + 30.0 * float(k)
			draw_line(Vector2(lerpf(xx, w * 0.5, 0.0), 18.0), Vector2(lerpf(xx, w * 0.5, 0.18), h - 2.0), Color(dark, 0.55), 2.0, true)
		var rim := StyleBoxFlat.new()
		rim.bg_color = Color("D79B5B")
		rim.set_corner_radius_all(9)
		rim.set_border_width_all(2)
		rim.border_color = dark
		draw_style_box(rim, Rect2(Vector2(0, 8), Vector2(w, 20)))


## Offered right after start-up when seeds were earned offline: one more copy for an ad.
func offer_offline_double(seeds: int) -> void:
	if ads == null or seeds <= 0 or not ads.can_offer(AdPolicy.Placement.OFFLINE_DOUBLE, "offline"):
		return
	var ov := _panel(Loc.t("자는 동안 모은 씨앗"), 470)
	var y := _card_y
	var l := UIKit.label(Loc.t("씨앗 %d개를 받았어요") % seeds, 38, Palette.INK)
	l.position = Vector2(40, y + 190)
	l.size = Vector2(640, 60)
	ov.add_child(l)
	var b := UIKit.ad_button("×2  (+%d)" % seeds, Vector2(460, 96), Palette.ACCENT, 36)
	b.position = Vector2(130, y + 290)
	b.pressed.connect(func():
		ads.request(AdPolicy.Placement.OFFLINE_DOUBLE, "offline", func():
			meta.grant_offline_double(seeds)
			close_overlay()
			mascot.react(Mascot.Mood.CHEER, Loc.t("씨앗이 두 배가 됐어요!"), 3.0)
			_refresh()))
	ov.add_child(b)


## A locked button: the gardener says when it opens.
func _say_locked(key: String) -> void:
	mascot.react(Mascot.Mood.WORRIED, Loc.t("스테이지 %d를 클리어하면 열려요") % HomeUnlocks.need(key), 3.0)


func _on_tab(key: String) -> void:
	if not HomeUnlocks.is_open(key, meta.profile.highest_cleared):
		_say_locked(key)
		return
	match key:
		"garden":
			garden_requested.emit()
		"missions":
			_show_missions()
		"attendance":
			_show_attendance()


func _panel(title: String, height: float) -> Control:
	close_overlay()
	_overlay = Control.new()
	_overlay.size = Vector2(Layout.COLUMN_W, _lay["h"])
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.66)
	dim.position = Vector2(-float(_lay["ox"]), 0)
	dim.size = Vector2(_lay["w"], _lay["h"])
	_overlay.add_child(dim)
	var card := SignPanel.new()
	card.position = Vector2(40, (float(_lay["h"]) - height) / 2.0)
	_card_y = card.position.y
	card.size = Vector2(640, height)
	card.ropes = true
	card.ribbon_y = 14.0
	card.ribbon_h = 100.0
	_overlay.add_child(card)
	PopupStyle.add_title(_overlay, title, 40.0, card.position.y, 640.0)
	PopupStyle.dismiss_on_outside(dim, Rect2(card.position, card.size), func():
		close_overlay()
		_refresh())
	_overlay.z_index = 20
	add_child(_overlay)
	return _overlay


func handle_back() -> bool:
	if _overlay != null:
		close_overlay()
		_refresh()
		return true
	return false


func close_overlay() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null


## "코인 +30  씨앗 +1": zero amounts are left out ("씨앗 +0" reads like a bug).
func _reward_text(coins: int, seeds: int, extra: String) -> String:
	var t := Loc.t("코인 +%d") % coins
	if seeds > 0:
		t += "  " + Loc.t("씨앗 +%d") % seeds
	return t + extra


func _show_missions(weekly: bool = false) -> void:
	if weekly:
		_show_weekly()
		return
	var ov := _panel(Loc.t("오늘의 미션"), 870)
	var y := _card_y + 140.0
	var items: Array = meta.profile.missions["items"]
	for idx in items.size():
		var it: Dictionary = items[idx]
		var row := Panel.new()
		row.position = Vector2(PopupStyle.INNER_X + 8.0, y)
		row.size = Vector2(PopupStyle.INNER_W - 16.0, 160)
		row.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.85), 28))
		ov.add_child(row)
		var txt := UIKit.label(DailyMissions.title(it), 32, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		txt.position = Vector2(124, y + 12)
		txt.size = Vector2(350, 50)
		ov.add_child(txt)
		var extra := Loc.t("  힌트 +1") if int(it["kind"]) in MetaService.HINT_MISSION_KINDS else ""
		if int(it["kind"]) in MetaService.BUFF_MISSION_KINDS:
			extra = Loc.t("  성장 2배")
		var prog := UIKit.label(Loc.t("진행 %d / %d") % [it["progress"], it["target"]], 24, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		prog.position = Vector2(124, y + 66)
		prog.size = Vector2(350, 34)
		ov.add_child(prog)
		var rew := UIKit.label(_reward_text(int(it["coins"]), int(it["seeds"]), extra), 24, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		rew.position = Vector2(124, y + 104)
		rew.size = Vector2(350, 34)
		ov.add_child(rew)
		var claim := UIKit.button(Loc.t("받기") if not it["claimed"] else Loc.t("완료"), Vector2(116, 76), Palette.ACCENT, Palette.INK, 28)
		claim.position = Vector2(482, y + 42)
		claim.set_meta("axis", "row")   # right end of a mission row, not a centred button
		claim.disabled = it["claimed"] or not DailyMissions.is_complete(it)
		var i := idx
		claim.pressed.connect(func():
			var r := meta.claim_mission(i)
			if r["ok"]:
				audio.play("bloom")
				_show_missions())
		ov.add_child(claim)
		y += 176.0
	_add_mission_switch(ov, true, 700.0)


## Two buttons at the bottom of the mission popups: today's missions <-> this week (streak + weekly goals), and badges.
func _add_mission_switch(ov: Control, to_weekly: bool, y_off: float) -> void:
	var sw := UIKit.button(Loc.t("이번 주 목표") if to_weekly else Loc.t("오늘의 미션"), Vector2(250, 80), Palette.PAPER, Palette.INK, 28)
	sw.position = Vector2(PopupStyle.INNER_X, _card_y + y_off)
	sw.pressed.connect(func(): _show_missions(to_weekly))
	ov.add_child(sw)
	var bd := UIKit.button(Loc.t("배지"), Vector2(250, 80), Palette.PAPER, Palette.INK, 28)
	bd.position = Vector2(PopupStyle.INNER_X + 270.0, _card_y + y_off)
	bd.pressed.connect(_show_badges)
	ov.add_child(bd)
	if to_weekly and (WeeklyGoals.any_claimable(meta.profile.weekly) or Streak.claimable(meta.profile.streak, meta.today()) > 0):
		NotifyDot.attach(sw)


## This week's fixed board: best result, star-tier rewards, and the start button.
func _show_challenge() -> void:
	var st := meta.challenge_state()
	var ov := _panel(Loc.t("이번 주 챌린지"), CHALLENGE_H)
	var y := _card_y + 124.0
	var days := PopupStyle.line(ov, Loc.t("남은 기간 %d일") % WeeklyChallenge.days_left(meta.today()), y, 28, Palette.INK)
	days.size.y = 44
	y += 48.0
	var best_text := Loc.t("내 최고 점수 %d") % int(st["best_score"]) if int(st["best_stars"]) > 0 else Loc.t("아직 기록이 없어요")
	var best := PopupStyle.line(ov, best_text, y, 34, Palette.INK)
	best.size.y = 52
	y += 54.0
	var sub := Loc.t("도전 %d회") % int(st["attempts"])
	if int(st["prev_best"]) > 0:
		sub += "   " + Loc.t("지난주 최고 %d") % int(st["prev_best"])
	var meta_line := PopupStyle.line(ov, sub, y, 24, Palette.INK)
	meta_line.size.y = 36
	y += 54.0
	for tier in [1, 2, 3]:
		var row := Panel.new()
		row.position = Vector2(PopupStyle.INNER_X + 8.0, y)
		row.size = Vector2(PopupStyle.INNER_W - 16.0, 130)
		row.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.85), 28))
		ov.add_child(row)
		var cfg: Array = WeeklyChallenge.TIERS[tier]
		var name_l := UIKit.label(Loc.t("별 1개") if tier == 1 else Loc.t("별 %d개") % tier, 32, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		name_l.position = Vector2(124, y + 14)
		name_l.size = Vector2(350, 50)
		ov.add_child(name_l)
		var hint_extra := Loc.t("  힌트 +%d") % int(cfg[2]) if int(cfg[2]) > 0 else ""
		var rew := UIKit.label(_reward_text(int(cfg[0]), int(cfg[1]), hint_extra), 24, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		rew.position = Vector2(124, y + 74)
		rew.size = Vector2(350, 34)
		ov.add_child(rew)
		var done := WeeklyChallenge.is_claimed(st, tier)
		var claim := UIKit.button(Loc.t("완료") if done else Loc.t("받기"), Vector2(116, 76), Palette.ACCENT, Palette.INK, 28)
		claim.name = "Claim%d" % tier
		claim.position = Vector2(482, y + 27)
		claim.set_meta("axis", "row")
		claim.disabled = not WeeklyChallenge.claimable(st, tier)
		var t: int = tier
		claim.pressed.connect(func():
			var r := meta.claim_challenge(t)
			if r["ok"]:
				audio.play("bloom")
				_show_challenge())
		ov.add_child(claim)
		y += 146.0
	var go := UIKit.button(Loc.t("도전하기"), Vector2(440, 92), Palette.ACCENT, Palette.INK, 34)
	go.name = "ChallengeGo"
	go.position = Vector2(PopupStyle.center_x(440.0), y + 8.0)
	go.pressed.connect(func():
		close_overlay()
		challenge_requested.emit())
	ov.add_child(go)
	var dbtn := UIKit.button(Loc.t("오늘의 보드"), Vector2(440, 80), Palette.PAPER, Palette.INK, 30)
	dbtn.name = "DailyOpen"
	dbtn.position = Vector2(PopupStyle.center_x(440.0), y + 124.0)   # bottom = card_y + 922
	dbtn.pressed.connect(_show_daily)
	if DailyBoard.claimable(meta.daily_state()):
		dbtn.text = Loc.t("오늘의 보드  보상!")
	ov.add_child(dbtn)


func _show_daily() -> void:
	var st := meta.daily_state()
	var ov := _panel(Loc.t("오늘의 보드"), DAILY_H)
	var y := _card_y + 130.0
	var info := PopupStyle.line(ov, Loc.t("하루에 한 판, 모두 같은 보드예요"), y, 26, Palette.INK)
	info.size.y = 40
	y += 52.0
	var best_text := Loc.t("오늘 최고 점수 %d") % int(st["best_score"]) if int(st["best_stars"]) > 0 else Loc.t("아직 기록이 없어요")
	var best := PopupStyle.line(ov, best_text, y, 34, Palette.INK)
	best.size.y = 52
	y += 56.0
	var sub := PopupStyle.line(ov, Loc.t("도전 %d회") % int(st["attempts"]), y, 24, Palette.INK)
	sub.size.y = 36
	y += 54.0
	var row := Panel.new()
	row.position = Vector2(PopupStyle.INNER_X + 8.0, y)
	row.size = Vector2(PopupStyle.INNER_W - 16.0, 146)
	row.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.85), 28))
	ov.add_child(row)
	var name_l := UIKit.label(Loc.t("오늘의 보상"), 32, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	name_l.position = Vector2(124, y + 14)
	name_l.size = Vector2(350, 50)
	ov.add_child(name_l)
	var rew := UIKit.label(Loc.t("코인 +%d  씨앗 +%d") % [DailyBoard.COINS, DailyBoard.SEEDS], 24, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	rew.position = Vector2(124, y + 66)
	rew.size = Vector2(350, 30)
	ov.add_child(rew)
	var rew3 := UIKit.label(Loc.t("별 3개면 힌트 +%d") % DailyBoard.HINTS_AT_3, 22, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	rew3.position = Vector2(124, y + 100)
	rew3.size = Vector2(350, 28)
	ov.add_child(rew3)
	var done: bool = st["claimed"] == true
	var claim := UIKit.button(Loc.t("완료") if done else Loc.t("받기"), Vector2(116, 76), Palette.ACCENT, Palette.INK, 28)
	claim.name = "DailyClaim"
	claim.position = Vector2(482, y + 27)
	claim.set_meta("axis", "row")
	claim.disabled = not DailyBoard.claimable(st)
	claim.pressed.connect(func():
		var r := meta.claim_daily_board()
		if r["ok"]:
			audio.play("bloom")
			_show_daily())
	ov.add_child(claim)
	y += 162.0
	var go := UIKit.button(Loc.t("도전하기"), Vector2(440, 92), Palette.ACCENT, Palette.INK, 34)
	go.name = "DailyGo"
	go.position = Vector2(PopupStyle.center_x(440.0), y + 8.0)
	go.pressed.connect(func():
		close_overlay()
		daily_requested.emit())
	ov.add_child(go)


func _show_badges() -> void:
	var ov := _panel(Loc.t("배지"), 1070)
	var n := meta.profile.badges.size()
	var head := UIKit.label(Loc.t("모은 배지 %d / %d") % [n, Achievements.count()], 30, Palette.INK)
	head.position = Vector2(PopupStyle.INNER_X, _card_y + 120.0)
	head.size = Vector2(PopupStyle.INNER_W, 50)
	ov.add_child(head)
	var info := UIKit.label(Loc.t("배지를 눌러 보세요"), 24, Palette.INK)
	info.position = Vector2(PopupStyle.INNER_X, _card_y + 900.0)
	info.size = Vector2(PopupStyle.INNER_W, 50)
	var rew := UIKit.label("", 24, Palette.INK)
	rew.position = Vector2(PopupStyle.INNER_X, _card_y + 944.0)
	rew.size = Vector2(PopupStyle.INNER_W, 40)
	var grid := BadgePanel.new().setup(meta, Vector2(PopupStyle.INNER_X, _card_y + 176.0))
	grid.selected.connect(func(i: int):
		var e: Array = Achievements.LIST[i]
		info.text = Loc.t(str(e[2]))
		UIKit.fit(info)
		var extra := Loc.t("  힌트 +%d") % int(e[6]) if int(e[6]) > 0 else ""
		rew.text = Loc.t("보상 코인 %d%s") % [int(e[5]), extra])
	ov.add_child(grid)
	ov.add_child(info)
	ov.add_child(rew)


func _show_weekly() -> void:
	var ov := _panel(Loc.t("이번 주 목표"), 1020)
	var today := meta.today()
	WeeklyGoals.ensure_week(meta.profile.weekly, today)
	var y := _card_y + 140.0
	# streak row
	var count := Streak.current(meta.profile.streak, today)
	var row := Panel.new()
	row.position = Vector2(PopupStyle.INNER_X + 8.0, y)
	row.size = Vector2(PopupStyle.INNER_W - 16.0, 160)
	row.add_theme_stylebox_override("panel", UIKit.box(Color("FFF1C9"), 28))
	ov.add_child(row)
	var t := UIKit.label(Loc.t("연속 클리어 %d일") % count, 32, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	t.position = Vector2(124, y + 12)
	t.size = Vector2(350, 50)
	ov.add_child(t)
	var nm := Streak.next_milestone(count)
	var ready := Streak.claimable(meta.profile.streak, today)
	var info := Loc.t("%d일 달성하면 보상") % nm if nm > 0 else Loc.t("모든 보상을 받았어요")
	if ready > 0:
		var rw: Array = Streak.MILESTONES[ready]
		info = Loc.t("%d일 보상 받기") % ready
		var extra := Loc.t("  힌트 +%d") % rw[2] if int(rw[2]) > 0 else ""
		var rt := UIKit.label(Loc.t("코인 +%d  씨앗 +%d%s") % [rw[0], rw[1], extra], 24, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		rt.position = Vector2(124, y + 104)
		rt.size = Vector2(350, 34)
		ov.add_child(rt)
	else:
		var rest := UIKit.label(Loc.t("이번 주 쉬는 날 1회 남음") if Streak.shield_ready(meta.profile.streak, today) else Loc.t("이번 주 쉬는 날을 썼어요"), 24, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		rest.position = Vector2(124, y + 104)
		rest.size = Vector2(350, 34)
		ov.add_child(rest)
	var it := UIKit.label(info, 24, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	it.position = Vector2(124, y + 66)
	it.size = Vector2(350, 34)
	ov.add_child(it)
	var sb := UIKit.button(Loc.t("받기"), Vector2(116, 76), Palette.ACCENT, Palette.INK, 28)
	sb.position = Vector2(482, y + 42)
	sb.set_meta("axis", "row")
	sb.disabled = ready <= 0
	sb.pressed.connect(func():
		var r := meta.claim_streak()
		if r["ok"]:
			audio.play("bloom")
			_show_weekly())
	ov.add_child(sb)
	y += 170.0
	var items: Array = meta.profile.weekly["items"]
	for idx in items.size():
		var g: Dictionary = items[idx]
		var gr := Panel.new()
		gr.position = Vector2(PopupStyle.INNER_X + 8.0, y)
		gr.size = Vector2(PopupStyle.INNER_W - 16.0, 160)
		gr.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.85), 28))
		ov.add_child(gr)
		var gt := UIKit.label(WeeklyGoals.title(g), 28, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		gt.position = Vector2(124, y + 12)
		gt.size = Vector2(350, 50)
		ov.add_child(gt)
		var gp := UIKit.label(Loc.t("진행 %d / %d") % [g["progress"], g["target"]], 24, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		gp.position = Vector2(124, y + 66)
		gp.size = Vector2(350, 34)
		ov.add_child(gp)
		var gw := UIKit.label(Loc.t("코인 +%d  씨앗 +%d%s") % [g["coins"], g["seeds"], ""], 24, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		gw.position = Vector2(124, y + 104)
		gw.size = Vector2(350, 34)
		ov.add_child(gw)
		var gb := UIKit.button(Loc.t("받기") if not g["claimed"] else Loc.t("완료"), Vector2(116, 76), Palette.ACCENT, Palette.INK, 28)
		gb.position = Vector2(482, y + 42)
		gb.set_meta("axis", "row")
		gb.disabled = g["claimed"] or not WeeklyGoals.is_complete(g)
		var gi := idx
		gb.pressed.connect(func():
			var r := meta.claim_weekly(gi)
			if r["ok"]:
				audio.play("bloom")
				_show_weekly())
		ov.add_child(gb)
		y += 170.0
	_add_mission_switch(ov, false, 835.0)


func _show_attendance() -> void:
	var ov := _panel(Loc.t("7일 출석"), 760)
	var today := meta.today()
	var next := Attendance.next_day(meta.profile.attendance, today)
	var can := Attendance.can_claim(meta.profile.attendance, today)
	var done := int(meta.profile.attendance["streak"]) if not can else next - 1
	for d in 7:
		var col := d % 4
		var row := d / 4
		var r := Panel.new()
		r.name = "Day%d" % (d + 1)
		r.position = Vector2(PopupStyle.INNER_X + col * 134, _card_y + 180.0 + row * 190)
		r.size = Vector2(118, 170)
		var got := d < done
		var cur := can and d == next - 1
		r.add_theme_stylebox_override("panel", UIKit.box(Palette.ACCENT if cur else (Color("CFE8C4") if got else Color(1, 1, 1, 0.85)), 24, Palette.WARN if cur else Color(0, 0, 0, 0), 4))
		ov.add_child(r)
		var rw: Array = Attendance.REWARDS[d]
		var hint_line := Loc.t("\n힌트 1") if (d + 1) in MetaService.HINT_ATTENDANCE_DAYS else ""
		if (d + 1) in MetaService.BUFF_ATTENDANCE_DAYS:
			hint_line = Loc.t("\n성장 2배")
		var l := UIKit.label(Loc.t("%d일\n코인 %d\n씨앗 %d%s") % [d + 1, rw[0], rw[1], hint_line], 24, Palette.INK)
		l.position = r.position + Vector2(5, 0)
		l.size = r.size - Vector2(10, 0)
		UIKit.fit(l, 18)
		l.set_meta("axis", "grid")   # one cell of the 4-column grid: centred in its cell, not on the popup axis
		ov.add_child(l)
		if got:
			var disc := Panel.new()   # a green seal on the corner, clear of the text
			disc.name = "Tick%d" % (d + 1)
			disc.size = Vector2(40, 40)
			disc.position = r.position + Vector2(r.size.x - 28.0, -14.0)
			disc.add_theme_stylebox_override("panel", UIKit.box(Palette.GOOD, 20, Color("FFF8E6"), 3))
			disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ov.add_child(disc)
			var ck := UIKit.label("✓", 26, Color("FFF8E6"))
			ck.size = disc.size
			disc.add_child(ck)
	var claim := UIKit.button(Loc.t("오늘 출석 받기") if can else Loc.t("내일 또 만나요"), Vector2(420, 100), Palette.ACCENT, Palette.INK, 34)
	claim.position = Vector2(150, _card_y + 590.0)
	claim.disabled = not can
	claim.pressed.connect(func():
		Trace.mark("attendance claim pre")
		var res := meta.claim_attendance()
		Trace.mark("attendance claim saved ok=%s" % str(res["ok"]))
		if res["ok"]:
			audio.play("win")
			Trace.mark("attendance rebuild pre")
			_show_attendance()
			Trace.mark("attendance rebuild post"))
	ov.add_child(claim)


func _show_how_to() -> void:
	var ov := _panel(Loc.t("게임 방법"), 780)
	var card_y := (float(_lay["h"]) - 780.0) / 2.0
	HowToPanel.eco_meta = meta
	HowToPanel.build(ov, Rect2(PopupStyle.INNER_X + 4, card_y + 130, PopupStyle.INNER_W - 8, 580), 0, func():
		close_overlay()
		story_requested.emit(), func():
		close_overlay()
		ending_requested.emit())


func _show_settings() -> void:
	const SETTINGS_H := 1110.0   # tall enough for every row incl. the language button
	var ov := _panel(Loc.t("설정"), SETTINGS_H)
	var card_y := (float(_lay["h"]) - SETTINGS_H) / 2.0
	SettingsPanel.build(ov, audio, meta, PopupStyle.INNER_X + 4, card_y + 130.0, PopupStyle.INNER_W - 8, true, func(): language_changed.emit())


class _PlayClock extends Control:
	func _draw() -> void:
		TileSample.clock(self, size * 0.5, size.x * 0.46)




class _PlayIcon:
	extends Control
	## White disc with a green play triangle (start button).
	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c + Vector2(0, 2), size.x * 0.5, Color(0, 0, 0, 0.18))
		draw_circle(c, size.x * 0.5, Color("FFF8E6"))
		var r := size.x * 0.22
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.7, -r * 1.05), c + Vector2(r * 1.2, 0), c + Vector2(-r * 0.7, r * 1.05)]), Color("5FA83A"))


class _BootBadge:
	extends Control
	## Round badge with a little boot: the "extra moves" booster.
	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, size.x * 0.5, Color("A86F3E"))
		draw_circle(c, size.x * 0.5 - 3.0, Color("FBF1D8"))
		var u := size.x
		var boot := PackedVector2Array([c + Vector2(-0.14, -0.22) * u, c + Vector2(0.06, -0.22) * u, c + Vector2(0.06, 0.02) * u, c + Vector2(0.24, 0.1) * u, c + Vector2(0.24, 0.22) * u, c + Vector2(-0.14, 0.22) * u])
		draw_colored_polygon(boot, Color("8A5530"))
		draw_rect(Rect2(c + Vector2(-0.14, 0.16) * u, Vector2(0.38, 0.06) * u), Color("5A3A1E"))
		draw_line(c + Vector2(0.3, -0.26) * u, c + Vector2(0.3, -0.12) * u, Color("4CAF50"), 3.0, true)
		draw_line(c + Vector2(0.23, -0.19) * u, c + Vector2(0.37, -0.19) * u, Color("4CAF50"), 3.0, true)
