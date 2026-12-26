#!/bin/bash
# Publie une version : tests, compilation, notarisation, puis release GitHub. À ne lancer qu'avec l'accord de Stéphan.
# Usage : ./release.sh <version x.y.z> [fichier de notes]
set -euo pipefail
cd "$(dirname "$0")"; VERSION="${1:?Usage : release.sh <version> [notes]}"; TAG="v$VERSION"; DIST="$PWD/dist"
[ -z "$(git status --porcelain)" ] || { echo "Modifications non commitées." >&2; exit 1; }
! git rev-parse "$TAG" >/dev/null 2>&1 || { echo "La version $TAG existe déjà." >&2; exit 1; }
swift test --scratch-path /tmp/mamiga-build
VERSION="$VERSION" INSTALL_DIR="$DIST/app" ./build_app.sh
DIST="$DIST" "/Volumes/OWC 6To/TAF/DEV/_TOOLS/notarize_app.sh" "$DIST/app/mAMIGA.app"
git tag "$TAG" && git push -q origin main "$TAG"
if [ -n "${2:-}" ]; then NOTES=(--notes-file "$2"); else NOTES=(--notes "mAMIGA $VERSION"); fi
gh release create "$TAG" "$DIST/mAMIGA.zip" --title "mAMIGA $VERSION" "${NOTES[@]}"
