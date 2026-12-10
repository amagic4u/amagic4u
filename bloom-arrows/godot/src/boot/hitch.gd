class_name Hitch
extends RefCounted
## Temporary device diagnostics: remembers frames that took longer than THRESHOLD_MS (main-thread stalls),
## shown on the info page. Remove together with Trace once the music stutter is understood.

const THRESHOLD_MS := 50.0
const KEEP := 6

static var count := 0
static var recent: Array[String] = []


## Called once per frame with the frame time in seconds and the time since launch in seconds.
static func feed(delta: float, at_sec: float) -> void:
	if delta * 1000.0 <= THRESHOLD_MS:
		return
	count += 1
	recent.append("%.1fs:%dms" % [at_sec, int(delta * 1000.0)])
	if recent.size() > KEEP:
		recent.pop_front()
	Trace.mark("hitch %dms" % int(delta * 1000.0))


static func summary() -> String:
	if count == 0:
		return "hitch 0"
	return "hitch %d  %s" % [count, "  ".join(recent)]
