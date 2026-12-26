#!/bin/bash
# Publie une version : tests, compilation, notarisation, puis release GitHub avec le code du moteur. À ne lancer qu'avec l'accord de l'auteur.
# Usage : ./release.sh <version x.y.z>     Notes : _TOOLS/changelogs/mAMIGA_<version>.txt (EN, FR, ES, IT).
# Le tag est créé par GitHub avec la release : un échec en route ne laisse rien derrière lui.
set -euo pipefail
cd "$(dirname "$0")"; VERSION="${1:?Usage : release.sh <version>}"; TAG="v$VERSION"; DEPOT=starbudweiser/mAMIGA
T="/Volumes/OWC 6To/TAF/DEV/_TOOLS"; DIST="$PWD/dist/$VERSION"; REF=dev/work/references/amiberry
gh auth status >/dev/null 2>&1 || { echo "gh n'est pas connecté." >&2; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "Modifications non commitées." >&2; exit 1; }
[ "$(git rev-parse HEAD)" = "$(git ls-remote origin refs/heads/main | cut -f1)" ] || { echo "main n'est pas poussé." >&2; exit 1; }
[ -z "$(git ls-remote --tags origin "refs/tags/$TAG")" ] || { echo "La version $TAG existe déjà." >&2; exit 1; }
mkdir -p "$DIST"; python3 "$T/release_notes.py" mAMIGA "$VERSION" -o "$DIST/notes.md" >/dev/null
swift test --scratch-path /tmp/mamiga-build
moteur/compiler.sh
moteur/compiler-ppc.sh
VERSION="$VERSION" INSTALL_DIR="$DIST/app" ./build_app.sh
# L'appli est déjà signée, chaque exécutable avec ses seuls droits : la notarisation ne la re-signe pas.
NOTARIZE_ONLY=1 DIST="$DIST" "$T/notarize_app.sh" "$DIST/app/mAMIGA.app"
# GPL v3 : le code exact du moteur accompagne le binaire.
S="$(mktemp -d)/amiberry"; mkdir -p "$S"; git -C "$REF" archive HEAD | tar -x -C "$S"
for m in $(git -C "$REF" submodule --quiet foreach 'echo $sm_path'); do mkdir -p "$S/$m"; git -C "$REF/$m" archive HEAD | tar -x -C "$S/$m"; done
tar -czf "$DIST/mAMIGA-$VERSION-moteur-source.tar.gz" -C "$(dirname "$S")" amiberry
# Même chose pour QEMU, son correctif et ses trois bibliothèques, liées en statique.
tar -cf "$DIST/mAMIGA-$VERSION-ppc-source.tar" -C dev/work/references qemu -C "$PWD/moteur" qemu-mamiga.patch compiler-ppc.sh
(cd "$DIST" && shasum -a 256 mAMIGA.zip > mAMIGA.zip.sha256)
python3 "$T/release_notes.py" mAMIGA "$VERSION" --sha "$DIST/mAMIGA.zip.sha256" -o "$DIST/notes.md" >/dev/null
gh release create "$TAG" "$DIST/mAMIGA.zip" "$DIST/mAMIGA.zip.sha256" "$DIST/mAMIGA-$VERSION-moteur-source.tar.gz" "$DIST/mAMIGA-$VERSION-ppc-source.tar" -R "$DEPOT" --target main --title "mAMIGA $VERSION" --notes-file "$DIST/notes.md"
