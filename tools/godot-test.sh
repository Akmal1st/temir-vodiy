#!/bin/sh
# Oynasiz sinovlar (ro'yxati va darajalari: godot/tests/suites/*.gd). Loglar: godot/tests/output/*.log
#   sh tools/godot-test.sh           — KERAK: har o'zgarishdan keyin
#   sh tools/godot-test.sh toliq     — KERAK + CHUQUR: relizdan oldin, AI, xarita yoki yo'l topish o'zgarsa
#   sh tools/godot-test.sh jang harakat.saf koloniya=arctic — faqat shular
# Kerak va toliq rejimda kodi ham, ma'lumoti ham o'zgarmagan, oxirgi marta o'tgan qism qayta yurgizilmaydi (godot-sinov-iz.py).
# Hammasini majburan yurgizish (relizdan oldin): YANGI=1 sh tools/godot-test.sh toliq
# Parallel: hamma yadro, past ustuvorlikda (JOBS=n bilan o'zgaradi): kompyuterda ishlash sekinlashmaydi
cd "$(dirname "$0")/.." || exit 1
mkdir -p godot/tests/output
# import (~7 s) faqat loyiha fayllari o'zgarganda
stamp=godot/.godot/sinov_import
if [ ! -f "$stamp" ] || [ -n "$(find godot -newer "$stamp" -type f -not -path 'godot/.godot/*' -not -path 'godot/tests/output/*' -print -quit)" ]; then
	: > "$stamp.yangi"
	godot --headless --path godot --import 2>&1 | grep ERROR || mv "$stamp.yangi" "$stamp"
fi
# sinov faylida xato bo'lsa, shu yerda to'xtaydi (parallel qismlar behuda kutmasin)
list=$(timeout 30 godot --headless --path godot res://tests/tests.tscn -- royxat 2>&1)
if printf '%s\n' "$list" | grep -A1 "SCRIPT ERROR\|Parse Error\|Failed to load"; then echo "XATO: sinov kodi yuklanmadi"; exit 1; fi
# yirik to'plamlar bo'laklarga bo'linadi: oxirida bittasini kutib qolmaslik uchun
need=
for s in $(printf '%s\n' "$list" | sed -n 's/^ROYXAT kerak \([a-z_]*\)\..*/\1/p' | sort -u); do
	case $s in xarita|harakat|iqtisod|jang) need="$need $s+1+3 $s+2+3 $s+3+3" ;; *) need="$need $s" ;; esac
done
deep=$(printf '%s\n' "$list" | sed -n 's/^ROYXAT chuqur //p' | sed '/raqib\.koloniya$/d')
for c in arctic sky port oasis fort caravan aurora geyser quake scorpion; do deep="$deep koloniya=$c"; done
case "${1:-kerak}" in
	kerak) keep=1; set -- $need ;;
	toliq) keep=1; set -- $deep $need ;;   # uzunlari avval: oxirida bittasini kutib qolmaslik uchun
esac
n=$(nproc 2>/dev/null || echo 4); [ $n -lt 3 ] && n=3
# o'tgan safar uzoq davom etgani avval (vaqt.txt), yangisi eng boshida
times=godot/tests/output/vaqt.txt
[ -f "$times" ] || : > "$times"
set -- $(for p in "$@"; do echo "$(awk -v p="$p" '$2 == p {t = $1} END {print t == "" ? 9999 : t}' "$times") $p"; done | sort -rn -s | cut -d' ' -f2)
marks=godot/tests/output/izlar.txt
[ -f "$marks" ] || : > "$marks"
now=$(python3 tools/godot-sinov-iz.py "$@")   # yurgizishdan oldin: sinov paytida fayl o'zgarsa, eski iz yoziladi va keyingi safar qayta yuradi
if [ -n "$keep" ] && [ -z "$YANGI" ] && [ -n "$now" ]; then
	all=$#
	set -- $(printf '%s\n' "$now" | grep -vxFf "$marks" | cut -d' ' -f2)
	[ $# -lt $all ] && echo "o'zgarmagan, oldin o'tgan: $((all - $#)) ta qism (qayta yurgizilmadi)"
	[ $# -eq 0 ] && { echo "jami: hammasi o'tgan holatda"; exit 0; }
fi
for p in "$@"; do rm -f "godot/tests/output/$p.log"; done
printf '%s\n' "$@" | xargs -P "${JOBS:-$n}" -I{} nice -n 5 sh -c 'timeout 300 godot --headless --path godot res://tests/tests.tscn -- "{}" > "godot/tests/output/{}.log" 2>&1 && ! grep -qE "SCRIPT ERROR|^ERROR: (Can|Index|Condition)" "godot/tests/output/{}.log" && echo "{}: OTDI" || { echo "{}: XATO"; exit 1; }'
r=$?
for p in "$@"; do
	l="godot/tests/output/$p.log"
	grep -qE "XATO|SCRIPT ERROR|^ERROR: (Can|Index|Condition)" "$l" && { echo "--- $p"; grep -E "XATO|SCRIPT ERROR|^ERROR: (Can|Index|Condition)" -A1 "$l" | head -20; }
	case $p in match=*|matrix=*|turnir=*) grep -E "^match|^turnir|^imkoniyat" "$l" ;; esac
done
grep -hE "^SINOV" $(for p in "$@"; do echo "godot/tests/output/$p.log"; done) 2>/dev/null | awk '{n++; for (i = 1; i <= NF; i++) if ($i == "tekshiruv,") c += $(i - 1)} END {printf "jami: %d sinov, %d tekshiruv\n", n, c}'
for p in "$@"; do awk -v p="$p" '/^SINOV/ {s += $(NF - 1)} END {if (s) print s, p}' "godot/tests/output/$p.log"; done | cat - "$times" | awk '!($2 in q) {q[$2] = 1; print}' > "$times.yangi" && mv "$times.yangi" "$times"
# faqat o'tganlarining izi yoziladi
for p in "$@"; do grep -q "NATIJA: hammasi" "godot/tests/output/$p.log" && ! grep -qE "SCRIPT ERROR|^ERROR: (Can|Index|Condition)" "godot/tests/output/$p.log" && printf '%s\n' "$now" | grep -F " $p" | awk -v p="$p" '$2 == p'; done > "$marks.yangi"
awk 'NR == FNR {q[$2] = 1; print; next} !($2 in q)' "$marks.yangi" "$marks" > "$marks.2"; [ -s "$marks.yangi" ] && mv "$marks.2" "$marks"; rm -f "$marks.yangi" "$marks.2"
for p in "$@"; do grep -q "NATIJA: hammasi" "godot/tests/output/$p.log" || { grep -v " $p\$" "$marks" > "$marks.2"; mv "$marks.2" "$marks"; }; done
exit $r
