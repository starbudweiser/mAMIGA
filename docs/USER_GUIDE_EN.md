# mAMIGA guide

## First launch

A page introduces mAMIGA, then there are three steps:

1. Click Choose My Folder and show mAMIGA where your games, disks and ROMs are. It copes with archives and unsorted files.
2. mAMIGA scans the folder and adds the titles to the library.
3. It tries a few titles and offers the first ones that start. Click one to play.

The rest of the folder is tried in the background. You do not have to wait: the trials pause while you play.

No Amiga files? I Have Nothing Yet installs the starter pack: free games and demos, tried with AROS.

To see this page again, open the Help menu and choose How mAMIGA Works.

## The Amiga folder

Everything goes there: downloads, imports and ROMs. mAMIGA watches this folder and looks for titles in every subfolder and inside archives. It never changes the files it reads. If the folder is on an external disk that is unplugged, a banner tells you, and the library comes back with the disk.

mAMIGA recognises:

- floppies (ADF, ADZ, DMS, IPF), hard disks (HDF) and CDs (ISO, CUE, CCD, CHD);
- the ZIP, 7z, LHA, RAR and GZ archives that hold them. A CD in an archive is unpacked when you start it, and its OGG audio tracks are converted. Only the last six CDs you played stay on your Mac's disk;
- games installed with WHDLoad. The app downloads WHDLoad the first time; you need an original Kickstart 3.1;
- music, pictures, videos (MP4, MOV) and PDF documents, which open in the app.

You can reorganise this folder in Finder: favourites, saved games and setups follow the files you move, as long as you keep their names.

To change it, open Settings › Folder › Choose.

## Automatic setup

After each scan, mAMIGA starts the new titles with no sound or window. It watches the screen and reads the text on it. If the program asks for another disk, more memory, an AGA Amiga or another Kickstart, it corrects the setup and starts again, then keeps the first one that works. A report sums up the result:

- Ready to play: the title started.
- To check: the program runs, but the screen stays empty.
- Won't start: the report gives the reason and the last setup tried.
- Some disks do not start on their own: they open from Workbench. mAMIGA uses the one in your folder (3.0 or 3.1), or the AROS desktop if you have no Kickstart. Double-click the disk icon, then the program's icon.
- Disks used with another title: data, levels or scenarios that do not start on their own.

The whole folder is tried, several titles at a time. A large folder takes a few hours; until then, each title gets a machine based on its name. Trials pause while you play and in Low Power Mode. If you choose a machine yourself, mAMIGA leaves it alone.

### While you play

- When a game asks for another disk, mAMIGA swaps it.
- If a title crashes or stays black at start-up, it is started again with another setup. The one that works is kept.
- Still stuck? Open Settings in the game bar, then Try Another Setup.

## Names, types and views

File names become readable titles: `Basket Manager, The (1990)(Simulmondo).zip` appears as "The Basket Manager", with its publisher and year. Copies of the same title are grouped into one entry.

The library offers large thumbnails, small thumbnails and a detailed list. You can sort by date, name, year, type or status. In Games, Demos and Programs, a menu filters by type: platform, adventure, graphics and so on. The catalogue has the same menu.

## Tips and walkthroughs

The Tips page holds cheats, hints and walkthroughs for 1,288 games, in English and French. The search covers game names and text. My games limits the list to the ones in your library.

While playing, Help (⌘J) opens the tips for the current game next to the screen.

## Finding and installing

In Catalogue, search for a title or an author, or start from a collection. The label tells you what you need:

| Label | What the button does |
| --- | --- |
| Free | Installs the title in your folder |
| Floppies needed | Imports your floppy images |
| Publisher's site | Opens the page inside mAMIGA |

Browse opens the built-in browser. Click an Amiga archive there and mAMIGA files it in your folder, then offers to run it.

## Kickstart

Kickstart is the Amiga's boot ROM, still under copyright. You have three options:

1. AROS, already included. It is enough for many titles, though not for all of them.
2. Buy a licence from Cloanto (Amiga Forever) or Hyperion (AmigaOS 3.2). The page opens in the app.
3. Copy the ROM from your own Amiga with GrabKick, then add the file.

