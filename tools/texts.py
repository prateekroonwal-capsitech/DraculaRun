"""Every text the player reads, in one table: game/assets/texts/texts.csv.
    python tools/texts.py            collects the texts and writes the table (translations already in it stay)
    python tools/texts.py --check    only says what is missing or no longer used (exit 1)
The English text is the key. A new language = a new column with its code (de, fr, hi ...) after "en", then
  godot --headless --path . --import
and its file game/assets/texts/texts.<code>.translation in Project Settings > Localization. The phone's language picks the column, English fills the gaps.
In a script a text stands in tr("..."), in TranslationServer.translate("...") (static functions), in a const TEXT or TEXTS, in "name"/"line" of the capes, or in an
exported String that ends in _text or _title. %d and %s in a text are filled in by the game: a translation needs the same ones in the same order."""
import csv, glob, json, os, re, sys

sys.stdout.reconfigure(encoding="utf-8")

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TABLE = os.path.join(ROOT, "game", "assets", "texts", "texts.csv")
LIT = r'"((?:[^"\\]|\\.)*)"'
IN_SCENE = re.compile(r'^(?:text|tooltip_text|placeholder_text|hint|level_title|act_kicker|act_title|act_text|display_name) = ' + LIT, re.M | re.S)
IN_SCRIPT = [re.compile(p) for p in (r'\btr\(' + LIT, r'\btranslate\(' + LIT, r'"(?:name|line)": ' + LIT, r'^@export(?:_multiline)? var \w+_(?:text|title): String = ' + LIT)]
IN_SCRIPT[-1] = re.compile(IN_SCRIPT[-1].pattern, re.M | re.S)
BLOCK = re.compile(r'^const TEXTS?\b.*?^}', re.M | re.S)
STEPS = re.compile(r'^tutorial_steps = PackedStringArray\((.*?)\)$', re.M | re.S)
ONLY_IN_THE_EDITOR = {"Body", "dbg", "1 · Level", "?!z", "Level", "Night Violet", "Stay in the shadows.", "Next"}   # stand-ins in the scenes: a script writes over them before anybody sees them

def value(lit):
    return json.loads('"' + lit.replace("\n", "\\n").replace("\t", "\\t") + '"')

def collect():
    found = {}
    def add(text, path):
        if re.search(r"[^\W\d_]{2}", text) and text not in ONLY_IN_THE_EDITOR:
            found.setdefault(text, os.path.splitext(os.path.basename(path))[0])
    files = sorted(glob.glob(os.path.join(ROOT, "game", "**", "*.*"), recursive=True))
    files = [f for f in files if not re.search(r"[\\/](test|debug)[\\/]|LevelLab|LevelValidator", f)]
    for f in files:
        if f.endswith(".gd"):
            s = open(f, encoding="utf-8").read()
            for m in sorted((m for p in IN_SCRIPT for m in p.finditer(s)), key=lambda m: m.start()): add(value(m.group(1)), f)
            for b in BLOCK.findall(s):
                for lit in re.findall(r': ' + LIT, b): add(value(lit), f)
    filled = [re.compile(re.escape(t).replace("%d", r"\d+").replace("%s", ".+") + r"\Z", re.S) for t in found if "%" in t]
    for f in files:
        if f.endswith((".tscn", ".tres")):
            s = open(f, encoding="utf-8").read()
            for lit in IN_SCENE.findall(s) + [l for b in STEPS.findall(s) for l in re.findall(LIT, b, re.S)]:
                t = value(lit)
                if not any(p.match(t) for p in filled): add(t, f)   # "Level 1" in a scene is a stand-in for "Level %d"
    return found

def main():
    found, old, langs = collect(), {}, ["en"]
    if os.path.exists(TABLE):
        rows = list(csv.DictReader(open(TABLE, encoding="utf-8", newline="")))
        old = {r["keys"]: r for r in rows}
        langs = [c for c in rows[0] if c not in ("keys", "_where")]
    new, gone = [t for t in found if t not in old], [t for t in old if t not in found]
    for t in new: print("new:  ", json.dumps(t, ensure_ascii=False), "(%s)" % found[t])
    for t in gone: print("gone: ", json.dumps(t, ensure_ascii=False))
    bad = 0
    for t, r in old.items():
        for l in langs:
            if r[l] and re.findall("%[ds]", r[l]) != re.findall("%[ds]", t): bad += 1; print("%d and %s differ in", l + ":", json.dumps(r[l], ensure_ascii=False))
    print("%d texts, %d new, %d gone" % (len(found), len(new), len(gone)), *("| %s: %d missing" % (l, sum(1 for t in found if not old.get(t, {}).get(l))) for l in langs if l != "en"))
    if "--check" in sys.argv: sys.exit(1 if new or gone or bad else 0)
    os.makedirs(os.path.dirname(TABLE), exist_ok=True)
    with open(TABLE, "w", encoding="utf-8", newline="") as f:
        w = csv.writer(f, lineterminator="\n"); w.writerow(["keys", *langs, "_where"])
        for t, where in found.items(): w.writerow([t, *(old.get(t, {}).get(l) or (t if l == "en" else "") for l in langs), where])

main()
