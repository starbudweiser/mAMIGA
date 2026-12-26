#!/bin/bash
# Compile le moteur PowerPC : QEMU réduit à qemu-system-ppc, lié à glib, pixman et libslirp en statique, puis mamiga-ppc.
# Sorties : dev/work/build/{mamiga-qemu,mamiga-ppc,ppc/}. Demande meson, ninja et python3. Sources gardées dans dev/work/references/qemu.
set -euo pipefail
cd "$(dirname "$0")/.."; R="$PWD"; S="$R/dev/work/references/qemu"; O="${MAMIGA_OBJ_PPC:-/tmp/mamiga-qemu-11}"; B="$R/dev/work/build"
export MACOSX_DEPLOYMENT_TARGET=14.0 CFLAGS="-mmacosx-version-min=14.0" LDFLAGS="-mmacosx-version-min=14.0" PKG_CONFIG_LIBDIR="$O/pfx/lib/pkgconfig" PKG_CONFIG_PATH=
QEMU=qemu-11.1.0; mkdir -p "$S" "$O" "$B/ppc/keymaps"
prendre() { [ -f "$S/$1" ] || curl -fsSL "$2" -o "$S/$1"; echo "$3  $S/$1" | shasum -a 256 -c - >/dev/null || { echo "Empreinte inattendue : $1" >&2; exit 1; }; }
prendre $QEMU.tar.xz https://download.qemu.org/$QEMU.tar.xz 6ee1d1a61f68212476b27108c26da5f449dc09b626d42f8279ba0dc2e08fa858
prendre glib-2.86.5.tar.xz https://download.gnome.org/sources/glib/2.86/glib-2.86.5.tar.xz ce85a947bb8b3c0204dbeff79aec39bcb46371c6fafb64ba5b8726c71e038d5f
prendre pixman-0.46.4.tar.xz https://www.cairographics.org/releases/pixman-0.46.4.tar.xz a098c33924754ad43f981b740f6d576c70f9ed1006e12221b1845431ebce1239
prendre libslirp-4.9.1.tar.gz https://gitlab.freedesktop.org/slirp/libslirp/-/archive/v4.9.1/libslirp-v4.9.1.tar.gz 3970542143b7c11e6a09a4d2b50f30a133473c41f15ed0bdcc3b7a1c450d9a5c
if [ ! -x "$O/$QEMU/build/qemu-system-ppc-unsigned" ]; then
  J="$O/journal.txt"; : > "$J"; trap 'tail -20 "$J" >&2' ERR
  for f in "$S"/*.tar.*; do tar -xf "$f" -C "$O"; done
  lib() { ( cd "$O/$1"; shift; [ -d b ] || meson setup b --prefix="$O/pfx" --libdir=lib --default-library=static --buildtype=release "$@"; nice ninja -C b install ) >> "$J" 2>&1; }
  lib glib-2.86.5 --wrap-mode=forcefallback -Dtests=false -Dintrospection=disabled -Dnls=disabled -Dman-pages=disabled -Dsysprof=disabled -Ddtrace=disabled -Dglib_debug=disabled
  lib pixman-0.46.4 -Dtests=disabled -Ddemos=disabled -Dgtk=disabled -Dlibpng=disabled -Dopenmp=disabled
  lib libslirp-v4.9.1
  ( cd "$O/$QEMU"; ./configure --target-list=ppc-softmmu --without-default-features --enable-system --enable-tcg --enable-pixman --enable-vnc --enable-slirp --enable-coreaudio --audio-drv-list=coreaudio --enable-fdt=internal --disable-docs --disable-tools --disable-werror --extra-cflags="$CFLAGS" --extra-ldflags="$LDFLAGS"
    nice ninja -C build qemu-system-ppc-unsigned ) >> "$J" 2>&1
  trap - ERR
fi
# Correctifs de mAMIGA, reposés sur les fichiers d'origine dès que le correctif change.
if ! cmp -s moteur/qemu-mamiga.patch "$O/$QEMU/mamiga.patch"; then
  tar -xf "$S/$QEMU.tar.xz" -C "$O" $(sed -n "s#^+++ b/#$QEMU/#p" moteur/qemu-mamiga.patch); patch -s -p1 -d "$O/$QEMU" < moteur/qemu-mamiga.patch; cp moteur/qemu-mamiga.patch "$O/$QEMU/mamiga.patch"
fi
nice ninja -C "$O/$QEMU/build" qemu-system-ppc-unsigned > "$O/ninja.txt" 2>&1 || { tail -20 "$O/ninja.txt" >&2; exit 1; }
if otool -L "$O/$QEMU/build/qemu-system-ppc-unsigned" | grep -q -E "homebrew|/usr/local|$O/pfx"; then echo "QEMU dépend d'une bibliothèque externe" >&2; exit 1; fi
cp "$O/$QEMU/build/qemu-system-ppc-unsigned" "$B/mamiga-qemu"; strip -x "$B/mamiga-qemu" 2>/dev/null; codesign --force --sign - --entitlements assets/moteur.entitlements "$B/mamiga-qemu" 2>/dev/null
cp "$O/$QEMU"/pc-bios/{u-boot-sam460.bin,vof.bin,vof-nvram.bin,vgabios-ati.bin} "$B/ppc/"; cp "$O/$QEMU/pc-bios/keymaps/en-us" "$B/ppc/keymaps/"
clang -std=gnu11 -O2 -Wall -Wextra -Wno-missing-field-initializers -mmacosx-version-min=14.0 -ISources/Partage/include moteur/ppc.c -o "$B/mamiga-ppc"
ls -la "$B/mamiga-qemu" "$B/mamiga-ppc"
