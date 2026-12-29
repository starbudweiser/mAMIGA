# Guide de mAMIGA

## Premier lancement

Une page présente mAMIGA, puis tout se passe en trois étapes :

1. Clique sur Choisir mon dossier et montre à mAMIGA celui où sont tes jeux, disques et ROM. Le désordre et les archives ne le gênent pas.
2. mAMIGA l'analyse et range les titres dans la bibliothèque.
3. Il essaie quelques titres et te propose les premiers qui démarrent. Clique sur l'un d'eux pour jouer.

Le reste du dossier est essayé en arrière-plan. Tu peux jouer sans attendre : les essais s'arrêtent pendant tes parties.

Tu n'as aucun fichier Amiga ? Je n'ai encore rien installe le pack de départ : des jeux et des démos gratuits, essayés avec AROS.

Pour revoir cette page : menu Aide, Comment marche mAMIGA.

## Le dossier Amiga

Tout y va : téléchargements, imports, ROM. mAMIGA surveille ce dossier et y cherche les titres dans tous les sous-dossiers et dans les archives. Il ne modifie jamais les fichiers qu'il lit. Si le dossier est sur un disque externe débranché, un bandeau te le dit et la bibliothèque revient quand le disque revient.

mAMIGA reconnaît :

- les disquettes (ADF, ADZ, DMS, IPF), les disques durs (HDF) et les CD (ISO, CUE, CCD, CHD) ;
- les archives ZIP, 7z, LHA, RAR et GZ qui les contiennent. Un CD en archive est déplié quand tu le lances, et ses pistes audio en OGG sont converties. Seuls les six derniers CD joués restent sur le disque de ton Mac ;
- les jeux installés avec WHDLoad. L'appli télécharge WHDLoad la première fois ; il faut un Kickstart 3.1 d'origine ;
- la musique, les images, les vidéos (MP4, MOV) et les documents PDF, qui s'ouvrent dans l'appli.

Tu peux réorganiser ce dossier dans le Finder : favoris, parties sauvegardées et réglages suivent les fichiers déplacés, tant que tu gardes leur nom.

Pour changer de dossier : Réglages › Dossier › Choisir.

## Configuration automatique

Après chaque analyse, mAMIGA démarre les nouveaux titres sans son ni fenêtre. Il regarde l'écran et lit ce qui s'y affiche. Si le programme réclame une autre disquette, plus de mémoire, un Amiga AGA ou un autre Kickstart, il corrige le réglage et recommence, puis garde le premier qui marche. Un rapport résume le résultat :

- Prêts à jouer : le titre a démarré.
- À vérifier : le programme tourne, mais l'écran reste vide.
- Ne démarrent pas : le rapport donne la raison et le dernier réglage essayé.
- Certains disques ne démarrent pas seuls : ils s'ouvrent depuis un Workbench. mAMIGA prend celui de ton dossier (3.0 ou 3.1), ou le bureau AROS si tu n'as aucun Kickstart. Double-clique sur l'icône du disque, puis sur celle du programme.
- Disques à utiliser avec un autre titre : données, niveaux ou scénarios qui ne démarrent pas seuls.

Tout le dossier est essayé, plusieurs titres à la fois. Un gros dossier demande quelques heures ; en attendant, chaque titre reçoit une machine d'après son nom. Les essais s'arrêtent pendant tes parties et en mode économie d'énergie. Si tu choisis toi-même une machine, mAMIGA n'y touche plus.

### Pendant la partie

- Quand un jeu réclame une autre disquette, mAMIGA la change.
- Si le titre plante ou reste noir au démarrage, il est relancé avec un autre réglage. Celui qui marche est retenu.
- Rien de tout cela ne suffit ? Ouvre Réglages dans la barre de la partie, puis Essayer un autre réglage.

## Noms, types et affichages

Les noms de fichiers deviennent des titres lisibles : `Basket Manager, The (1990)(Simulmondo).zip` s'affiche « The Basket Manager », avec son éditeur et son année. Les copies d'un même titre sont réunies en une seule entrée.

Dans la bibliothèque, tu choisis entre grandes vignettes, petites vignettes et liste détaillée. Le tri se fait par date, nom, année, type ou état. Dans Jeux, Démos et Programmes, un menu filtre par type : plates-formes, aventure, graphisme, etc. Le même menu existe dans le catalogue.

## Astuces et solutions

La page Astuces contient des codes, des conseils et des solutions pour 1 288 jeux, en anglais et en français. La recherche porte sur le nom du jeu et sur le texte. Mes jeux limite la liste à ceux de ta bibliothèque.

Pendant une partie, Aide (⌘J) ouvre les astuces du jeu en cours à côté de l'écran. Le français est une traduction automatique : en cas de doute, passe sur EN.

## Trouver et installer

Dans Catalogue, cherche un titre ou un auteur, ou pars d'une collection. La pastille indique ce qu'il te faut :

| Pastille | Ce que fait le bouton |
| --- | --- |
| Gratuit | Installe le titre dans ton dossier |
| Disquettes requises | Importe tes images de disquettes |
| Site de l'éditeur | Ouvre la page dans mAMIGA |

Naviguer ouvre le navigateur intégré. Un clic sur une archive Amiga la range dans ton dossier et propose de la lancer.

## Kickstart

Kickstart est la ROM de démarrage de l'Amiga, encore protégée par le droit d'auteur. Trois possibilités :

1. AROS, déjà fourni. Il suffit à beaucoup de titres, pas à tous.
2. Acheter une licence chez Cloanto (Amiga Forever) ou Hyperion (AmigaOS 3.2). La page s'ouvre dans l'appli.
3. Copier la ROM de ton Amiga avec GrabKick, puis ajouter le fichier.

