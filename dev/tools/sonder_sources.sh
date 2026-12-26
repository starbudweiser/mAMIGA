#!/bin/bash
# Vérifie que les catalogues publics répondent. Usage : sonder_sources.sh <dossier de sortie>
cd "$1" || exit 1
get(){ curl -sSL -m 40 -A "Mozilla/5.0 (Macintosh) catalogue-test" -o "$1" -w "$1 %{http_code} %{size_download}o %{time_total}s %{content_type}\n" "$2" 2>&1; }
get aminet_index.gz "https://aminet.net/aminet/INDEX.gz" &
get demozoo_prods.json "https://demozoo.org/api/v1/productions/?platform=5&format=json" &
get demozoo_platforms.json "https://demozoo.org/api/v1/platforms/?format=json" &
get pouet.html "https://data.pouet.net/" &
get pouet_api.json "https://api.pouet.net/v1/prod/?id=1477" &
get ia_amiga.json "https://archive.org/advancedsearch.php?q=collection%3Asoftwarelibrary_amiga&fl%5B%5D=identifier&fl%5B%5D=title&fl%5B%5D=licenseurl&rows=5&output=json" &
get whdload_games.html "http://www.whdload.de/games/index.html" &
get whdload_demos.html "http://www.whdload.de/demos/index.html" &
get aros.html "https://aros.sourceforge.io/download.html" &
get aros_archives.html "https://www.arosarchives.org/" &
get aros_nightly.rss "https://sourceforge.net/projects/aros/rss?path=/nightly2&limit=20" &
get os4depot.html "https://os4depot.net/" &
get apollo.json "https://api.github.com/repos/ApolloTeam/ApolloOS/releases?per_page=2" &
get itch.html "https://itch.io/games/free/tag-amiga" &
get modarchive.html "https://modarchive.org/" &
get sceneorg.html "https://files.scene.org/browse/demos/platforms/amiga/" &
get openretro.html "https://openretro.org/amiga" &
wait
