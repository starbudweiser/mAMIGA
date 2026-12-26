#!/bin/bash
# Compile le moteur : Amiberry (révision figée) en bibliothèque statique, puis mamiga-moteur.
# Sortie : dev/work/build/mamiga-moteur. Les sources d'Amiberry vont dans dev/work/references/amiberry.
set -euo pipefail
cd "$(dirname "$0")/.."
REV=8f525d5; REF=dev/work/references/amiberry; OBJ="${MAMIGA_OBJ:-/tmp/mamiga-moteur-86}"; export MACOSX_DEPLOYMENT_TARGET=14.0; SORTIE=dev/work/build/mamiga-moteur
if [ ! -d "$REF" ]; then
  git clone -q https://github.com/BlitterStudio/amiberry "$REF"; git -C "$REF" checkout -q "$REV"; git -C "$REF" submodule update -q --init
fi
[[ "$(git -C "$REF" rev-parse HEAD)" == $REV* ]] || { echo "Amiberry n'est pas à la révision $REV" >&2; exit 1; }
mkdir -p dev/work/build "$OBJ"
nice make -s -C "$REF/libretro" platform=osx STATIC_LINKING=1 USE_86BOX=1 OBJDIR="$OBJ" TARGET="$OBJ/libamiberry.a" -j8 > "$OBJ/journal.txt" 2>&1 || { tail -20 "$OBJ/journal.txt" >&2; exit 1; }
clang -std=c11 -O2 -Wall -Wextra -Wno-unused-parameter -mmacosx-version-min=14.0 -ISources/Partage/include -I"$REF/libretro/libretro-common/include" -c moteur/moteur.c -o "$OBJ/moteur.o"
clang++ -std=c++17 -O2 -Wall -mmacosx-version-min=14.0 -c moteur/volumes.cpp -o "$OBJ/volumes.o"
# modes.cpp partage une structure avec le cœur : mêmes en-têtes et mêmes options que lui.
clang++ -std=gnu++17 -O2 -w -mmacosx-version-min=14.0 -I"$REF/src" -I"$REF/src/include" -I"$REF/src/osdep/libretro" -I"$REF/src/osdep" -I"$REF/src/threaddep" -I"$REF/libretro" -I"$REF/libretro/libretro-common/include" -I"$REF/libretro/deps" \
  -DAMIBERRY -DLIBRETRO -DWITH_PPC -DWITH_QEMU_CPU -DCPU_AARCH64 -DUSE_86BOX -DUSE_DYNAREC -D_FILE_OFFSET_BITS=64 -c moteur/modes.cpp -o "$OBJ/modes.o"
clang++ -mmacosx-version-min=14.0 -o "$SORTIE" "$OBJ/moteur.o" "$OBJ/volumes.o" "$OBJ/modes.o" "$OBJ/libamiberry.a" -framework CoreFoundation -framework DiskArbitration -lcompression -lz -lpthread -Wl,-dead_strip 2>&1 | grep -v -E "was built for newer|ignoring duplicate|warning: object" || true
[ -x "$SORTIE" ] && strip -x "$SORTIE" 2>/dev/null; ls -la "$SORTIE"
