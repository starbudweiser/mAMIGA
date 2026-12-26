#!/bin/bash
# Essaie des titres Aminet et le bureau AROS, en parallèle. Images dans dev/work/essais/lancer/tous.png
cd "$(dirname "$0")/../../.."; P="$PWD"; E="$P/dev/work/essais"; T="$E/titres"; W="$E/lancer"; B="$P/dev/work/build"; M="${MOTEUR:-$B/mamiga-moteur}"; mkdir -p "$W"; cd "$W"
amorce(){ mkdir -p "amorce_$1/S" "s/$1"; printf '%s\n' 'AROS:C/Assign C: AROS:C' 'Assign L: AROS:L' 'Assign LIBS: AROS:Libs' 'Assign LIBS: AROS:Classes ADD' 'Assign DEVS: AROS:Devs' 'Assign FONTS: AROS:Fonts' 'Assign ENVARC: AROS:Prefs/Env-Archive' 'Assign LOCALE: AROS:Locale' 'MakeDir RAM:T RAM:ENV RAM:Clipboards' 'Assign T: RAM:T' 'Assign ENV: RAM:ENV' 'Assign CLIPS: RAM:Clipboards' 'If EXISTS TITRE:libs' '  Assign LIBS: TITRE:libs ADD' 'EndIf' 'Stack 100000' "CD \"TITRE:$3\"" "\"$2\"" > "amorce_$1/S/Startup-Sequence"; }
deballe(){ mkdir -p "t_$1"; bsdtar -xf "$T/$2" -C "t_$1"; }
deballe gal DeluxeGalaga_E.lha; deballe mag tbl-magia.lha; deballe sco Scorch185.lha; deballe cog Cognition.lha
exe(){ for f in "$1"/*; do [ "$(xxd -p -l4 "$f" 2>/dev/null)" = 000003f3 ] && basename "$f"; done | head -1; }
amorce gal GALAGA Deluxe_Galaga_2.6; amorce mag Magia.exe ""; amorce sco "$(exe t_sco/S_TanksV185)" S_TanksV185; amorce cog Cognition ""; echo "scorched : $(exe t_sco/S_TanksV185)"
titre(){ local n=$1; shift; "$B/piloter" "$M" "$W/sys" "$W/s/$n" "$W/$n" "a18000 i a8000 i b1 a10000 i" amiberry_model=A1200 amiberry_audio_rate=48000 -- -s "filesystem2=rw,DH0:AMORCE:$W/amorce_$n,5" -s "filesystem2=rw,DH1:AROS:$E/systeme,0" -s "filesystem2=rw,DH2:TITRE:$W/t_$n,0" "$@" > $n.log 2>&1; }
bureau(){ local n=$1; shift; mkdir -p s/$n; "$B/piloter" "$M" "$W/sys" "$W/s/$n" "$W/$n" "a20000 i a16000 i" amiberry_model=A1200 -- -s "filesystem2=rw,DH0:AROS:$E/systeme,0" "$@" > $n.log 2>&1; }
titre gal -s cpu_speed=max & titre mag -s cpu_model=68060 -s fpu_model=68060 -s cpu_speed=max -s cachesize=16384 -s z3mem_size=64 & titre sco & titre cog &
bureau w20 -s fastmem_size=8 -s cpu_speed=max & bureau w30 -s cpu_model=68030 -s fpu_model=68882 -s cpu_speed=max -s fastmem_size=8 -s z3mem_size=64 &
wait
for n in gal mag sco cog w20 w30; do echo "$n : $(tail -2 $n.log | head -1)"; done
E=(); for i in gal0 gal1 gal2 mag0 mag1 mag2 sco0 sco1 sco2 cog0 cog1 cog2 w200 w201 w301; do ffmpeg -v error -y -i $i.ppm -vf scale=480:360 $i.png; E+=(-i $i.png); done
ffmpeg -v error -y "${E[@]}" -filter_complex "[0][1][2]hstack=3[a];[3][4][5]hstack=3[b];[6][7][8]hstack=3[c];[9][10][11]hstack=3[d];[12][13][14]hstack=3[e];[a][b][c][d][e]vstack=5" tous.png
