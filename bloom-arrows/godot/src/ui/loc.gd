class_name Loc
extends RefCounted
## Localisation layer. Korean is the SOURCE language: `Loc.t(korean_text)` returns the text for the active language and
## falls back to the Korean source when a translation is missing, so a gap can never crash or blank the UI.
##
## Translations are DATA, not code: one JSON file per language, `data/i18n/<code>.json`, mapping Korean source text
## to the translated text. To add a language: append it to LANGS, run `python3 tools/i18n.py scaffold <code>`,
## fill in the file, and run the tests (tests/test_loc.gd checks coverage, placeholders and line breaks).
## `pref` = "auto" (follow the device language) | any code in LANGS. Tests never call set_pref, so they stay Korean.

const SOURCE := "ko"
const FALLBACK := "en"   # device languages that are not in LANGS get this one
const DIR := "res://data/i18n/"
## code, label shown in settings (always in that language's own name)
const LANGS := [["ko", "한국어"], ["en", "English"]]

static var lang: String = SOURCE
static var pref: String = "auto"
static var _tables: Dictionary = {}   # code -> Dictionary, loaded on first use


static func t(ko: String) -> String:
	if lang == SOURCE:
		return ko
	return str(table(lang).get(ko, ko))


static func codes() -> Array:
	var out := []
	for l in LANGS:
		out.append(l[0])
	return out


static func prefs() -> Array:
	return ["auto"] + codes()


static func table(code: String) -> Dictionary:
	if not _tables.has(code):
		var d := {}
		var path := DIR + code + ".json"
		if FileAccess.file_exists(path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				d = parsed
		_tables[code] = d
	return _tables[code]


static func set_pref(p: String, device_locale: String = "") -> void:
	pref = p if prefs().has(p) else "auto"
	if pref == "auto":
		var loc := device_locale if device_locale != "" else OS.get_locale_language()
		lang = FALLBACK
		for c in codes():
			if loc.begins_with(c):
				lang = c
	else:
		lang = pref


## Next preference in the settings cycle: auto -> each language -> auto.
static func next_pref(p: String) -> String:
	var all := prefs()
	return all[(all.find(p) + 1) % all.size()]


static func pref_label(p: String) -> String:
	for l in LANGS:
		if l[0] == p:
			return l[1]
	return "Auto / 자동"
