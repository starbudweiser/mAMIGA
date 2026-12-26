#!/bin/bash
# Bureau AROS d'essai. Usage : MOTEUR=… bureau2.sh <nom> <dossier systeme> <scénario> [arguments…] ; images dans dev/work/essais/bureau2
cd "$(dirname "$0")/../../.."; P="$PWD"; W="$P/dev/work/essais/bureau2"; n=$1 d=$2 sc=$3; shift 3; mkdir -p "$W/s/$n"; M="${MOTEUR:-$P/dev/work/build/mamiga-moteur}"
"$P/dev/work/build/piloter" "$M" "$W/rom" "$W/s/$n" "$W/$n" "$sc" amiberry_model=A4000 amiberry_audio_rate=48000 ${MODES:+modes=$MODES} -- -s "filesystem2=rw,DH0:System:$d,0" -s cpu_model=68040 -s fpu_model=68040 -s chipset=aga -s cpu_speed=max -s cachesize=16384 -s mbresmem_size=64 -s fastmem_size=8 "$@" > "$W/$n.log" 2>&1
for f in "$W/$n"[0-9].ppm; do [ -f "$f" ] && ffmpeg -v error -y -i "$f" "${f%.ppm}.png"; done; echo "$n : $(tail -2 "$W/$n.log" | head -1) $(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$W/${n}0.png" 2>/dev/null)"