Une ROM reconnue est utilisée automatiquement par la machine qui lui correspond. La CD32 a besoin de deux ROM : son Kickstart et sa ROM étendue. Le CDTV aussi : le Kickstart 1.3 et la ROM étendue du CDTV. Certaines compilations demandent plus de mémoire que la console d'origine : la machine « CD32 Plus » est faite pour elles.

## Le bureau et les cartes

Démarrer une machine sans titre ouvre le bureau AROS avec Directory Opus 5 Magellan, un gestionnaire de fichiers qui remplace le bureau d'origine. Ce bureau s'ouvre même si ton dossier contient des Kickstart d'origine : ceux-ci servent aux disquettes.

Démarrer sur, sur la page de la machine, change ce choix. Tu peux y prendre le Kickstart d'origine, qui attend alors une disquette, ou un Workbench trouvé dans ton dossier. La CD32 et le CDTV ouvrent leur écran d'accueil si leurs deux ROM sont là.

Les disquettes d'un même Workbench sont réunies en un seul titre, qui démarre sur la bonne disquette. Chaque machine ne propose que les versions qu'elle peut lancer, et prend le Kickstart de la même génération : 1.x, 2.x ou 3.x.

Un Workbench 3.0 ou 3.1 s'ouvre en 256 couleurs, avec un fond d'écran et des icônes en couleurs, à la définition choisie pour la machine (1280 × 720 au départ). mAMIGA l'installe dans une copie : tes disquettes et tes disques durs ne changent pas. Le pilote Picasso96 est téléchargé depuis Aminet la première fois. Pour retrouver l'écran d'origine, choisis Carte graphique, Aucune, dans Modifier. Un disque dur qui contient déjà son système, comme AmigaSYS, démarre sur l'Amiga 1200 rapide avec une carte graphique et garde l'écran qu'il a enregistré. Là, tes changements s'écrivent sur le disque lui-même.

Dans Machines, puis Modifier, tu règles :

- Carte accélératrice : le processeur et la mémoire d'une Blizzard, d'une CyberStorm ou d'une autre. La ROM du constructeur n'est pas émulée.
- Carte graphique : automatique, haute définition, Picasso II ou CyberVision 64. Les deux dernières téléchargent leur pilote depuis Aminet la première fois.
- Définition du bureau : de 1024 × 768 à 2560 × 1440, ou la taille de ton écran. Elle se règle aussi sur la page de la machine, sans ouvrir Modifier. mAMIGA branche la carte graphique qu'il faut. « D'origine » garde l'écran de la machine, sans carte.
- Bureau : Magellan, Magellan style BeOS, Scalos ou Wanderer, celui d'AROS. Le style BeOS a ses propres réglages : tu retrouves ton Magellan habituel en changeant de bureau. Scalos est téléchargé la première fois, et mAMIGA lui ajoute une carte graphique si la machine n'en a pas. Sa première fenêtre peut mettre une vingtaine de secondes à s'ouvrir.

Avec la Picasso II, AROS inverse le rouge et le bleu dans les bordures et les boutons. Pour ouvrir le bureau plus vite, mAMIGA lui donne au moins un 68040 et 16 Mo, même sur un Amiga 500.

## La machine PowerPC

Dans Machines, Sam460 PowerPC démarre AROS PowerPC. mAMIGA télécharge son CD la première fois, environ 160 Mo. Le disque dur de 8 Go est vide au départ : l'icône InstallAROS du bureau sert à l'installer. Tant que rien n'y est installé, la machine redémarre sur le CD. Sa définition se choisit sur la page de la machine, de 640 × 480 à 2560 × 1440.

Pour AmigaOS 4.1, il faut l'édition « AmigaOne 500/Sam460 » vendue par Hyperion. Range son image ISO dans ton dossier Amiga et lance-la. Cette édition n'a pas encore été essayée avec mAMIGA, et les éditions pour d'autres cartes ne démarrent pas.

- Éteins le système avant de quitter, comme sur une vraie machine : une écriture interrompue peut abîmer son disque.
- Il n'y a ni sauvegarde d'état ni rembobinage.
- Le réglage de volume de mAMIGA n'agit pas sur cette machine : utilise celui du Mac.
- Les programmes PowerPC, comme ceux d'OS4Depot, se téléchargent depuis la machine elle-même.

## Pendant une partie

| Action | Raccourci |
| --- | --- |
| Pause | ⌘P |
| Sauvegarder | ⌘S |
| Rembobiner de 10 secondes | ⌘Z |
| Capturer l'image | ⌘K |
| Astuces du jeu | ⌘J |
| Plein écran | ⌃⌘F |
| Quitter la partie | ⌘. |
| Libérer la souris | ⌃⌥ |

Sans manette, les flèches dirigent et Ctrl tire. La sauvegarde devient possible quand le titre a fini de démarrer. Reprends une partie depuis la fiche du titre.

## Si un titre ne démarre pas

- Clic droit sur le titre, puis Configurer à nouveau.
- Choisis un autre programme : une archive en contient souvent plusieurs.
- Change de machine dans la fiche. Les démos récentes demandent souvent l'Amiga 1200 avec 68060. À l'inverse, une démo d'avant 1993 dont les polygones débordent est faite pour l'Amiga 500.
- Si l'image avance par à-coups ou paraît floue en mouvement, essaie l'autre position de Mouvement régulier, dans Réglages, Image. Ce réglage adapte les 50 images par seconde de l'Amiga aux écrans à 60 Hz.
- Si le titre plante avec AROS, il lui faut sans doute un Kickstart d'origine.
