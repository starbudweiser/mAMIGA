#!/bin/bash
# Matrice de réglages : bureau AROS et titres. Usage : essai_matrice.sh ; images dans dev/work/essais/lancer/matrice.png
cd "$(dirname "$0")/../../.."; P="$PWD"; E="$P/dev/work/essais"; W="$E/lancer"; B="$P/dev/work/build"; M="${MOTEUR:-$B/mamiga-moteur}"; cd "$W"
sed 's/"SMore"/"Scorched_Tanks"/' amorce_sco/S/Startup-Sequence > /dev/null
essai(){ local n=$1 sc=$2 mo=$3; shift 3; mkdir -p s/$n; "$B/piloter" "$M" "$W/sys" "$W/s/$n" "$W/$n" "$sc" amiberry_model=$mo amiberry_audio_rate=48000 -- "$@" > $n.log 2>&1; }
D=(-s "filesystem2=rw,DH0:AROS:$E/systeme,0"); T(){ echo "-s|filesystem2=rw,DH0:AMORCE:$W/amorce_$1,5|-s|filesystem2=rw,DH1:AROS:$E/systeme,0|-s|filesystem2=rw,DH2:TITRE:$W/t_$1,0"; }
essai x0 "a22000 i a18000 i" A1200 "${D[@]}" -s cpu_model=68040 -s fpu_model=68040 -s cpu_speed=max -s mbresmem_size=64 &
essai x1 "a22000 i a18000 i" A1200 "${D[@]}" -s cpu_model=68040 -s fpu_model=68040 -s cpu_speed=max -s cachesize=16384 -s mbresmem_size=64 -s comp_trustbyte=indirect -s comp_trustword=indirect -s comp_trustlong=indirect -s comp_trustnaddr=indirect -s compfpu=false &
essai x2 "a22000 i a18000 i" A4040 "${D[@]}" -s cpu_speed=max -s cachesize=8192 -s mbresmem_size=64 &
IFS='|' read -ra A <<< "$(T mag)"; essai x3 "a20000 i a20000 i" A1200 "${A[@]}" -s cpu_model=68060 -s fpu_model=68060 -s cpu_speed=max -s cachesize=16384 -s mbresmem_size=128 &
IFS='|' read -ra A <<< "$(T cog)"; essai x4 "a20000 i a20000 i" A1200 "${A[@]}" -s fastmem_size=0 & essai x5 "a20000 i a20000 i" A1200 "${A[@]}" -s cpu_model=68030 -s cpu_speed=max -s mbresmem_size=16 -s chipset=ecs &
wait; I=(); for n in x0 x1 x2 x3 x4 x5; do echo "$n : $(grep images $n.log)"; for i in 0 1; do ffmpeg -v error -y -i $n$i.ppm -vf scale=480:360 $n$i.png; I+=(-i $n$i.png); done; done
ffmpeg -v error -y "${I[@]}" -filter_complex "[0][1][2][3]hstack=4[a];[4][5][6][7]hstack=4[b];[8][9][10][11]hstack=4[c];[a][b][c]vstack=3" matrice.png
