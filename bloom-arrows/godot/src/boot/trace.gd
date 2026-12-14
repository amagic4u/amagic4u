class_name Trace
extends RefCounted
## Temporary crash breadcrumbs for device testing. Every mark is written to disk at once, so the last line
## shows where a native crash happened. The next launch shows the previous run's tail if it ended abnormally.

const PATH := "user://trace.log"
const PREV := "user://trace_prev.log"
const MAX_BYTES := 40000
const TAIL_LINES := 16

static var enabled := true
static var count := 0   # marks written so far (tests use it to prove hot paths stay free of file I/O)


## Call once at startup: keeps the previous run's file and starts a fresh one.
static func begin() -> void:
	if FileAccess.file_exists(PATH):
		var old := FileAccess.get_file_as_string(PATH)
		var f := FileAccess.open(PREV, FileAccess.WRITE)
		if f != null:
			f.store_string(old)
			f.close()
	var n := FileAccess.open(PATH, FileAccess.WRITE)
	if n != null:
		n.store_string("start %d\n" % Time.get_ticks_msec())
		n.close()


static func mark(tag: String) -> void:
	if not enabled:
		return
	count += 1
	var f: FileAccess = null
	if FileAccess.file_exists(PATH):
		f = FileAccess.open(PATH, FileAccess.READ_WRITE)
		if f != null:
			if f.get_length() > MAX_BYTES:
				f.close()
				f = FileAccess.open(PATH, FileAccess.WRITE)   # runaway guard: start over
			else:
				f.seek_end()
	else:
		f = FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string("%d %s\n" % [Time.get_ticks_msec(), tag])
	f.close()


## Tail of the previous run when it did not end with a normal pause/quit mark, else "".
static func previous_crash_tail() -> String:
	if not FileAccess.file_exists(PREV):
		return ""
	var lines := FileAccess.get_file_as_string(PREV).strip_edges().split("\n")
	if lines.size() < 2:
		return ""
	# the app may be killed while in the background (e.g. an update install): focus "notif" lines after
	# a pause mark are not a crash
	var idx := lines.size() - 1
	while idx > 0 and (lines[idx] as String).contains(" notif "):
		idx -= 1
	var last: String = lines[idx]
	if last.ends_with(" pause") or last.ends_with(" quit"):
		return ""
	return "\n".join(lines.slice(maxi(0, lines.size() - TAIL_LINES)))
