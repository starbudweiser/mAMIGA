"""Écrit un fichier ScreenMode.prefs d'AROS. Usage : ecran_prefs.py <sortie> <largeur> <hauteur> <bits> [identifiant]"""
import struct,sys
o,l,h,b=sys.argv[1],*map(int,sys.argv[2:5]);i=int(sys.argv[5],16) if len(sys.argv)>5 else 0xffffffff
c=struct.pack('>4I I 4H',0,0,0,0,i,l,h,b,1);p=b'PRHD'+struct.pack('>I6B',6,0,0,0,0,0,0)+b'SCRM'+struct.pack('>I',len(c))+c
open(o,'wb').write(b'FORM'+struct.pack('>I',4+len(p))+b'PREF'+p)
