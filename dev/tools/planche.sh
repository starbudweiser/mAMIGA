#!/bin/bash
# planche.sh <sortie> <colonnes> <largeur> image… : assemble des captures
O="$1"; C="$2"; W="$3"; shift 3; i=0; D=$(mktemp -d); for f in "$@"; do ffmpeg -v fatal -y -i "$f" -vf "scale=$W:$((W*3/4)):force_original_aspect_ratio=decrease,pad=$W:$((W*3/4)):(ow-iw)/2:0,format=rgb24" "$D/$(printf %03d $i).png" || continue; i=$((i+1)); done
ffmpeg -v error -y -i "$D/%03d.png" -frames:v 1 -vf "tile=${C}x$(((i+C-1)/C)):padding=6" "$O"
