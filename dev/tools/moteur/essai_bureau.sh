#!/bin/bash
# Démarre le bureau AROS d'un dossier système avec plusieurs réglages. Usage : essai_bureau.sh <dossier>… ; image bureau.png
cd "$(dirname "$0")/../../.."; P="$PWD"; W="$P/dev/work/essais/lancer"; B="$P/dev/work/build"; M="${MOTEUR:-$B/mamiga-moteur}"; k=0; I=(); N=()
for d in "$@"; do n=bu$k; mkdir -p "$W/s/$n"; "$B/piloter" "$M" "$W/sys" "$W/s/$n" "$W/$n" "a18000 i m300,200 a14000 i" amiberry_model=A1200 amiberry_audio_rate=48000 -- -s "filesystem2=rw,DH0:System:$d,0" -s cpu_model=68040 -s fpu_model=68040 -s cpu_speed=max -s cachesize=16384 -s mbresmem_size=64 > "$W/$n.log" 2>&1 & N+=($n); k=$((k+1)); done; wait
cd "$W"; for n in "${N[@]}"; do grep images $n.log; for i in 0 1; do ffmpeg -v error -y -i $n$i.ppm -vf scale=640:480 $n$i.png; I+=(-i $n$i.png); done; done
ffmpeg -v error -y "${I[@]}" -filter_complex "$(for ((i=0;i<2*k;i++)); do printf "[$i]"; done)hstack=$((2*k))" bureau.png
