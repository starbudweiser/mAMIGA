# mAMIGA : architecture

Version 1.0.0, 26/12/2026.

## Principe

L'appli est en Swift (SwiftPM, macOS 14, Apple silicon). L'émulation vient d'Amiberry 8.6, révision `8f525d5`, sans modification de son code. L'affichage, le son, les entrées, le catalogue et la bibliothèque sont propres à mAMIGA.

Le moteur est un programme à part, `Contents/Helpers/mamiga-moteur`, lancé pour chaque partie. S'il plante, l'appli reste ouverte. Lui seul reçoit le droit `allow-jit`.

Licence : Amiberry est en GPL v3, donc mAMIGA aussi. Diffuser l'appli oblige à publier son code.

## Modules

| Dossier | Rôle |
|---|---|
| `moteur/` | `moteur.c` pilote le cœur libretro ; `ppc.c` pilote QEMU et `compiler-ppc.sh` le compile ; `volumes.cpp` dit si une sauvegarde est possible ; `compiler.sh` |
| `Sources/Partage` | Mémoire partagée entre l'appli et le moteur ; lecteur de modules ProTracker |
| `Sources/Coeur` | Archives, analyse du dossier, bibliothèque, catalogue SQLite FTS5, réseau, préparation d'une partie |
| `Sources/mAMIGA` | Interface SwiftUI, Metal, Core Audio, manettes, navigateur WebKit |
| `dev/tools/langues` | `textes.txt` produit les quatre fichiers de langue |
| `dev/tools/essai.sh` | Pilote l'édition de développement sans fenêtre au premier plan |

## Sources du catalogue

| Source | Accès | Fiches |
|---|---|---|
| Aminet | `INDEX.gz`, chaque jour ; miroir `ftp.fau.de` en secours | 86 212 |
| WHDLoad | Listes des jeux et des démos | 3 744 |
| Demozoo | Export public réduit à l'Amiga, livré avec l'appli (`dev/tools/ressources/demozoo.py`) | 54 605 |
| itch.io | Flux des jeux gratuits étiquetés Amiga | 144 |

## Droits

- Kickstart et Workbench restent sous copyright. mAMIGA fournit AROS, reconnaît les ROM de l'utilisateur et renvoie vers les vendeurs.
- Les installeurs WHDLoad sont proposés, pas les jeux commerciaux qu'ils installent : il faut ses propres disquettes ou images.
- La collection Amiga d'Internet Archive (13 241 entrées) mêle domaine public et copies piratées. Elle n'est pas intégrée.
- Des adaptations de jeux commerciaux figurent dans le flux d'itch.io : tri manuel avant publication.
- Les disques durs préinstallés tout faits contiennent en général des fichiers AmigaOS. mAMIGA fabrique le sien à partir d'AROS et de programmes redistribuables.

## Dossier unique

- Proposé : `~/Amiga`. Aucun chemin n'est écrit dans le code ; un signet suit le dossier s'il est déplacé.
- Un téléchargement arrive sous un nom provisoire, est contrôlé, puis renommé dans le sous-dossier de son genre.
- Le contenu décide du type, pas l'extension. ZIP, LHA, 7z, RAR et GZ sont ouverts jusqu'à 4 niveaux. LZX n'est pas pris en charge.
- `bsdtar` refuse des LHA dont l'octet d'attribut n'est pas 0x20 : `Archives.redresse` corrige l'en-tête dans une copie (57 archives lues sur 57, contre 52).
- Limites : 4 Go et 60 000 fichiers par archive, liens symboliques retirés, chemins sortants refusés.
- Une disquette est copiée avant usage, l'original reste intact.

## Lancer un titre

- Une archive démarre depuis trois volumes : `AMORCE` (script), `AROS` (lecture seule) et `TITRE` (copie du contenu).
- Le programme est choisi d'après son icône, son nom et sa taille. L'utilisateur peut en désigner un autre.
- Une machine lancée seule suit `Machine.departChoisi` : bureau AROS d'office, Kickstart d'origine ou disque système du dossier (`Preparation.disqueSysteme`). Un Kickstart seul s'arrête à « insère une disquette », ce qui ne sert à rien par défaut, sauf sur CD32.
- Le bureau AROS a besoin d'une pile de 400 000 octets, réglée dans `S/User-Startup`.

- Sans choix de l'utilisateur, une archive démarre toujours sous AROS, même si un Kickstart est présent : son script utilise les commandes d'AROS. Avec un Kickstart imposé, `scriptOrigine` n'emploie que les commandes internes (Kickstart 2.0 ou plus).

### CD, jeux installés et disques système (1.6)

