# Third-party software in mAMIGA

mAMIGA is distributed under the GNU General Public License, version 3 (see `LICENSE`). It comes without warranty.

## Emulation engine

`mamiga-moteur` contains [Amiberry](https://github.com/BlitterStudio/amiberry) 8.6, itself based on WinUAE, under GPL v3. The revision is `8f525d5de9fab6a4b408a1e61b269172a538874e`, with no source changes. mAMIGA's own part is in `moteur/`, and `moteur/compiler.sh` builds the whole engine.

Each release includes `mAMIGA-<version>-moteur-source.tar.gz`, the exact Amiberry source used for that release, submodules included (libco, libretro-common, nativefiledialog-extended).

## AROS

The bundled system (`aros-systeme.zip`) is a reduced copy of the AROS m68k nightly build of 25 December 2026, with a line added to `S/User-Startup`. The files `aros-rom.bin` and `aros-ext.bin` come unmodified from the same build.

AROS is under the AROS Public License 1.1, included in the archive as `LICENSE`. Its source code is at https://github.com/aros-development-team/AROS (last commit before 25 December: `866a0d0a5caa118e8c70d402d4c1c0c7003bc3e0`), and the nightly builds are at https://sourceforge.net/projects/aros/files/nightly2/. Some of its libraries have their own licences, given in the AROS source.

`dev/tools/moteur/systeme_aros.sh` makes the reduced copy.

## Catalogue and font

- Demozoo: extract of its public data export, https://demozoo.org/
- Aminet: copy of its public index, https://aminet.net/
- Game names, years, publishers and genres (`bible.json.gz`): Wikidata, CC0, https://www.wikidata.org/
- Tips and walkthroughs (`astuces.json.gz`): CheatCollection 1.9 by Dirk Stoecker, from Aminet (`game/hint/CheatCollectE.lha`). Its readme allows the texts to be reused in other lists and redistributed in any way. The layout was converted and a French machine translation was added. If you wrote one of these texts and want it removed or credited, open an issue.
- Atkinson Hyperlegible Next: SIL Open Font License 1.1, see `Resources/OFL.txt`

Programs listed in the catalogue belong to their authors and are downloaded from their original sites. mAMIGA supplies no Kickstart, Workbench or commercial game.

Amiga, Kickstart and Workbench are trademarks of their respective owners. mAMIGA is not affiliated with them, nor with the Amiberry, WinUAE or AROS projects.
