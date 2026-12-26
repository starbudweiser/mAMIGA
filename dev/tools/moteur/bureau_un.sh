#!/bin/bash
# Bureau d'un système AROS avec ses propres ROM. Usage : bureau_un.sh <nom> <dossier rom> <dossier systeme> <scénario> [arguments…]
cd "$(dirname "$0")/../../.."; P="$PWD"; W="$P/dev/work/essais/lancer"; B="$P/dev/work/build"; n=$1 r=$2 d=$3 sc=$4; shift 4; mkdir -p "$W/s/$n"
"$B/piloter" "$B/mamiga-moteur" "$r" "$W/s/$n" "$W/$n" "$sc" amiberry_model=A1200 amiberry_audio_rate=48000 -- -s "filesystem2=rw,DH0:System:$d,0" "$@" > "$W/$n.log" 2>&1; cat "$W/$n.log"; for f in "$W/$n"[0-9].ppm; do ffmpeg -v error -y -i "$f" -vf scale=640:480 "${f%.ppm}.png"; done