- **CD en archive** : l'analyse lit la liste et les premiers secteurs, sans déplier (`Pistes.principal`, `Archives.tete`). Le lancement déplie tout dans `Titres/<clé>/cd` et écrit une feuille `mamiga.cue` : noms corrigés, OGG convertis en WAV, feuille fabriquée si elle manque. Les six derniers CD sont gardés.
- **CDTV ou CD32** : les deux consoles portent la même signature sur le disque ; c'est donc le nom qui décide, et la configuration automatique essaie l'autre si besoin.
- **Mémoire de la CD32** : 0 Mo rapide, comme la vraie. Avec 8 Mo, Chaos Engine, Darkseed, Myth ou Kang Fu restaient noirs. `cd32x` garde les 8 Mo pour les compilations.
- **WHDLoad** : `Titre.support == "WHDLoad"`. Volume de démarrage à part, avec WHDLoad, les Kickstart sous leurs noms WHDLoad et les tables SKick. Kickstart d'origine obligatoire.
- **Workbench** : `DisqueSysteme` lit les noms TOSEC et ceux d'Amiga Forever. La disquette Workbench passe en premier, quel que soit son numéro.
- **Moteur orphelin** : le processus parent est relevé à la première ligne de `main`. Relevé après le chargement, il valait déjà 1 si l'appli s'était arrêtée entre-temps, et le moteur tournait sans fin.

## Configuration automatique

