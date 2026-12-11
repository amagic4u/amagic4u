class_name AdConfig
extends RefCounted
## AdMob identifiers. The app id lives in project.godot (admob/general/android/app_id) and the AndroidManifest.
## Debug builds ALWAYS use Google's sample unit so the developer never taps real ads (account-suspension risk).

const TEST_REWARDED_UNIT := "ca-app-pub-3940256099942544/5224354917"   # Google's published sample rewarded unit
## Paste the real rewarded unit id here ("ca-app-pub-4454559507961854/..."); empty keeps the sample unit.
const REWARDED_UNIT := "ca-app-pub-4454559507961854/4769011173"


static func rewarded_unit(debug_build: bool = OS.is_debug_build()) -> String:
	if debug_build or REWARDED_UNIT == "":
		return TEST_REWARDED_UNIT
	return REWARDED_UNIT


static func is_test(debug_build: bool = OS.is_debug_build()) -> bool:
	return rewarded_unit(debug_build) == TEST_REWARDED_UNIT
