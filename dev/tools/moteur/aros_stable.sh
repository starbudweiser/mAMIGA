#!/bin/bash
# Récupère un instantané AROS 68k, en tire un système réduit et essaie son bureau. Usage : aros_stable.sh <date>
cd "$(dirname "$0")/../../work/essais"; d=$1; t=aros_$d; mkdir -p $t/sys; T="../../tools/moteur"
[ -s $t/a.zip ] || curl -fsSL -m 500 -o $t/a.zip "https://sourceforge.net/projects/aros/files/snapshots/$d/Binaries/AROS-$d-amiga-m68k-boot-iso.zip/download" || { echo "absent"; exit 1; }
unzip -q -o $t/a.zip -d $t; I=$(find $t -name '*.iso' | head -1); bsdtar -xf "$I" -C $t/sys --exclude 'Developer*' --exclude 'Emergency-Boot*' --exclude 'Extras*'
for f in aros-rom.bin aros-ext.bin; do bsdtar -xOf "$I" boot/amiga/$f > $t/$f; done; ls -la $t/*.bin; du -sh $t/sys
