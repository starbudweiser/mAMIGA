"""mAMIGA, document « Guide d'utilisation » (FR | EN)."""
from socle_pdf import *

d = Doc("guide", ("Guide d'utilisation", "User Guide"), "cover-guide.jpg")
d.cover(("Installer, jouer, sauvegarder et régler tes machines Amiga.", "Install, play, save and set up your Amiga machines."))
d.toc()

d.add(title(("Premier lancement", "First launch"), ("Trois étapes pour jouer", "Three steps to play")) +
      shot("accueil", ("Après l'analyse, mAMIGA propose des titres qui viennent de démarrer.", "After the scan, mAMIGA offers titles that have just started.")) +
      steps([("<b>Choisis ton dossier.</b> Celui de tes jeux, disques et ROM, même en ZIP.", "<b>Choose your folder.</b> The one with your games, disks and ROMs, even zipped."),
             ("<b>mAMIGA l'analyse.</b> Les titres sont nommés, classés et réglés.", "<b>mAMIGA scans it.</b> Titles are named, sorted and set up."),
             ("<b>Joue.</b> Le reste du dossier est essayé en arrière-plan.", "<b>Play.</b> The rest of the folder is tried in the background.")]),
      ("Premier lancement", "First launch"))

d.opener("1", ("La bibliothèque", "The library"),
         ("Tout ce que contient ton dossier Amiga, prêt à lancer.", "Everything in your Amiga folder, ready to run."),
         "library.jpg", ("Bibliothèque", "Library"))
d.add(title(("Bibliothèque", "Library"), ("Ajouter et retrouver", "Add and find")) +
      shot("bibliotheque", ("À gauche les genres, au centre tes titres, à droite la fiche et les parties sauvegardées.",
                            "Kinds on the left, your titles in the middle, details and saved games on the right.")) +
      bullets([("Ajouter copie des fichiers dans ton dossier, l'original ne bouge pas.", "Add copies files into your folder; the original stays where it is."),
               ("Un clic droit sur un titre le montre dans le Finder ou le met à la corbeille.", "Right-click a title to show it in Finder or move it to the Trash.")]),
      ("Bibliothèque", "Library"))
d.add(title(("Kickstart", "Kickstart"), ("Trois façons d'avancer", "Three ways forward")) +
      steps([("<b>AROS.</b> Déjà fourni. Il suffit à beaucoup de titres, pas à tous.", "<b>AROS.</b> Already included. It is enough for many titles, though not for all of them."),
             ("<b>Une licence.</b> Cloanto et Hyperion vendent les ROM d'origine. Leur page s'ouvre dans mAMIGA.", "<b>A licence.</b> Cloanto and Hyperion sell the original ROMs. Their page opens inside mAMIGA."),
             ("<b>Ta ROM.</b> Copie celle de ton Amiga avec GrabKick, puis ajoute le fichier.", "<b>Your ROM.</b> Copy it from your Amiga with GrabKick, then add the file.")]),
      ("Kickstart", "Kickstart"))

d.add(title(("Configuration", "Setup"), ("mAMIGA règle tes titres", "mAMIGA sets up your titles")) +
      shot("rapport", ("Le rapport s'ouvre après une analyse. Il dit ce qui est prêt et ce qui ne démarre pas.",
                       "The report opens after a scan. It says what is ready and what won't start.")) +
      bullets([("Tout le dossier est essayé en arrière-plan, sans son ni fenêtre. Les essais s'arrêtent pendant tes parties.", "The whole folder is tried in the background, with no sound or window. Trials pause while you play."),
               ("En partie, mAMIGA change la disquette réclamée et relance autrement un titre qui plante.", "While you play, mAMIGA swaps disks and restarts a crashed title with another setup.")]),
      ("Configuration", "Setup"))
d.add(title(("Astuces", "Tips"), ("Codes, conseils et solutions", "Cheats, hints and walkthroughs")) +
      shot("astuces", ("1 288 jeux, en anglais et en français. La recherche porte aussi sur les textes.",
                       "1,288 games, in English and French. The search covers the texts too.")) +
      note(("Pendant une partie, <kbd>⌘J</kbd> ouvre les astuces du jeu en cours à côté de l'écran.",
            "While playing, <kbd>⌘J</kbd> opens the tips for the current game next to the screen.")),
      ("Astuces", "Tips"))

d.opener("2", ("Jouer", "Play"),
         ("Pause, sauvegardes, rembobinage et manettes.", "Pause, saved games, rewind and controllers."),
         "play.jpg", ("Partie", "Game"), right=True)
