"""Planche de contrôle d'un stress test : la dernière image de chaque titre avec son verdict. Usage : stress_planche.py <dossier du test> <sortie.png> [début] [nombre] [filtre d'état ou de motif]"""
import os, sys
from PIL import Image, ImageDraw
d, sortie = sys.argv[1:3]; debut, n = (int(sys.argv[3]) if len(sys.argv) > 3 else 0), (int(sys.argv[4]) if len(sys.argv) > 4 else 64); filtre = sys.argv[5] if len(sys.argv) > 5 else ''
l = [x.rstrip('\n').split('\t') for x in open(d + '/releve.tsv', encoding='utf-8')]
l = [x for x in {x[0]: x for x in l}.values() if not filtre or filtre in (x[1], x[2])][debut:debut + n]; W, H = 236, 200
im = {}; [im.setdefault(f[:16], []).append(f) for f in os.listdir(d + '/captures')]
s = Image.new('RGB', (W * 8, H * max(1, (len(l) + 7) // 8)), (30, 30, 34)); t = ImageDraw.Draw(s)
for k, x in enumerate(l):
    voulu = f"{x[0]}-{x[3]}-{'aros' if x[4] == 'aros' else 'rom'}"; c = [f for f in im.get(x[0], []) if f.startswith(voulu)] or im.get(x[0], []); X, Y = k % 8 * W, k // 8 * H
    if c: i = Image.open(f'{d}/captures/{c[0]}'); i.thumbnail((W - 6, H - 30)); s.paste(i, (X + 3, Y + 2))
    t.text((X + 4, Y + H - 27), f"{k} {x[6].split('!')[-1][:36]}".encode('latin1', 'replace').decode('latin1'), fill=(255, 255, 255)); t.text((X + 4, Y + H - 14), f'{x[1]} {x[2]} {x[3]} {"aros" if x[4] == "aros" else ""} {x[5]}s', fill=(120, 220, 140) if x[1] == 'verifie' else (255, 140, 120))
s.save(sortie)
