#!/usr/bin/env python3
"""Sinov izi: natijasiga ta'sir qila oladigan hamma fayl mazmunidan hisoblanadi (tools/godot-test.sh ishlatadi).
Iz o'zgarmagan va oxirgi marta o'tgan sinov qayta yurgizilmaydi. python3 tools/godot-sinov-iz.py <qism>... -> har qatorda "iz qism"
Skriptlar bog'liqligi class_name, autoload va res:// yo'llari bo'yicha zanjir qilib topiladi, qo'lda ro'yxat yo'q.
Rasm va ovozlar faqat `korinish` izida: boshqa to'plamlar oynasiz, piksellarni o'qimaydi. --zanjir <to'plam> — fayllar ro'yxati."""
import hashlib, os, re, subprocess, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot")
SUITES = ["xarita", "harakat", "iqtisod", "jang", "saqlash", "kampaniya", "raqib", "korinish"]

def files(*dirs):
    for d in dirs:
        for r, _, fs in os.walk(os.path.join(ROOT, d)):
            if "/output" in r: continue
            for f in fs:
                if not f.endswith((".uid", ".import")): yield os.path.relpath(os.path.join(r, f), ROOT)

raw = {f: open(os.path.join(ROOT, f), "rb").read() for f in sorted(files("scripts", "tests", "data", "shaders"))}
raw["project.godot"] = open(os.path.join(ROOT, "project.godot"), "rb").read()
code = {f: re.sub(r'(^|\s)#(?![0-9a-fA-F]{6}).*', "", raw[f].decode(), flags=re.M) for f in raw if f.endswith(".gd")}
names = {}
for f, s in code.items():
    m = re.search(r"^class_name (\w+)", s, re.M)
    if m: names[m[1]] = f
for m in re.finditer(r'^(\w+)="\*?res://(.+?)"', raw["project.godot"].decode(), re.M):
    if m[2].endswith(".gd"): names[m[1]] = m[2]
links = {f: ({names[w] for w in set(re.findall(r"\b[A-Z]\w*", s)) if w in names} | {p for p in re.findall(r'res://([\w./]+\.gd)', s) if p in code}) - {f} for f, s in code.items()}

def closure(suite):
    seen, todo = set(), ["tests/suites/%s.gd" % suite, "tests/suite.gd"]
    while todo:
        f = todo.pop()
        if f in seen: continue
        seen.add(f); todo += links.get(f, ())
    return seen

def heavy(f): return f.startswith(("shaders/", "data/sounds/", "data/portraits/", "data/fonts/")) or f.startswith("data/") and (f.endswith(".png") or re.match(r"data/(sprites|shade_\w+|ui\w*)\.json", f))

ver = subprocess.run(["godot", "--version"], capture_output=True).stdout
where = {}
for s in SUITES:
    for t in re.findall(r"^\t(\w+) = (?:KERAK|CHUQUR|OLCHOV|ESKI)", code["tests/suites/%s.gd" % s], re.M): where.setdefault(t, s)
def mark(part):
    s = re.split(r"[+.=]", part)[0]; s = s if s in SUITES else where.get(s, "")
    h = hashlib.sha256(ver + part.encode())
    use = set(code) if not s else closure(s)
    use |= {f for f in raw if not f.endswith(".gd") and (s in ("korinish", "") or not heavy(f))} | {"tests/run_tests.gd"}
    for f in sorted(use): h.update(f.encode() + hashlib.sha256(raw[f]).digest())
    return h.hexdigest()[:20]
if sys.argv[1:2] == ["--zanjir"]:
    for f in sorted(closure(sys.argv[2])): print(f)
else:
    for p in sys.argv[1:]: print(mark(p), p)
