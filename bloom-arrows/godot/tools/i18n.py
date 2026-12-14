#!/usr/bin/env python3
"""Translation helper (the Godot test tests/test_loc.gd is the gate; this is for authoring).

  python3 tools/i18n.py check              # per language: missing / unused keys
  python3 tools/i18n.py scaffold <code>    # write data/i18n/<code>.json with the English text as a draft to translate
                                           # (keeps existing entries; add the code to Loc.LANGS afterwards)

Source strings = every Loc.t("...") literal in src/**/*.gd plus the tutorial/story/shop tables in tips.gd, story.gd, cosmetics.gd and achievements.gd.
"""
import json, re, sys, glob, os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
I18N = os.path.join(ROOT, "data", "i18n")
LIT = re.compile(r'Loc\.t\("((?:[^"\\]|\\.)*)"\)')
STR = re.compile(r'"((?:[^"\\]|\\.)*)"')
HANGUL = re.compile(r'[가-힣]')


def unescape(s):
    return json.loads('"' + s + '"')


def source_keys():
    keys = {}
    for f in sorted(glob.glob(os.path.join(ROOT, "src", "**", "*.gd"), recursive=True)):
        text = open(f, encoding="utf8").read()
        for m in LIT.finditer(text):
            keys[unescape(m.group(1))] = True
        if f.endswith(("tips.gd", "story.gd", "cosmetics.gd", "achievements.gd", "yard.gd", "yard_sky.gd", "chapters.gd")):   # tables read through Loc.t() inside accessors
            for line in text.split("\n"):
                code = line.split("#", 1)[0] if "http" not in line else line
                if "const APP_NAME" in code or "PRIVACY_URL" in code:
                    continue
                for m in STR.finditer(code):
                    if HANGUL.search(m.group(1)):
                        keys[unescape(m.group(1))] = True
    return list(keys)


def load(code):
    p = os.path.join(I18N, code + ".json")
    return json.load(open(p, encoding="utf8")) if os.path.exists(p) else {}


def langs():
    return sorted(os.path.basename(p)[:-5] for p in glob.glob(os.path.join(I18N, "*.json")))


def main(argv):
    if len(argv) >= 2 and argv[1] == "check":
        keys = source_keys()
        bad = 0
        for code in langs():
            t = load(code)
            missing = [k for k in keys if k not in t]
            unused = [k for k in t if k not in keys]
            print(f"[{code}] {len(t)} entries, {len(keys)} source strings, missing {len(missing)}, unused {len(unused)}")
            for k in missing: print("  missing:", k.replace("\n", "\\n"))
            for k in unused: print("  unused: ", k.replace("\n", "\\n"))
            bad += len(missing) + len(unused)
        return 1 if bad else 0
    if len(argv) >= 3 and argv[1] == "scaffold":
        code = argv[2]
        existing = load(code)
        draft = load("en")
        out = {k: existing.get(k, draft.get(k, "")) for k in source_keys()}
        os.makedirs(I18N, exist_ok=True)
        with open(os.path.join(I18N, code + ".json"), "w", encoding="utf8") as fh:
            json.dump(out, fh, ensure_ascii=False, indent="\t")
            fh.write("\n")
        todo = sum(1 for k in out if k not in existing)
        print(f"wrote data/i18n/{code}.json ({len(out)} entries, {todo} new drafts from English; translate them, then add '{code}' to Loc.LANGS)")
        return 0
    print(__doc__)
    return 2


sys.exit(main(sys.argv))
