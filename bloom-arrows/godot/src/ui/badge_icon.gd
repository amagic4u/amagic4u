class_name BadgeIcon
extends RefCounted
## 배지 아이콘: 공통 원판 + id별 모티프(코드 드로잉, 외부 에셋 없음).
## 잠금 상태는 모티프를 회색 단색으로 그린다.

const MOTIFS := [
	"first_clear", "clears_25", "clears_100", "long_8", "long_12",
	"combo_5", "combo_10", "blooms_100", "blooms_500", "bonus_5",
	"bonus_25", "stars3_5", "stars3_30", "timed_5", "merges_5",
	"merges_30", "flower_5", "flower_10", "streak_7", "score_20000",
]

const GREY := Color("A8A59D")
const GREY_DARK := Color("8F8C84")


static func has_motif(id: String) -> bool:
	return MOTIFS.has(id)


static func draw(cv: CanvasItem, id: String, c: Vector2, r: float, done: bool) -> void:
	cv.draw_circle(c, r, Color("8A5A2B") if done else Color("9A9A9A"))
	cv.draw_circle(c, r * 0.88, Color("FFF1C9") if done else Color("D8D5CE"))
	var u := r * 0.88 / 29.0  # 안쪽 반지름 29 기준 배율
	_motif(cv, id if has_motif(id) else "flower_5", c, u, done)


static func _col(done: bool, color: Color) -> Color:
	return color if done else GREY


static func _dark(done: bool) -> Color:
	return Color("5A3A1E") if done else GREY_DARK


static func _poly(cv: CanvasItem, c: Vector2, u: float, pts: Array, color: Color) -> void:
	var p := PackedVector2Array()
	for v in pts:
		p.append(c + (v as Vector2) * u)
	cv.draw_colored_polygon(p, color)


static func _line(cv: CanvasItem, c: Vector2, u: float, pts: Array, color: Color, w: float) -> void:
	var p := PackedVector2Array()
	for v in pts:
		p.append(c + (v as Vector2) * u)
	cv.draw_polyline(p, color, w * u, true)


static func _star(cv: CanvasItem, c: Vector2, rad: float, color: Color) -> void:
	var p := PackedVector2Array()
	for k in 10:
		var a := TAU * k / 10.0 - PI / 2.0
		var rr := rad if k % 2 == 0 else rad * 0.45
		p.append(c + Vector2(cos(a), sin(a)) * rr)
	cv.draw_colored_polygon(p, color)


static func _flower(cv: CanvasItem, c: Vector2, rad: float, petal: Color, center: Color, n := 5) -> void:
	for k in n:
		var a := TAU * k / float(n) - PI / 2.0
		cv.draw_circle(c + Vector2(cos(a), sin(a)) * rad * 0.62, rad * 0.45, petal)
	cv.draw_circle(c, rad * 0.32, center)


