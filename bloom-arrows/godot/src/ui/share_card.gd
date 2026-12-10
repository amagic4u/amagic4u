class_name ShareCard
extends Control
## 1080x1350 result card drawn off-screen (SubViewport) and saved as PNG. No network, no personal data on the card.

const W := 1080
const H := 1350


## Renders the card and returns the Image (null if rendering failed). Call with `await`.
static func render(host: Node, stage: int, stars: int, score: int) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var card := ShareCard.new()
	card.theme = UIKit.make_theme()
	card.size = Vector2(W, H)
	card.build(stage, stars, score)
	vp.add_child(card)
	host.add_child(vp)
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img


## Pictures folder when the platform allows writing there, otherwise the app's private folder.
static func save(img: Image, stage: int) -> String:
	var name := "BloomArrows_stage%d.png" % stage
	var dirs: Array[String] = []
	var pics := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if pics != "":
		dirs.append(pics)
	dirs.append(OS.get_user_data_dir())
	for d in dirs:
		var path := d.path_join(name)
		if img.save_png(path) == OK:
			return path
	return ""


func build(stage: int, stars: int, score: int) -> void:
	var bg := ArtLib.tex("bg_full")
	if bg != null:
		var s := maxf(float(W) / bg.get_width(), float(H) / bg.get_height())
		var tr := TextureRect.new()
		tr.texture = bg
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.size = bg.get_size() * s
		tr.position = (Vector2(W, H) - tr.size) * 0.5
		add_child(tr)
	else:
		var c := ColorRect.new()
		c.color = Color("DDEBC8")
		c.size = Vector2(W, H)
		add_child(c)
	var veil := ColorRect.new()
	veil.color = Color(0.1, 0.2, 0.1, 0.28)
	veil.size = Vector2(W, H)
	add_child(veil)

	var panel := SignPanel.new()
	panel.position = Vector2(90, 150)
	panel.size = Vector2(900, 860)
	panel.ropes = true
	panel.ribbon_y = 30.0
	panel.ribbon_h = 130.0
	add_child(panel)
	var title := UIKit.label(Tips.APP_NAME, 80, Color("4A2F18"))
	title.position = Vector2(90, 66 + 150)
	title.size = Vector2(900, 100)
	add_child(title)

	var head := UIKit.label(Loc.t("스테이지 %d 클리어!") % stage, 80, Palette.INK)
	head.position = Vector2(90, 400)
	head.size = Vector2(900, 110)
	add_child(head)
	for i in 3:
		var st: Control = UIKit.icon("star_full" if i < stars else "star_empty", 190.0)
		if st == null:
			st = UIKit.label("★", 150, Color("FFC94D") if i < stars else Color(0, 0, 0, 0.2))
		st.size = Vector2(190, 190)
		st.position = Vector2(205 + i * 220, 530)
		add_child(st)
	var sc := UIKit.label(Loc.t("점수 %d") % score, 72, Palette.INK)
	sc.position = Vector2(90, 770)
	sc.size = Vector2(900, 100)
	add_child(sc)
	var tag := UIKit.label(Loc.t("같은 꽃씨를 이어 정원을 가꿔요"), 44, Color("FFF8E6"))
	tag.add_theme_color_override("font_outline_color", Color("3A2814"))
	tag.add_theme_constant_override("outline_size", 8)
	tag.position = Vector2(90, 1230)
	tag.size = Vector2(900, 70)
	add_child(tag)

	var g := ArtLib.tex("gardener_cheer")
	if g != null:
		var gr := TextureRect.new()
		gr.texture = g
		gr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		gr.size = Vector2(g.get_width() * 0.74, g.get_height() * 0.74)
		gr.position = Vector2(W - gr.size.x - 70, 1020 - gr.size.y * 0.5 - 30)
		gr.z_index = 2
		add_child(gr)
