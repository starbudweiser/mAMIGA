# Third-party software in mAMIGA

mAMIGA is distributed under the GNU General Public License, version 3 (see `LICENSE`). It comes without warranty.

## Emulation engine

`mamiga-moteur` contains [Amiberry](https://github.com/BlitterStudio/amiberry) 8.6, itself based on WinUAE, under GPL v3. The revision is `8f525d5de9fab6a4b408a1e61b269172a538874e`, with no source changes. The build also includes the 86Box code that comes with Amiberry (GPL v2 or later), for the graphics cards. mAMIGA's own part is in `moteur/`, and `moteur/compiler.sh` builds the whole engine.

Each release includes `mAMIGA-<version>-moteur-source.tar.gz`, the exact Amiberry source used for that release, submodules included (libco, libretro-common, nativefiledialog-extended).

## AROS

The bundled system (`aros-systeme.zip`) is a reduced copy of the AROS m68k nightly build of 25 December 2026, with a line added to `S/User-Startup`. The files `aros-rom.bin` and `aros-ext.bin` come unmodified from the same build.

AROS is under the AROS Public License 1.1, included in the archive as `LICENSE`. Its source code is at https://github.com/aros-development-team/AROS (last commit before 25 December: `866a0d0a5caa118e8c70d402d4c1c0c7003bc3e0`), and the nightly builds are at https://sourceforge.net/projects/aros/files/nightly2/. Some of its libraries have their own licences, given in the AROS source.

`dev/tools/moteur/systeme_aros.sh` makes the reduced copy.

mAMIGA adds a block to `S/User-Startup`, sets the screen mode and, for the older graphics cards, copies the AROS file `P96` under the name of the card.

## QEMU

`mamiga-qemu` is QEMU 11.1.0, PowerPC target only, with the changes in `moteur/qemu-mamiga.patch` (screen refresh rate, screen size of the Sam460ex). QEMU as a whole is under GPL v2; see https://www.qemu.org/. It is statically linked with GLib 2.86.5 (LGPL 2.1 or later, with PCRE2, libffi and proxy-libintl), pixman 0.46.4 (MIT) and libslirp 4.9.1 (BSD). The firmware files in `Resources/ppc` come with QEMU: U-Boot for the Sam460ex (GPL v2), VOF (GPL v2 or later) and the ATI VGA BIOS (LGPL).

`mamiga-ppc`, in `moteur/ppc.c`, connects it to the app, and `moteur/compiler-ppc.sh` builds everything. Each release includes `mAMIGA-<version>-ppc-source.tar`, the exact source archives used.

AROS PowerPC is not included. mAMIGA downloads the latest nightly CD from the AROS project on SourceForge.

## Directory Opus 5 Magellan

`magellan.zip` contains Directory Opus 5.107 for AmigaOS 3, from Aminet (`util/dopus/DOpus5_os3.lha`). It is under the AROS Public License 1.1, included as `DOpus5/COPYING`, with its third-party notices in `DOpus5/Help/THIRD_PARTY_NOTICES.md`. The only addition is `Bureau/Wanderer`, a copy of its own `C/LoadDB`. The source code is at https://github.com/BlitterStudio/dopus5. `dev/tools/moteur/magellan.sh` makes the archive.

Directory Opus is a registered trademark of GP Software.

## Picasso96

The Picasso II and CyberVision 64 need drivers from Picasso96 2.0 by Tobias Abt and Alexander Kneer. It is shareware that may only be redistributed whole, so mAMIGA does not include it: it downloads the original archive from Aminet when you first use one of these cards, or when you open your own Workbench 3.0 or 3.1 in colour.

## BeOS look

The theme, icons, pointers and menu in `Resources/bureau.zip` are drawn by `dev/tools/moteur/beos.py`; no image comes from BeOS. The remaining theme parts come from the AROSDefault theme (AROS Public License). BeOS is a trademark of its owner, who has no link with mAMIGA.

## Scalos

Scalos 41.8 is mostly under the BSD 2-Clause License, with a few parts under GPL v3 and LGPL v3, and includes popupmenu.library by permission of Henrik Isaksson. mAMIGA does not include it: it downloads the AmigaOS 3 archive from https://sourceforge.net/projects/scalos/ when you first choose this desktop.

## WHDLoad

[WHDLoad](https://whdload.de/) by Bert Jahn starts games installed on hard disk. mAMIGA does not include it: it downloads the current version from its site when you first start such a game. It also downloads the relocation tables from SKick 3.46 (Aminet, `util/boot/skick346.lha`), which some of these games need.

## stb_vorbis

`Sources/Partage/stb_vorbis.h` is [stb_vorbis](https://github.com/nothings/stb) 1.25 by Sean Barrett, unmodified, in the public domain or under the MIT License. It converts the OGG audio tracks of CDs.

## Catalogue and font

- Demozoo: extract of its public data export, https://demozoo.org/
- Aminet: copy of its public index, https://aminet.net/
- Game names, years, publishers and genres (`bible.json.gz`): Wikidata, CC0, https://www.wikidata.org/
- Tips and walkthroughs (`astuces.json.gz`): CheatCollection 1.9 by Dirk Stoecker, from Aminet (`game/hint/CheatCollectE.lha`). Its readme allows the texts to be reused in other lists and redistributed in any way. The layout was converted and a French machine translation was added. If you wrote one of these texts and want it removed or credited, open an issue.
- Atkinson Hyperlegible Next: SIL Open Font License 1.1, see `Resources/OFL.txt`

Programs listed in the catalogue belong to their authors and are downloaded from their original sites. mAMIGA supplies no Kickstart, Workbench or commercial game.

Amiga, Kickstart and Workbench are trademarks of their respective owners. mAMIGA is not affiliated with them, nor with the Amiberry, WinUAE or AROS projects.