A recognised ROM is used automatically by the machine it belongs to. The CD32 needs two ROMs: its Kickstart and its extended ROM. So does the CDTV: Kickstart 1.3 and the CDTV extended ROM. Some compilations need more memory than the original console: use the "CD32 Plus" machine for them.

## The desktop and the cards

Starting a machine without a title opens the AROS desktop with Directory Opus 5 Magellan, a file manager that replaces the original desktop. This desktop opens even when your folder holds original Kickstarts, which are used for floppies.

Start with, on the machine's page, changes that. You can pick the original Kickstart, which then waits for a disk, or a Workbench found in your folder. The CD32 and the CDTV open their welcome screen if both their ROMs are there.

The disks of one Workbench are grouped into a single title, which starts from the right disk. Each machine only offers the versions it can run, and uses a Kickstart of the same generation: 1.x, 2.x or 3.x.

A Workbench 3.0 or 3.1 opens in 256 colours, with a wallpaper and colour icons, at the resolution chosen for the machine (1280 × 720 to begin with). mAMIGA installs it in a copy, so your floppy and hard disks stay as they are. The Picasso96 driver is downloaded from Aminet the first time. To get the original display back, choose Graphics card, None, in Edit. A hard disk that already holds its own system, such as AmigaSYS, starts on the fast Amiga 1200 with a graphics card and keeps the display it was saved with. In that case your changes are written to the disk itself.

In Machines, then Edit, you can set:

- Accelerator card: the processor and memory of a Blizzard, a CyberStorm or another card. The maker's ROM is not emulated.
- Graphics card: automatic, high resolution, Picasso II or CyberVision 64. The last two download their driver from Aminet the first time.
- Desktop resolution: from 1024 × 768 to 2560 × 1440, or the size of your screen. You can also set it on the machine's page without opening Edit. mAMIGA plugs in the graphics card it needs. "Original" keeps the machine's own display, with no card.
- Desktop: Magellan, Magellan with a BeOS look, Scalos or Wanderer, the one that comes with AROS. The BeOS look keeps its own settings, so your usual Magellan is unchanged when you switch back. Scalos is downloaded the first time, and mAMIGA adds a graphics card if the machine has none. Its first window can take about twenty seconds to open.

With the Picasso II, AROS swaps red and blue in borders and buttons. To open the desktop faster, mAMIGA gives it at least a 68040 and 16 MB, even on an Amiga 500.

## The PowerPC machine

In Machines, Sam460 PowerPC starts AROS PowerPC. mAMIGA downloads its CD the first time, about 160 MB. The 8 GB hard disk starts empty: use the InstallAROS icon on the desktop to install it. Until something is installed there, the machine starts from the CD. Choose its resolution on the machine's page, from 640 × 480 to 2560 × 1440.

For AmigaOS 4.1, you need the "AmigaOne 500/Sam460" edition sold by Hyperion. Put its ISO image in your Amiga folder and start it. This edition has not been tried with mAMIGA yet, and editions for other boards do not start.

- Shut the system down before you quit, as on a real machine: an interrupted write can damage its disk.
- There are no saved states and no rewind.
- mAMIGA's volume setting does not affect this machine. Use the Mac's.
- Download PowerPC programs, such as those on OS4Depot, from the machine itself.

## While playing

| Action | Shortcut |
| --- | --- |
| Pause | ⌘P |
| Save | ⌘S |
| Rewind 10 seconds | ⌘Z |
| Take a screenshot | ⌘K |
| Game tips | ⌘J |
| Full screen | ⌃⌘F |
| Quit the game | ⌘. |
| Release the mouse | ⌃⌥ |

Without a controller, use the arrow keys to move and Ctrl to fire. Saving becomes available once the title has finished starting. Resume a saved game from the title's page.

## If a title does not start

- Right-click the title, then choose Set Up Again.
- Pick another program: an archive often contains several.
- Change the machine on the title's page. Recent demos often need the Amiga 1200 with a 68060. A demo from before 1993 whose polygons spill over the screen was written for the Amiga 500.
- If the picture stutters, or looks blurred when it moves, try the other position of Smooth motion in Settings, Image. It fits the Amiga's 50 frames per second to 60 Hz displays.
- If the title crashes with AROS, it probably needs an original Kickstart.