d.add(title(("Partie", "Game"), ("Raccourcis", "Shortcuts")) +
      table((["Action", "Touches"], ["Action", "Keys"]),
            [([a, f"<kbd>{k}</kbd>"], [b, f"<kbd>{k}</kbd>"]) for a, b, k in [
                ("Pause", "Pause", "⌘P"), ("Sauvegarder", "Save", "⌘S"), ("Rembobiner de 10 s", "Rewind 10 s", "⌘Z"),
                ("Capturer l'image", "Take a screenshot", "⌘K"), ("Astuces du jeu", "Game tips", "⌘J"), ("Plein écran", "Full screen", "⌃⌘F"),
                ("Quitter la partie", "Quit the game", "⌘."), ("Libérer la souris", "Release the mouse", "⌃⌥")]]) +
      note(("Sans manette, les flèches dirigent et Ctrl tire. La sauvegarde devient possible quand le titre a fini de démarrer.",
            "Without a controller, use the arrow keys to move and Ctrl to fire. Saving becomes available once the title has finished starting.")),
      ("Partie", "Game"))
d.add(title(("Machines", "Machines"), ("Choisir et régler", "Choose and adjust")) +
      shot("machines", ("Cinq modèles d'origine, un Amiga 1200 rapide et une machine PowerPC. Tu peux créer les tiennes.",
                        "Five original models, a fast Amiga 1200 and a PowerPC machine. You can create your own.")) +
      bullets([("Démarrer sur : le bureau AROS d'office, ton Kickstart d'origine ou un Workbench de ton dossier.", "Start with: the AROS desktop by default, your original Kickstart or a Workbench from your folder."),
               ("Un Workbench 3.0 ou 3.1 s'ouvre en 256 couleurs, dans une copie : tes disques ne changent pas.", "A Workbench 3.0 or 3.1 opens in 256 colours, in a copy, so your disks do not change."),
               ("Bureau AROS avec Magellan, Magellan style BeOS ou Scalos. Définition au choix, jusqu'à 2560 × 1440.", "AROS desktop with Magellan, Magellan with a BeOS look, or Scalos. Any resolution up to 2560 × 1440."),
               ("Cartes graphiques Picasso II et CyberVision 64, cartes accélératrices jusqu'au 68060.", "Picasso II and CyberVision 64 graphics cards, accelerator cards up to the 68060."),
               ("Machine PowerPC : AROS se télécharge au premier démarrage.", "PowerPC machine: AROS downloads on first start.")]),
      ("Machines", "Machines"))
d.add(title(("Dépannage", "Troubleshooting"), ("Si un titre ne démarre pas", "If a title does not start")) +
      bullets([("Choisis un autre programme : une archive en contient souvent plusieurs.", "Pick another program: an archive often contains several."),
               ("Change de machine. Les démos récentes demandent souvent l'Amiga 1200 avec 68060.", "Change the machine. Recent demos often need the Amiga 1200 with a 68060."),
               ("Si le titre plante avec AROS, il lui faut sans doute un Kickstart d'origine.", "If the title crashes with AROS, it probably needs an original Kickstart.")]) +
      note(("Le bureau avec carte graphique ne se sauvegarde pas et ne se rembobine pas : il écrit sur son disque.",
            "The desktop with a graphics card cannot be saved or rewound, because it writes to its own disk.")),
      ("Dépannage", "Troubleshooting"))

d.chapter("3", ("Licence et soutien", "License and support"))
d.add(title(("Licence", "License"), ("Libre et gratuit", "Free and open source")) +
      identity("mAMIGA fait partie du DESKTOP MAC TOOLKIT.", "mAMIGA is part of the DESKTOP MAC TOOLKIT.") +
      text(["mAMIGA est sous <b>licence GPL v3</b>, comme Amiberry et WinUAE dont il reprend l'émulation. AROS est fourni sous AROS Public License. L'appli est livrée en l'état, sans garantie."],
           ["mAMIGA is under the <b>GPL v3 license</b>, like Amiberry and WinUAE, whose emulation it uses. AROS is bundled under the AROS Public License. The app comes as is, without warranty."], tags=True) +
      note(("<b>♥ Soutenir le projet</b> : facultatif, aucune fonction bloquée. Lien dans la fenêtre « À propos ».", "<b>♥ Support the project</b>: optional, no feature locked. Link in the About window.")),
      ("Licence", "License"))