static func _motif(cv: CanvasItem, id: String, c: Vector2, u: float, done: bool) -> void:
	var green := _col(done, Color("4FA35A"))
	var brown := _col(done, Color("8A5A2B"))
	var gold := _col(done, Color("F2B73D"))
	var pink := _col(done, Color("E9799C"))
	var red := _col(done, Color("E5603A"))
	var blue := _col(done, Color("4AA3D8"))
	var dark := _dark(done)
	match id:
		"first_clear":  # 새싹
			_line(cv, c, u, [Vector2(0, 18), Vector2(0, -2)], green, 4.0)
			_poly(cv, c, u, [Vector2(0, -2), Vector2(-17, -8), Vector2(-14, -20), Vector2(0, -8)], green)
			_poly(cv, c, u, [Vector2(0, 2), Vector2(16, -4), Vector2(14, -17), Vector2(0, -4)], _col(done, Color("79C46A")))
		"clears_25":  # 삽
			_line(cv, c, u, [Vector2(0, -19), Vector2(0, 4)], brown, 5.0)
			_line(cv, c, u, [Vector2(-7, -19), Vector2(7, -19)], brown, 4.0)
			_poly(cv, c, u, [Vector2(-9, 3), Vector2(9, 3), Vector2(7, 19), Vector2(0, 23), Vector2(-7, 19)], _col(done, Color("9AA7B0")))
		"clears_100":  # 울타리
			for k in 4:
				var x := -18.0 + k * 12.0
				_poly(cv, c, u, [Vector2(x - 4, 18), Vector2(x - 4, -8), Vector2(x, -15), Vector2(x + 4, -8), Vector2(x + 4, 18)], _col(done, Color("C98E4B")))
			_line(cv, c, u, [Vector2(-22, 0), Vector2(22, 0)], brown, 4.0)
			_line(cv, c, u, [Vector2(-22, 11), Vector2(22, 11)], brown, 4.0)
		"long_8":  # 굽은 길
			_line(cv, c, u, [Vector2(-18, 16), Vector2(-18, 0), Vector2(0, 0), Vector2(0, -16), Vector2(18, -16)], blue, 7.0)
			cv.draw_circle(c + Vector2(-18, 16) * u, 5.0 * u, dark)
			cv.draw_circle(c + Vector2(18, -16) * u, 5.0 * u, gold)
		"long_12":  # 긴 지그재그
			_line(cv, c, u, [Vector2(-20, 18), Vector2(-20, 6), Vector2(-8, 6), Vector2(-8, -6), Vector2(6, -6), Vector2(6, -18), Vector2(20, -18)], _col(done, Color("2FA58B")), 6.0)
			for p in [Vector2(-20, 18), Vector2(-8, 6), Vector2(6, -6), Vector2(20, -18)]:
				cv.draw_circle(c + p * u, 4.0 * u, gold)
		"combo_5":  # 불꽃
			_poly(cv, c, u, [Vector2(0, -22), Vector2(14, -2), Vector2(16, 10), Vector2(8, 20), Vector2(-8, 20), Vector2(-16, 10), Vector2(-12, -4), Vector2(-4, 2)], red)
			_poly(cv, c, u, [Vector2(0, 0), Vector2(8, 10), Vector2(5, 18), Vector2(-5, 18), Vector2(-8, 10)], gold)
		"combo_10":  # 번개
			_poly(cv, c, u, [Vector2(4, -22), Vector2(-12, 3), Vector2(-1, 3), Vector2(-5, 22), Vector2(13, -5), Vector2(2, -5), Vector2(10, -22)], gold)
			_line(cv, c, u, [Vector2(4, -22), Vector2(-12, 3), Vector2(-1, 3), Vector2(-5, 22), Vector2(13, -5), Vector2(2, -5), Vector2(10, -22), Vector2(4, -22)], dark, 1.6)
		"blooms_100":  # 꽃 한 송이
			_line(cv, c, u, [Vector2(0, 8), Vector2(0, 22)], green, 3.5)
			_flower(cv, c + Vector2(0, -4) * u, 20.0 * u, pink, gold)
		"blooms_500":  # 꽃다발
			_line(cv, c, u, [Vector2(0, 6), Vector2(0, 22)], green, 3.0)
			_line(cv, c, u, [Vector2(-12, 2), Vector2(0, 22)], green, 3.0)
			_line(cv, c, u, [Vector2(12, 2), Vector2(0, 22)], green, 3.0)
			_flower(cv, c + Vector2(-13, -2) * u, 13.0 * u, _col(done, Color("B07CD0")), gold)
			_flower(cv, c + Vector2(13, -2) * u, 13.0 * u, _col(done, Color("F0C34A")), red)
			_flower(cv, c + Vector2(0, -12) * u, 14.0 * u, pink, gold)
		"bonus_5":  # 리본 메달
			_poly(cv, c, u, [Vector2(-12, -22), Vector2(-2, -22), Vector2(4, -4), Vector2(-6, -4)], red)
			_poly(cv, c, u, [Vector2(12, -22), Vector2(2, -22), Vector2(-4, -4), Vector2(6, -4)], blue)
			cv.draw_circle(c + Vector2(0, 8) * u, 13.0 * u, gold)
			cv.draw_circle(c + Vector2(0, 8) * u, 8.5 * u, _col(done, Color("FFE28A")))
		"bonus_25":  # 왕관
			_poly(cv, c, u, [Vector2(-20, 14), Vector2(-22, -10), Vector2(-10, 0), Vector2(0, -16), Vector2(10, 0), Vector2(22, -10), Vector2(20, 14)], gold)
			_poly(cv, c, u, [Vector2(-20, 14), Vector2(20, 14), Vector2(20, 20), Vector2(-20, 20)], _col(done, Color("D9951F")))
			cv.draw_circle(c + Vector2(0, 5) * u, 3.5 * u, red)
		"stars3_5":  # 별
			_star(cv, c, 24.0 * u, gold)
		"stars3_30":  # 별 3개
			_star(cv, c + Vector2(0, -6) * u, 15.0 * u, gold)
			_star(cv, c + Vector2(-13, 10) * u, 12.0 * u, gold)
			_star(cv, c + Vector2(13, 10) * u, 12.0 * u, gold)
		"timed_5":  # 시계
			cv.draw_circle(c, 21.0 * u, dark)
			cv.draw_circle(c, 17.5 * u, _col(done, Color("FFFDF4")))
			_line(cv, c, u, [Vector2(0, 0), Vector2(0, -11)], dark, 3.0)
			_line(cv, c, u, [Vector2(0, 0), Vector2(8, 4)], red, 3.0)
			cv.draw_circle(c, 2.5 * u, dark)
		"merges_5":  # 겹친 두 원
			cv.draw_circle(c + Vector2(-8, 0) * u, 14.0 * u, _col(done, Color("E9799C")))
			cv.draw_circle(c + Vector2(8, 0) * u, 14.0 * u, _col(done, Color("4AA3D8")))
			cv.draw_circle(c, 6.0 * u, _col(done, Color("FFF1C9")))
		"merges_30":  # 겹친 세 원
			cv.draw_circle(c + Vector2(-9, 7) * u, 13.0 * u, pink)
			cv.draw_circle(c + Vector2(9, 7) * u, 13.0 * u, blue)
			cv.draw_circle(c + Vector2(0, -9) * u, 13.0 * u, _col(done, Color("F0C34A")))
			cv.draw_circle(c + Vector2(0, 2) * u, 5.0 * u, _col(done, Color("FFF1C9")))
		"flower_5":  # 화분 꽃
			_line(cv, c, u, [Vector2(0, 6), Vector2(0, -2)], green, 3.0)
			_flower(cv, c + Vector2(0, -10) * u, 17.0 * u, pink, gold)
			_poly(cv, c, u, [Vector2(-14, 6), Vector2(14, 6), Vector2(10, 22), Vector2(-10, 22)], _col(done, Color("C9704A")))
		"flower_10":  # 큰 꽃 + 반짝이
			_flower(cv, c, 26.0 * u, _col(done, Color("B07CD0")), gold, 8)
			_star(cv, c + Vector2(-19, -19) * u, 6.0 * u, _col(done, Color("FFE28A")))
			_star(cv, c + Vector2(20, 17) * u, 5.0 * u, _col(done, Color("FFE28A")))
		"streak_7":  # 달력
			_poly(cv, c, u, [Vector2(-19, -14), Vector2(19, -14), Vector2(19, 20), Vector2(-19, 20)], _col(done, Color("FFFDF4")))
			_poly(cv, c, u, [Vector2(-19, -14), Vector2(19, -14), Vector2(19, -5), Vector2(-19, -5)], red)
			for k in 7:
				var col := k % 4
				var row := k / 4
				cv.draw_circle(c + Vector2(-12.0 + col * 8.0, 4.0 + row * 9.0) * u, 2.6 * u, dark)
		"score_20000":  # 트로피
			_poly(cv, c, u, [Vector2(-13, -20), Vector2(13, -20), Vector2(11, 0), Vector2(0, 7), Vector2(-11, 0)], gold)
			_line(cv, c, u, [Vector2(-13, -16), Vector2(-20, -16), Vector2(-17, -4), Vector2(-11, -2)], gold, 3.0)
			_line(cv, c, u, [Vector2(13, -16), Vector2(20, -16), Vector2(17, -4), Vector2(11, -2)], gold, 3.0)
			_line(cv, c, u, [Vector2(0, 7), Vector2(0, 15)], gold, 5.0)
			_poly(cv, c, u, [Vector2(-9, 15), Vector2(9, 15), Vector2(9, 21), Vector2(-9, 21)], brown)
		_:
			_flower(cv, c, 26.0 * u, pink, gold)
