#!/bin/bash
# Pilote l'édition de développement en silence. Usage : essai.sh <nom> <fichier d'ordres (champs séparés par |)> [délai s]
set -uo pipefail; P="$(cd "$(dirname "$0")/../.." && pwd)"; W="$P/dev/work/stress"; N="$1"; D="${3:-55}"
O="$W/$N.ordres"; : > "$O"; tr '|' '\t' < "$2" > "$O"; : > "$O.sortie"
MAMIGA_ESSAI="$O" "${APPLI:-$P/dev/work/build/mAMIGA Dev.app}/Contents/MacOS/mAMIGA" --silent > "$W/$N.journal" 2>&1 & A=$!
T=$(grep -c . "$O"); for ((i=0;i<D*5;i++)); do kill -0 $A 2>/dev/null || break; [ "$(grep -c . "$O.sortie")" -ge "$T" ] && break; sleep 0.2; done
paste -d '→' "$O" "$O.sortie" | tr '\t' '|'; echo "processus : $(ps -o rss=,%cpu= -p $A 2>/dev/null || echo terminé)"; kill $A 2>/dev/null; grep -v "^$" "$W/$N.journal" | head -${LIGNES:-12}
