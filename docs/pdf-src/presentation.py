"""mAMIGA, document « Présentation » (FR | EN)."""
from socle_pdf import *

d = Doc("presentation", ("Présentation", "Overview"), "cover-presentation.jpg")
d.cover(("Lancer des jeux, des démos et des programmes Amiga sur Mac, et les trouver sans quitter l'appli.",
         "Run Amiga games, demos and programs on a Mac, and find them without leaving the app."))
d.toc()

d.opener("1", ("Pourquoi mAMIGA", "Why mAMIGA"),
         ("Jouer à un titre Amiga demande d'habitude un émulateur, des ROM, des archives à déplier et une configuration par titre. mAMIGA s'occupe de ces étapes.",
          "Playing an Amiga title usually takes an emulator, ROMs, archives to unpack and settings for each title. mAMIGA takes care of those steps."),
         "why.jpg", ("Présentation", "Overview"))
d.add(title(("Présentation", "Overview"), ("Ce que fait mAMIGA", "What mAMIGA does")) +
      cards([("Un catalogue", "Environ 144 000 fiches venues d'Aminet, WHDLoad, Demozoo et itch.io. La recherche répond en moins de 50 ms.",
              "A catalogue", "About 144,000 entries from Aminet, WHDLoad, Demozoo and itch.io. Search answers in under 50 ms."),
             ("Un seul dossier", "Tu choisis où ranger tes fichiers. mAMIGA reconnaît ce qu'il contient, même dans des archives imbriquées, et n'y modifie rien.",
              "One folder", "You choose where your files live. mAMIGA recognises what is inside, even in nested archives, and changes none of it."),
             ("Un système fourni", "AROS, libre et gratuit, démarre dès l'installation. Ta propre ROM Kickstart est utilisée si tu en ajoutes une.",
              "A bundled system", "AROS is free and starts as soon as the app is installed. Your own Kickstart ROM is used if you add one."),
             ("Une partie protégée", "Chaque partie tourne dans un processus séparé. Si l'Amiga plante, l'appli reste ouverte et tes sauvegardes aussi.",
              "A protected session", "Each session runs in its own process. If the Amiga crashes, the app stays open and your saved games are safe.")]),
      ("Présentation", "Overview"))
d.add(title(("Catalogue", "Catalogue"), ("Chercher et installer", "Search and install")) +
      shot("catalogue", ("Découvrir propose le pack de départ, des collections et les démos les mieux votées par la scène.",
                         "Discover offers the starter pack, collections and the demos the scene voted highest.")),
      ("Catalogue", "Catalogue"))

d.add(title(("Bibliothèque", "Library"), ("Rangée et réglée toute seule", "Sorted and set up by itself")) +
      shot("bibliotheque", ("Chaque titre est essayé en arrière-plan. mAMIGA garde la machine qui marche et affiche un rapport.",
                            "Each title is tried in the background. mAMIGA keeps the machine that works and shows a report.")) +
      bullets([("Les noms de fichiers deviennent des titres lisibles, avec éditeur, année et type.", "File names become readable titles, with publisher, year and type."),
               ("Une page Astuces donne codes et solutions pour 1 288 jeux, en anglais et en français.", "A Tips page has cheats and walkthroughs for 1,288 games, in English and French.")]),
      ("Bibliothèque", "Library"))

d.opener("2", ("Comment ça marche", "How it works"),
         ("Du premier lancement à la première partie.", "From first launch to first game."),
         "how.jpg", ("Fonctionnement", "How it works"), right=True)
d.add(title(("Fonctionnement", "How it works"), ("En trois étapes", "In three steps")) +
      steps([("<b>Choisis ton dossier.</b> Un disque externe convient. S'il est débranché, l'appli attend son retour.",
              "<b>Choose your folder.</b> An external disk works. If it is unplugged, the app waits for it."),
             ("<b>Installe le pack de départ.</b> Six jeux et deux démos gratuits, essayés avec AROS.",
              "<b>Install the starter pack.</b> Six free games and two free demos, tried with AROS."),
             ("<b>Lance un titre.</b> La machine est choisie d'après sa fiche. Tu peux la changer à tout moment.",
              "<b>Start a title.</b> The machine is chosen from its details. You can change it at any time.")]) +
      note(("Les jeux commerciaux ne sont pas fournis. WHDLoad les installe depuis tes propres disquettes.",
            "Commercial games are not included. WHDLoad installs them from your own floppies.")),
      ("Fonctionnement", "How it works"))
d.add(title(("Technique", "Under the hood"), ("Moteur et mesures", "Engine and measurements")) +
      table((["Élément", "Choix"], ["Part", "Choice"]),
            [(["Émulation", "Amiberry 8.6, révision figée"], ["Emulation", "Amiberry 8.6, pinned revision"]),
             (["Image", "Metal : net, lissé ou écran 1084"], ["Picture", "Metal: sharp, smooth or 1084 monitor"]),
             (["Son", "Core Audio, 48 kHz, avec correction de dérive"], ["Sound", "Core Audio, 48 kHz, with drift correction"]),
             (["Consommation", "Environ 30 % d'un cœur en partie, 0 % au repos"], ["Load", "About 30% of one core while playing, 0% when idle"])]) +
      note(("AROS ne remplace pas tout : une partie des jeux exige un Kickstart d'origine.", "AROS does not replace everything: some games need an original Kickstart.")),
      ("Technique", "Under the hood"))

d.chapter("3", ("Licence et soutien", "License and support"))
d.add(title(("Licence", "License"), ("Libre et gratuit", "Free and open source")) +
      identity("mAMIGA fait partie du DESKTOP MAC TOOLKIT.", "mAMIGA is part of the DESKTOP MAC TOOLKIT.") +
      text(["mAMIGA est sous <b>licence GPL v3</b>, comme Amiberry et WinUAE dont il reprend l'émulation. AROS est fourni sous AROS Public License. L'appli est livrée en l'état, sans garantie."],
           ["mAMIGA is under the <b>GPL v3 license</b>, like Amiberry and WinUAE, whose emulation it uses. AROS is bundled under the AROS Public License. The app comes as is, without warranty."], tags=True) +
      note(("<b>♥ Soutenir le projet</b> : facultatif, aucune fonction bloquée. Lien dans la fenêtre « À propos ».", "<b>♥ Support the project</b>: optional, no feature locked. Link in the About window.")),
      ("Licence", "License"))
