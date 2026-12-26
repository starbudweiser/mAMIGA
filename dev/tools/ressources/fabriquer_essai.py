"""Fabrique un dossier d'essai (contenus factices, plus les ROM AROS libres). Usage : fabriquer_essai.py <dossier neuf> <roms Amiberry>"""
import sys, os, io, zipfile, gzip, shutil
d, r = sys.argv[1:3]; os.makedirs(d)
adf = lambda n: (b'DOS\0' + bytes([n]) * 512).ljust(901120, b'\0')
def z(*m, c=zipfile.ZIP_DEFLATED):
    o = io.BytesIO()
    with zipfile.ZipFile(o, 'w', c) as h:
        for n, b in m: h.writestr(n, b)
    return o.getvalue()
def w(p, b):
    p = os.path.join(d, p); os.makedirs(os.path.dirname(p), exist_ok=True); open(p, 'wb').write(b)
S = zipfile.ZIP_STORED
w('Jeux/A/Essai (1990)(Disk 1 of 2).adf', adf(1)); w('Jeux/A/Essai (1990)(Disk 2 of 2).adf', adf(2))
w('Jeux/B/imbrique.zip', z(('lot/interne.zip', z(('Profond.adf', adf(3)), c=S)), c=S)); w('Jeux/B/compresse.adf.gz', gzip.compress(adf(4), mtime=0))
w('Jeux/copie.zip', z(('Essai.adf', adf(1)), c=S)); w('Jeux/WHD/Titre.zip', z(('Titre/Titre.Slave', b'x'), ('Titre/data', b'y')))
w('vrac/rom.zip', z(('aros-rom.bin', open(r + '/aros-rom.bin', 'rb').read()))); w('vrac/sans_extension', adf(5)); w('Disques/Systeme.hdf', b'RDSK' + bytes(4 << 20))
w('vrac/abime.zip', b'PK\3\4abc'); w('vrac/bombe.zip', z(('x.adf', bytes(300 << 20)))); w('vrac/lisezmoi.txt', b'bonjour'); w('Jeux/été à Noël.adf', adf(6))
b = adf(7)
for i in range(6): b = z((f'n{i}.zip' if i else 'a.adf', b), c=S)
w('vrac/poupees.zip', b); os.symlink('/', os.path.join(d, 'boucle'))
