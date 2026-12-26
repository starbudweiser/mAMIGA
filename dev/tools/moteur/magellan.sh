#!/bin/bash
# Assemble Resources/magellan.zip, le bureau Directory Opus Magellan livré avec mAMIGA. Usage : magellan.sh <archive DOpus5_os3.lha extraite> <dossier de travail neuf>
set -euo pipefail
X="$1"; D="$2"; R="$(cd "$(dirname "$0")/../../.." && pwd)/Resources"; mkdir -p "$D"
rsync -a --exclude .DS_Store "$X/DOpus5" "$D/"
# Remplace Wanderer : le script de démarrage d'AROS lance WANDERER:Wanderer, et LoadDB est le lanceur de Magellan prévu pour cela.
mkdir -p "$D/DOpus5/Bureau"; cp "$D/DOpus5/C/LoadDB" "$D/DOpus5/Bureau/Wanderer"
curl -fsS -m 30 https://raw.githubusercontent.com/BlitterStudio/dopus5/master/COPYING -o "$D/DOpus5/COPYING" || curl -fsS -m 30 https://raw.githubusercontent.com/BlitterStudio/dopus5/master/LICENSE -o "$D/DOpus5/COPYING"
chmod -R u+w "$D"; cd "$D"; zip -q -r -9 -X "$D.zip" .; mv "$D.zip" "$R/magellan.zip"; ls -la "$R/magellan.zip"
