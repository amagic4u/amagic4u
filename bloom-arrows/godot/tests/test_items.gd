extends TestCase
## Garden items replace the arrows: goal words are unique, and the in-game mascot only shows while it speaks.


func test_goal_words_unique() -> void:
	var seen := {}
	for c in 5:
		var w := GameScreen._glyph_word(c)
		check(w != "" and not seen.has(w), "word %s unique" % w)
		seen[w] = true


func test_mascot_auto_hide_cycle() -> void:
	var m := Mascot.new()
	m.auto_hide = true
	m.modulate.a = 0.0
	m._process(0.1)
	check(m.modulate.a == 0.0, "hidden while idle")
	m.react(Mascot.Mood.HAPPY, "", 1.0)
	for i in 10:
		m._process(0.1)
	check(m.modulate.a > 0.99, "visible while reacting")
	for i in 60:
		m._process(0.1)
	check(m.modulate.a < 0.01, "hides again after the line ends")
	m.free()
