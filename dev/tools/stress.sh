#!/bin/bash
# Stress test de la configuration automatique : essaie des titres d'un vrai dossier et relève chaque verdict, avec une capture.
# Usage : stress.sh <nom> <dossier Amiga> <liste d'identifiants, un par ligne, ou « * » pour tout le dossier> [délai s] [essais en parallèle]
set -uo pipefail; P="$(cd "$(dirname "$0")/../.." && pwd)"; W="$P/dev/work/stress/$1"; mkdir -p "$W/captures"
printf 'auto|0\ndossier|%s\nauto|0\nessayerListe|%s\nfin\n' "$2" "$3" > "$W/ordres.txt"
export MAMIGA_FILS="${5:-8}" MAMIGA_PLANCHE="$W/captures" MAMIGA_RELEVE="$W/releve.tsv"
"$P/dev/tools/essai.sh" "stress-$1" "$W/ordres.txt" "${4:-110}" | tr -d '\000' | cut -c1-160 | tail -4
[ -f "$W/releve.tsv" ] && cut -f2,3 "$W/releve.tsv" | sort | uniq -c | sort -rn
