#!/bin/bash
# Assemble Resources/aros-systeme.zip, le système AROS réduit livré avec mAMIGA. Usage : systeme_aros.sh <aros extrait> <LICENSE> <dossier de travail neuf>
set -euo pipefail
S="$1"; L="$2"; D="$3"; R="$(cd "$(dirname "$0")/../../.." && pwd)/Resources"; mkdir -p "$D"
# Sans pilotes PC, ni USB, ni outils de développement. disk.info et .backdrop désignent l'installateur du CD.
rsync -a --exclude 'Developer*' --exclude 'Emergency-Boot*' --exclude 'README*' --exclude '.DS_Store' --exclude '.backdrop' --exclude '/disk.info' --exclude 'Fonts/TrueType' \
  --exclude 'Locale/Help' --exclude 'Prefs/Presets/Backgrounds' --exclude 'Prefs/Presets/Icons' --exclude 'Devs/Firmware' --exclude 'mesa3dgl*' --exclude 'zink.hidd' --exclude 'softpipe.hidd' --exclude 'pci.ids' \
  --exclude 'Storage*' --exclude 'Classes/USB' --exclude 'Classes/Bluetooth' --exclude 'InstallAROS*' --exclude 'boot' "$S/" "$D/"
chmod -R u+w "$D"; cp "$L" "$D/LICENSE"
# Le bureau dépasse la pile par défaut du script de démarrage et plante sans cette ligne.
printf 'Stack 400000\n' > "$D/S/User-Startup"
cd "$D"; zip -q -r -9 -X "$D.zip" .; mv "$D.zip" "$R/aros-systeme.zip"; du -sh "$D"; ls -la "$R/aros-systeme.zip"
