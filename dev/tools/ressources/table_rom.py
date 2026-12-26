"""Tire de rommgr.cpp (Amiberry, GPL) la table des Kickstart connus. Usage : table_rom.py <rommgr.cpp> <Resources/roms.json>"""
import re, sys, json
t = open(sys.argv[1], encoding='latin1').read(); L = []
for m in re.finditer(r'\{\s*_T\("([^"]+)"\),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*_T\("([^"]*)"\),\s*(\d+),\s*(\d+),[^{}]*?(ROMTYPE_\w+)[^{}]*?\n\s*(0x[0-9a-fA-F]{8})', t):
    nom, v, r, sv, sr, mod, taille, ident, typ, crc = m.groups()
    if crc.lower() == '0xffffffff' or typ not in ('ROMTYPE_KICK', 'ROMTYPE_KICKCD32', 'ROMTYPE_EXTCD32', 'ROMTYPE_EXTCDTV', 'ROMTYPE_CD32'): continue
    L.append(dict(crc=int(crc, 16), nom=nom.replace('KS ROM ', 'Kickstart ').replace(' v', ' '), version=f'{v}.{r}', modeles=[x for x in mod.replace('\\0', ' ').split()], octets=int(taille), type=typ[8:]))
json.dump(L, open(sys.argv[2], 'w'), ensure_ascii=False, indent=0); print(len(L), 'ROM ;', sorted({x['type'] for x in L}), [x['nom'] for x in L][:5])
