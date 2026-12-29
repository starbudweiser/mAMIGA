# mAMIGA

## About

mAMIGA runs Amiga software on a Mac and finds it for you. One app holds the emulator, a catalogue of about 144,000 entries (Aminet, WHDLoad, Demozoo and itch.io) and a library that sorts itself from a single folder. AROS, a free system compatible with many Amiga programs, is included, so games and demos can start without an original Kickstart.

- Authors: Starbudweiser & Claude (Anthropic). GPL v3, © 2026 Starbudweiser.
- Emulation core: [Amiberry](https://github.com/BlitterStudio/amiberry) 8.6 and WinUAE. Bundled system: [AROS](https://aros.sourceforge.io/), AROS Public License.
- Requires an Apple silicon Mac with macOS 14 or later. Provided as is, without warranty.

![mAMIGA catalogue, dark theme](docs/img/catalogue-en.png)

## Download

[Latest release](https://github.com/starbudweiser/mAMIGA/releases/latest): unzip `mAMIGA.zip` and move the app to your Applications folder. It is notarised by Apple and updates itself.

## Fonctionnalités

- Catalogue : recherche dans environ 144 000 fiches, collections, pack de départ gratuit, navigateur intégré qui range ce qu'il télécharge.
- Bibliothèque : un seul dossier, choisi dans les réglages. mAMIGA y reconnaît disquettes, disques durs, CD, ROM, modules et images, même dans des archives ZIP, LHA, 7z, RAR ou GZ imbriquées.
- Configuration automatique : mAMIGA démarre chaque titre en arrière-plan, lit l'écran, corrige le réglage si besoin et garde celui qui marche. Un rapport résume le résultat.
- Réparation en cours de partie : la disquette réclamée est changée toute seule, et un titre qui plante au démarrage est relancé avec un autre réglage.
- Premier lancement guidé : tu choisis ton dossier, mAMIGA l'analyse et te propose des titres qui démarrent.
- Noms de fichiers convertis en titres lisibles, avec éditeur, année et type. Trois affichages, cinq tris et un filtre par type.
- Astuces : codes, conseils et solutions pour 1 288 jeux, en anglais et en français, avec recherche et panneau d'aide pendant la partie.
- Machine PowerPC (Sam460) : AROS PowerPC, téléchargé au premier démarrage. Elle est prévue aussi pour AmigaOS 4.1, édition Sam460, pas encore essayée.
- Machines : Amiga 500, 600, 1200, 4000, CDTV et CD32, plus les tiennes. Chaque titre choisit la sienne, tu peux la changer.
- Tes Workbench 3.0 et 3.1 en 256 couleurs et en grande définition, installés dans une copie.
- Bureau AROS avec Directory Opus 5 Magellan, Magellan façon BeOS ou Scalos, jusqu'à 2560 × 1440 ou à la taille de ton écran. Cartes graphiques Picasso II et CyberVision 64, cartes accélératrices jusqu'au 68060. Avec la Picasso II, AROS inverse le rouge et le bleu dans les bordures de fenêtres.
- Partie : pause, sauvegarde, rembobinage de 10 secondes, vitesse, changement de disquette, capture, plein écran, rendu net, lissé ou « écran 1084 ».
- Manettes de jeu, clavier et souris. Lecteur de modules ProTracker et d'images IFF.
- Français, anglais, espagnol et italien ; thème sombre ou sable ; police très lisible et tailles réglables.

## Limites connues

- AROS ne remplace pas tout : une partie des jeux exige un Kickstart d'origine. L'appli mène aux vendeurs (Cloanto, Hyperion) et accepte la ROM de ton propre Amiga.
- Les jeux commerciaux ne sont pas fournis. WHDLoad les installe depuis tes disquettes.
- Le bureau avec carte graphique ne se sauvegarde pas et ne se rembobine pas : il écrit sur son disque.
- Les archives LZX ne sont pas prises en charge.

## Compiler

```bash
./build_app.sh
```

Le premier passage télécharge Amiberry (révision figée) et compile le moteur. `DEV=1 ./build_app.sh` fabrique l'édition de développement dans `dev/work/build`.

Il faut Xcode (ou ses outils en ligne de commande), Python 3 et une connexion Internet. Sans certificat Developer ID, l'appli reçoit une signature locale.

## Licences

mAMIGA est sous licence [GPL v3](LICENSE). [THIRD_PARTY.md](THIRD_PARTY.md) indique l'origine, la licence et le code source d'Amiberry, d'AROS et des autres composants. Chaque version publiée contient aussi le code source exact du moteur.

## Documentation

- [Guide d'utilisation](docs/GUIDE_UTILISATEUR.md) et [User guide](docs/USER_GUIDE_EN.md)
- [Présentation PDF](docs/mAMIGA-presentation-FR-EN.pdf) et [guide PDF](docs/mAMIGA-guide-FR-EN.pdf)
- [Architecture](dev/docs/ARCHITECTURE.md)

## Support / Soutenir

This app is free. If it is useful to you, you can support the project (optional, no reward expected): [GitHub Sponsors](https://github.com/sponsors/starbudweiser).

Cette appli est gratuite. Si elle t'est utile, tu peux soutenir le projet (facultatif, sans contrepartie) : [GitHub Sponsors](https://github.com/sponsors/starbudweiser).
