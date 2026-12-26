#!/bin/bash
# Mesure la fluidité du pointeur sur la machine PowerPC. Usage : souris_ppc.sh <nom> <CD d'AROS PowerPC> [scénario]
P="$(cd "$(dirname "$0")/../../.." && pwd)"; "$P/dev/tools/moteur/essai_ppc.sh" "$1" "${3:-a34000 i T9 S6000 i}" -M sam460ex -m 512 -rtc base=localtime -drive "if=none,id=cd,media=cdrom,readonly=on,format=raw,file=$2" -device ide-cd,drive=cd,bus=ide.1 -device pci-ohci,id=usb1 -device usb-kbd,bus=usb1.0 -device usb-mouse,bus=usb1.0 -nic user,model=rtl8139 | grep -a -E "repos|continu|images"
