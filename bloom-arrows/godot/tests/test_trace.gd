extends TestCase
## Crash breadcrumbs: abnormal ends report a tail, normal pause/quit ends do not.


func _write_prev(text: String) -> void:
	var f := FileAccess.open(Trace.PREV, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_abnormal_end_reports_tail() -> void:
	_write_prev("1 start\n2 snd win pre\n")
	check(Trace.previous_crash_tail().contains("snd win pre"), "last marks shown")


func test_normal_end_reports_nothing() -> void:
	_write_prev("1 start\n2 snd pop post\n3 pause\n")
	check(Trace.previous_crash_tail() == "", "pause is a normal end")
	_write_prev("1 start\n2 quit\n")
	check(Trace.previous_crash_tail() == "", "quit is a normal end")


func test_tail_is_limited() -> void:
	var s := ""
	for i in 100:
		s += "%d mark%d\n" % [i, i]
	_write_prev(s)
	check(Trace.previous_crash_tail().split("\n").size() <= Trace.TAIL_LINES, "tail capped")
	DirAccess.remove_absolute(Trace.PREV)
