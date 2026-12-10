class_name PopupAudit
extends RefCounted
## Layout auditor for popups: walks a screen's visible Labels and Buttons and reports
##  - text wider than its box (text would run out of the popup),
##  - boxes outside the safe column (covered by the card's vines),
##  - centred labels / button rows that are off the popup centre axis (PopupStyle.CENTER_X),
##  - overlapping boxes inside one popup.
## `set_meta("axis", "left")` marks an intentionally left-aligned row (it is only checked against the safe column).

const AXIS_TOL := 8.0       # the card art itself is a few px off-centre
const SAFE_LEFT := 90.0     # CARD_X + 50: beyond this the vines start
const SAFE_RIGHT := 630.0

static var last_count := 0   # items inspected by the last run (tests assert > 0 so an empty audit cannot pass)


## `screen` is the node whose x = column origin (HomeScreen / GameScreen); only descendants of `scope` are audited.
static func run(screen: Control, scope: Node = null) -> Array[String]:
	var out: Array[String] = []
	var items: Array[Control] = []
	_collect(scope if scope != null else screen, items)
	last_count = items.size()
	var origin := screen.global_position.x
	var rows := {}
	for c in items:
		var r := c.get_global_rect()
		r.position.x -= origin
		var name := "%s '%s'" % [c.get_class(), _text_of(c).replace("\n", "/")]
		var marked: bool = c.has_meta("axis")   # "left" / "grid": an intentional off-axis row, only the safe column applies
		if c is Label:
			var lab := c as Label
			if lab.autowrap_mode == TextServer.AUTOWRAP_OFF:
				var w := _widest_line(lab)
				if w > r.size.x + 0.5:
					out.append("%s: text %.0fpx wider than its box %.0fpx" % [name, w, r.size.x])
			else:
				var th := UIKit.font().get_multiline_string_size(lab.text, lab.horizontal_alignment, r.size.x, lab.get_theme_font_size("font_size")).y
				if th > r.size.y + 6.0:
					out.append("%s: wrapped text %.0fpx taller than its box %.0fpx" % [name, th, r.size.y])
			if not marked and lab.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER and absf(r.get_center().x - PopupStyle.CENTER_X) > AXIS_TOL:
				out.append("%s: centre x %.0f is off the axis %.0f" % [name, r.get_center().x, PopupStyle.CENTER_X])
		elif c is Button and not marked:
			var key := int(round(r.position.y / 4.0))
			if not rows.has(key):
				rows[key] = []
			rows[key].append(r)
		var ext := r   # centred text is judged by the extent it really covers, not by its (often card-wide) box
		if c is Label and (c as Label).horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF:
			var tw := minf(_widest_line(c as Label), r.size.x)
			ext = Rect2(r.get_center().x - tw * 0.5, r.position.y, tw, r.size.y)
		if ext.position.x < SAFE_LEFT - 0.5 or ext.end.x > SAFE_RIGHT + 0.5:
			out.append("%s: extent %.0f..%.0f outside the safe column %.0f..%.0f" % [name, ext.position.x, ext.end.x, SAFE_LEFT, SAFE_RIGHT])
	for key in rows:
		var u: Rect2 = rows[key][0]
		for r in rows[key]:
			u = u.merge(r)
		if absf(u.get_center().x - PopupStyle.CENTER_X) > AXIS_TOL:
			out.append("button row at y=%.0f is centred at %.0f, not %.0f" % [u.position.y, u.get_center().x, PopupStyle.CENTER_X])
	for i in items.size():
		for j in range(i + 1, items.size()):
			if (items[i] is Button) == (items[j] is Button) and items[i].get_global_rect().grow(-1.0).intersects(items[j].get_global_rect().grow(-1.0)):
				if not (items[i].is_ancestor_of(items[j]) or items[j].is_ancestor_of(items[i])):
					out.append("overlap: '%s' and '%s'" % [_text_of(items[i]), _text_of(items[j])])
	return out


static func _collect(n: Node, into: Array[Control]) -> void:
	for ch in n.get_children():
		if ch is CanvasItem and not (ch as CanvasItem).visible:
			continue   # test nodes are not inside the scene tree, so only the node's own flag is usable
		if ch is Label and (ch as Label).text != "" and (ch as Control).size.x > 0.0:
			into.append(ch)
		elif ch is Button:
			into.append(ch)
			continue   # a button's own label is not audited separately
		_collect(ch, into)


static func _text_of(c: Control) -> String:
	if c is Label:
		return (c as Label).text
	if c is Button:
		return (c as Button).text
	return ""


static func _widest_line(l: Label) -> float:
	var px := l.get_theme_font_size("font_size")
	var f := UIKit.font()
	var w := 0.0
	for line in l.text.split("\n"):
		w = maxf(w, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	return w
