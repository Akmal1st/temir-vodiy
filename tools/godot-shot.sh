#!/bin/sh
# Oynali sinov: mustaqil qismlar parallel. Bitta qism: sh tools/godot-shot.sh jang. Loglar va rasmlar: godot/tests/output/
cd "$(dirname "$0")/.." || exit 1
mkdir -p godot/tests/output
# import faqat fayllar o'zgarganda (godot-test.sh bilan umumiy belgi)
stamp=godot/.godot/sinov_import
if [ ! -f "$stamp" ] || [ -n "$(find godot -newer "$stamp" -type f -not -path 'godot/.godot/*' -not -path 'godot/tests/output/*' -print -quit)" ]; then
	: > "$stamp.yangi"
	godot --headless --path godot --import 2>&1 | grep ERROR || mv "$stamp.yangi" "$stamp"
fi
[ $# -eq 0 ] && set -- jang menyu yordam vaqt ranglar
printf '%s\n' "$@" | xargs -P 3 -I{} sh -c 'timeout 150 godot --audio-driver Dummy --resolution 1280x680 --path godot res://tests/shot.tscn -- "{}" > "godot/tests/output/shot_{}.log" 2>&1 && ! grep -q "SCRIPT ERROR" "godot/tests/output/shot_{}.log" && echo "{}: OTDI" || { echo "{}: XATO"; exit 1; }'
r=$?
for p in "$@"; do grep -hE "XATO|FPS|SCRIPT ERROR" -A1 "godot/tests/output/shot_$p.log" | grep -vE "OK  |^--"; done
exit $r
