#!/bin/sh
# Bir nechta kadrni tez ko'rish: sh tools/blender/sinov.sh rasm.jpg sahna:kadr ... (ikkitasi yonma-yon chiziladi)
cd "$(dirname "$0")/../.."; out=$1; shift; mkdir -p dist/intro/sinov
printf '%s\n' "$@" | xargs -P 2 -I{} sh -c 's={}; n=${s%%:*}; f=${s##*:}; QAYTA=1 NAMUNA=${NAMUNA:-8} blender -b --factory-startup -P tools/blender/rolik.py -- $n $f $((f+1)) 1 ${ENI:-960} dist/intro/sinov "$PWD/dist/intro/model" 2>&1 | grep -E "KADR|Error|File"'
l=; for s in "$@"; do l="$l dist/intro/sinov/$(printf '%s_%04d.jpg' "${s%%:*}" "${s##*:}")"; done
magick montage $l -tile 2x -geometry +4+4 "$out"
