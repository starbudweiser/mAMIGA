#!/bin/bash
# Compile, signe et installe mAMIGA. DEV=1 : édition de développement dans dev/work/build, sans installer.
# VERSION=x.y.z pour fixer la version ; INSTALL_DIR pour changer le dossier d'installation.
# Sans les outils de signature de l'auteur, l'appli reçoit une signature locale (ad hoc), suffisante pour s'en servir sur ce Mac.
set -euo pipefail
cd "$(dirname "$0")"; R="$PWD"; T="${MAMIGA_OUTILS:-/Volumes/OWC 6To/TAF/DEV/_TOOLS}"; S="${MAMIGA_BUILD:-/tmp/mamiga-build}"
VERSION="${VERSION:-$(git describe --tags --abbrev=0 2>/dev/null | sed 's/^v//' || true)}"; VERSION="${VERSION:-1.0.0}"
NUMERO="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
[ -x dev/work/build/mamiga-moteur ] || moteur/compiler.sh
[ -x dev/work/build/mamiga-qemu ] && [ -x dev/work/build/mamiga-ppc ] || moteur/compiler-ppc.sh
python3 -I dev/tools/langues/generer.py "$R" >/dev/null
# Un échec s'arrête ici : jamais d'appli assemblée avec un ancien binaire.
J="$(mktemp)"; swift build -c release --scratch-path "$S" --product mAMIGA > "$J" 2>&1 || { grep -E "error" "$J" >&2; echo "Compilation impossible" >&2; exit 1; }
grep -E "warning: [^o]|Compl" "$J" || true
if [ -n "${DEV:-}" ]; then A="$R/dev/work/build/mAMIGA Dev.app"; ID=fr.stephan.mamiga.dev; NOM="mAMIGA Dev"
else A="${INSTALL_DIR:-$HOME/Applications/Applications Personnelles}/mAMIGA.app"; ID=fr.stephan.mamiga; NOM=mAMIGA; fi
C="$A/Contents"; mkdir -p "$C/MacOS" "$C/Helpers" "$C/Resources/Langues"
# Remplacement par renommage : une édition en cours d'exécution garde son ancien binaire.
pose() { cp "$1" "$2.neuf"; mv -f "$2.neuf" "$2"; }
pose "$S/release/mAMIGA" "$C/MacOS/mAMIGA"; strip -x "$C/MacOS/mAMIGA" 2>/dev/null || true
for f in mamiga-moteur mamiga-ppc mamiga-qemu; do pose dev/work/build/$f "$C/Helpers/$f"; done; mkdir -p "$C/Resources/ppc"; cp -R dev/work/build/ppc/ "$C/Resources/ppc/"
for f in roms.json bible.json.gz astuces.json.gz demozoo.json.gz aminet-index.gz essentiels.json aros-systeme.zip magellan.zip bureau.zip aros-rom.bin aros-ext.bin AtkinsonHyperlegibleNext.ttf OFL.txt; do cp "Resources/$f" "$C/Resources/"; done
cp Resources/Langues/*.json "$C/Resources/Langues/"; cp assets/AppIcon.icns LICENSE THIRD_PARTY.md "$C/Resources/"
# Le catalogue garde le fond coloré quand macOS affiche les icônes en sombre (l'icns seul passe au noir).
[ -f assets/compile/Assets.car ] || ./assets/make_car.sh
cp assets/compile/Assets.car "$C/Resources/"
for l in fr en es it; do mkdir -p "$C/Resources/$l.lproj"; printf 'CFBundleName = "%s";\n' "$NOM" > "$C/Resources/$l.lproj/InfoPlist.strings"; done
sed -e "s/@ID@/$ID/" -e "s/@NOM@/$NOM/" -e "s/@VERSION@/$VERSION/" -e "s/@NUMERO@/$NUMERO/" assets/Info.plist > "$C/Info.plist"; printf 'APPL????' > "$C/PkgInfo"; plutil -lint -s "$C/Info.plist"
if [ -x "$T/sign_app.sh" ]; then
  SIGN_RUNTIME=1 SIGN_ENTITLEMENTS="$R/assets/moteur.entitlements" "$T/sign_binary.sh" "$C/Helpers/mamiga-moteur" "$ID.moteur"
  SIGN_RUNTIME=1 SIGN_ENTITLEMENTS="$R/assets/moteur.entitlements" "$T/sign_binary.sh" "$C/Helpers/mamiga-qemu" "$ID.qemu"
  SIGN_RUNTIME=1 "$T/sign_binary.sh" "$C/Helpers/mamiga-ppc" "$ID.ppc"
  SIGN_RUNTIME=1 SIGN_NO_DEEP=1 "$T/sign_app.sh" "$A"
else
  xattr -cr "$A"
  codesign --force --sign - --identifier "$ID.moteur" --entitlements assets/moteur.entitlements "$C/Helpers/mamiga-moteur"
  codesign --force --sign - --identifier "$ID.qemu" --entitlements assets/moteur.entitlements "$C/Helpers/mamiga-qemu"; codesign --force --sign - --identifier "$ID.ppc" "$C/Helpers/mamiga-ppc"
  codesign --force --sign - --identifier "$ID" "$A"
fi
echo "$A ($VERSION)"