- `ConfigAuto` (Coeur) propose jusqu'à cinq réglages par titre ; `Configurateur` (appli) les essaie, quatre titres à la fois au plus, dans `Essais/`, à l'écart des parties.
- `Regard` réduit l'écran à 64 × 48 points et `Jugement` classe : image qui change, écran vide, invite AmigaDOS, erreur système, écran d'attente d'un disque (comparé à la machine sans disque).
- Un écran-titre immobile reçoit un appui sur « feu » et un clic, pour voir s'il réagit.
- Durée comptée en images Amiga, 25 secondes réelles au plus par réglage. Un échec est réessayé quand les ROM changent.
- Lot de 120 titres par analyse. `Titre.config` garde le résultat ; `Titre.machine` (choix de l'utilisateur) l'emporte.

## Noms, types et astuces

- `Noms`, `Bible`, `Identification` et `Classement` sont dans `Bible.swift`. Ordre : paquet Aminet (nom et taille), étiquettes TOSEC, Demozoo pour les démos, Wikidata puis WHDLoad pour les jeux.
- `dev/tools/ressources/bible.py` et `astuces.py` fabriquent `bible.json.gz` et `astuces.json.gz`. Un paragraphe traduit est refusé si un code, une touche ou un nombre a changé.
- Mesure sur 22 678 ZIP factices : 7 228 titres, analyse en moins de 10 secondes, 126 Mo de mémoire.

## Pièges connus

- Un état pris avant le montage des volumes fait planter le cœur à la reprise. `volumes_montes()` l'interdit.
- Avec une carte graphique (bureau), le cœur ne sait pas reprendre l'affichage : ni sauvegarde ni rembobinage.
- `URLSession` se crée dans `init`. Une création paresseuse en donnait deux et mélangeait les fichiers.
- Le CD d'AROS 68k reste sur un écran gris ; l'appli ouvre à la place le système livré.
- Le pack de départ ne contient que des titres vus en marche sous AROS. Écartés : Scorched Tanks (plante), Cognition (écran gris), Magia (son sans image).
- Sous AROS, une archive tourne au moins sur un 68030 : avec un 68020, des programmes se figeaient au hasard (3 démarrages sur 12, contre 17 sur 17).
- Le bureau AROS a sa propre copie du système (`AROS/Systeme`), les titres une copie intacte (`AROS/Titres`).

- `skipDescendants` sur un simple fichier (`.DS_Store`) saute la fin du dossier parent : 75 éléments sur 100 étaient ignorés dans la 1.0.0.
- Un « ! » dans un nom est codé U+F021 dans les identifiants, où « ! » sépare l'archive de son contenu.
- Le moteur préfère tout Kickstart trouvé dans son dossier : AROS a donc le sien (`ROM-AROS`).
- Cartes graphiques : le moteur est compilé avec `USE_86BOX=1`. Une carte Zorro II demande `fastmem_size=0` sous AROS, sinon l'écran reste noir.
- Le pilote AROS `Devs/Monitors/P96` charge la carte dont il porte le nom ; `Bureau.swift` en garde une seule copie, à ce nom.
- Remplissages AROS sur Picasso II, II+, Piccolo et Retina : rouge et bleu inversés ; 1024 x 768 brouillé sur II+ et Piccolo. CyberVision 64/3D : écran bleu. Picasso IV : exige sa ROM. Ces cartes ne sont pas proposées, sauf la Picasso II en 800 x 600.
- Scalos 41.8-rc1 (AmigaOS 3) tourne sous AROS 68k si ses datatypes sont dans `Scalos:IconDatatypes/Datatypes` ; ailleurs, il s'arrête sur « Couldn't open iconobject.library V39 ». Lancé par `Run`, puis `EndCLI`, il remplace Wanderer.
- AmigaOS 4.1 : QEMU émule `pegasos2`, `sam460ex` et `amigaone`, pas la Sam440ep. Hyperion vend en téléchargement les éditions Pegasos 2 et AmigaOne 500/Sam460.
- PowerPC : `mamiga-ppc` lance `mamiga-qemu` (`-M sam460ex`) et parle le même protocole de mémoire partagée que `mamiga-moteur`. Image, clavier et souris par VNC, pause et redémarrage par QMP, sur deux prises locales supprimées dès la connexion. Un processus gardien arrête QEMU si le pont est tué. QEMU joue le son lui-même.
- `moteur/qemu-mamiga.patch` : le serveur VNC de QEMU regardait l'écran toutes les 30 ms, et de moins en moins souvent au repos ; il passe à 10 ms, 30 au repos. AROS reprend la taille programmée par U-Boot dans la SM502 (640 × 480) : à la première lecture du registre `PANEL_FB_OFFSET`, la carte donne celle de `MAMIGA_ECRAN`, posée par l'option `ecran=` de `mamiga-ppc`. Largeur multiple de 32.
- Pointeur, mesuré par `piloter` (`T`, `S`, `H`) et l'ordre `fluide` du banc d'essai : reprise après repos 86 → 19 ms sur PowerPC, 61 → 26 ms au pire en mouvement continu ; environ 20 ms de médiane partout. `Entrees.glisser` additionne les fractions de point, que l'arrondi perdait.
- Style BeOS : `beos.py` fabrique `bureau.zip`. AROS fige la forme des fenêtres avant leur titre, d'où un onglet sur une bande opaque. Magellan ne montre que l'image classique des icônes, en crayons 0 à 3 et 252 à 255 : les derniers viennent de sa palette, à l'envers. `theme.var` et `palette.prefs` sont prêtés par `preter()` et rendus aux autres bureaux.
- L'ombre translucide du pointeur d'AROS devient noire sur une carte graphique : `poserPointeurs` le remplace.
- AROS sam440 ne pilote pas l'USB 2 de la Sam460ex : clavier et souris sont sur un contrôleur `pci-ohci` ajouté.
- `ConfigAuto` ignore les CD PowerPC. Un disque dur de plus de 16 Mo occupés est tenu pour installé.
- OS4Depot interdit aux robots `/share/` (index et fichiers) : à ouvrir dans le navigateur intégré, pas à aspirer.
- Le cœur n'annonce qu'un mode, 1920 x 1080 : `moteur/modes.cpp` remplit sa liste avant `retro_init`.
- Un `Process` retenu par une attente garde ses tubes ouverts : au-delà d'une centaine d'archives, plus rien ne s'ouvrait.

## Kickstart

| Version | Moyen |
|---|---|
| AROS | Libre, fourni avec l'appli |
| 1.1 à 1.3 | Amiga Forever Value, 19,95 $ |
| 1.0 à 3.1 | Amiga Forever Plus, 39,95 $ |
| 3.2 | AmigaOS 3.2, chez Hyperion |
| La sienne | GrabKick (Aminet) copie la ROM d'un Amiga |

Pas de téléchargement direct des Kickstart de Commodore : ils sont vendus sous licence, et une appli publique qui les distribuerait serait en infraction.

L'extraction des ROM depuis l'installeur Windows d'Amiga Forever (`Archives.cabinets`) n'a pas été essayée avec une copie achetée.

## Critères d'acceptation

1. Premier lancement jusqu'à un titre du catalogue qui tourne : 3 clics, sans réglage.
2. Recherche dans tout le catalogue : résultats en moins de 50 ms.
3. 50 images/s tenues dix minutes sur un titre A500 et un titre A1200, sans image perdue ni craquement.
4. Latence du son sous 40 ms.
5. Image au bon format (4:3), sans déformation à toute taille de fenêtre.
6. Un téléchargement interrompu ou abîmé ne laisse aucun titre cassé dans la bibliothèque.
7. Aucun texte coupé dans les 4 langues, texte à 150 %, thèmes sombre et sable.
8. Fenêtre réelle identique à la maquette validée.
9. Toute ressource du catalogue s'obtient et s'installe sans quitter l'appli.
10. Aucune entrée du catalogue sans source ni mention des droits.
