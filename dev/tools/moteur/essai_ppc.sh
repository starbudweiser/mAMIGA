#!/bin/bash
# Essaie le moteur PowerPC. Usage : essai_ppc.sh <nom> <scénario de piloter> [arguments de QEMU…] ; images dans dev/work/essais/ppc
cd "$(dirname "$0")/../../.."; P="$PWD"; W="$P/dev/work/essais/ppc"; B="$P/dev/work/build"; n=$1 s=$2; shift 2; mkdir -p "$W/s"
"$B/piloter" "$B/mamiga-ppc" "$W/fw" "$W/s" "$W/$n" "$s" ${ECRAN:+ecran=$ECRAN} -- "$@" > "$W/$n.log" 2>&1; tail -4 "$W/$n.log"
l=(); for f in "$W/$n"[0-9].ppm; do [ -f "$f" ] && ffmpeg -v error -y -i "$f" "${f%.ppm}.png" && l+=("${f%.ppm}.png"); done; [ ${#l[@]} -gt 0 ] && "$P/dev/tools/planche.sh" "$W/$n.png" 2 700 "${l[@]}"
