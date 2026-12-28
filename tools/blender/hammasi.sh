#!/bin/sh
# Hamma sahnani chizadi: sh tools/blender/hammasi.sh papka eni namuna qadam. Ikki jarayon yonma-yon; bori qayta chizilmaydi
cd "$(dirname "$0")/../.."; out=$1; eni=$2; export NAMUNA=$3; q=${4:-1}; mkdir -p "$out"
part() { for s in "$@"; do nice -n 5 blender -b --factory-startup -P tools/blender/rolik.py -- "${s%%:*}" 0 "${s##*:}" "$q" "$eni" "$out" "$PWD/dist/intro/model" 2>&1 | grep -E "KADR|Error|File" >> "$out/jurnal_${s%%:*}.txt"; done; }
part vodiy:156 legion:156 jang:144 orbital:120 & part baza:144 shimol:144 relsli:96 nom:228 & wait
