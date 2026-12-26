"""Prototype d'analyse récursive d'un dossier de ressources Amiga. Lecture seule : ne déplace, ne renomme et n'extrait rien sur place.
Usage : analyser.py <dossier> <rommgr.cpp d'Amiberry>"""
import io, os, re, sys, time, zipfile, gzip, zlib, subprocess, json
PROF, MAXI, RATIO = 4, 2 << 30, 200          # profondeur d'archives, taille et taux de compression admis
def roms(src):
    """Table des ROM connues, lue dans le gestionnaire de ROM du moteur : (taille, crc) -> nom."""
    t = open(src, encoding='latin1').read(); T = {}
    for m in re.finditer(r'\{\s*_T\("([^"]+)"\)\s*,([^{}]*?)0x([0-9a-f]{8})\s*,\s*0x[0-9a-f]{8}', t, re.S | re.I):
        crc = int(m[3], 16)
        if crc != 0xffffffff: T.setdefault(crc, m[1])
    return T
def nature(tete, taille, nom):
    """Le contenu décide ; l'extension ne sert qu'en dernier recours."""
    e = nom.lower().rsplit('.', 1)[-1]
    if tete[:4] == b'PK\3\4': return 'zip'
    if tete[:2] == b'\x1f\x8b': return 'gzip'
    if tete[2:5] in (b'-lh', b'-lz') and tete[6:7] == b'-': return 'lha'
    if tete[:6] == b"7z\xbc\xaf'\x1c": return '7z'
    if tete[:4] == b'Rar!': return 'rar'
    if tete[:3] == b'LZX': return 'lzx'
    if tete[:4] == b'DMS!': return 'disquette DMS'
    if tete[:4] == b'CAPS': return 'disquette IPF'
    if tete[:8] == b'MComprHD': return 'disque CHD'
    if tete[:4] == b'RDSK': return 'disque dur'
    if tete[:8] in (b'UAE--ADF', b'UAE-1ADF'): return 'disquette'
    if taille in (901120, 1802240) and (tete[:3] == b'DOS' or e == 'adf'): return 'disquette'
    if tete[:3] == b'DOS' and taille > 1802240: return 'disque dur'
    if tete[32769:32774] == b'CD001': return 'CD'
    if taille in (262144, 524288, 1048576) and e in ('rom', 'bin', 'a500', 'a600', 'a1200', 'a4000', 'a3000'): return 'ROM ?'
    return {'cue': 'CD', 'adf': 'disquette', 'hdf': 'disque dur', 'uae': 'réglage', 'mod': 'musique'}.get(e)
class Analyse:
    def __init__(s, T): s.T, s.trouve, s.refus, s.vu = T, [], [], {}
    def ajoute(s, chemin, genre, titre, crc):
        double = s.vu.get(crc); s.vu.setdefault(crc, chemin)
        s.trouve.append(dict(chemin=chemin, genre=genre, titre=titre, double=double))
    def donnees(s, chemin, b, prof):
        g = nature(b[:32780], len(b), chemin); nom = re.split(r'[/!]', chemin)[-1]
        if g in ('zip', 'gzip', 'lha', '7z', 'rar', 'lzx'): return s.archive(chemin, b, g, prof)
        if g is None: return
        c = zlib.crc32(b)
        if c in s.T: return s.ajoute(chemin, 'ROM', s.T[c], c)
        if g == 'ROM ?': return s.ajoute(chemin, 'ROM inconnue', nom, c)
        s.ajoute(chemin, g, re.sub(r'\s*[\(\[].*|\.[^.]+$', '', nom), c)
    def archive(s, chemin, b, g, prof):
        if prof >= PROF: return s.refus.append((chemin, 'archives trop imbriquées'))
        try:
            if g == 'zip':
                z = zipfile.ZipFile(io.BytesIO(b))
                noms = [i for i in z.infolist() if not i.is_dir()]
                if any(re.search(r'\.slave$', i.filename, re.I) for i in noms): return s.ajoute(chemin, 'titre WHDLoad', re.split(r'[/!]', chemin)[-1].rsplit('.', 1)[0], zlib.crc32(b))
                if sum(i.file_size for i in noms) > MAXI or any(i.file_size > 1 << 20 and i.file_size / max(1, i.compress_size) > RATIO for i in noms): return s.refus.append((chemin, 'taille décompressée anormale'))
                for i in noms:
                    if i.filename.startswith('__MACOSX') or os.path.basename(i.filename).startswith('._'): continue
                    if i.flag_bits & 1: s.refus.append((chemin, 'protégée par mot de passe')); return
                    s.donnees(f'{chemin}!{i.filename}', z.read(i), prof + 1)
            elif g == 'gzip':
                o = zlib.decompressobj(31).decompress(b, 1 << 28); s.donnees(re.sub(r'\.gz$', '', chemin) if chemin.endswith('.gz') else chemin + '!contenu', o, prof + 1)
            else: s.ajoute(chemin, f'archive {g}', re.split(r'[/!]', chemin)[-1], zlib.crc32(b))
        except Exception as e: s.refus.append((chemin, f'illisible ({type(e).__name__})'))
    def dossier(s, d):
        for r, ds, fs in os.walk(d, followlinks=False):
            ds[:] = [x for x in ds if not x.startswith('.')]
            for f in fs:
                p = os.path.join(r, f)
                if f.startswith('.') or os.path.islink(p): continue
                n = os.path.getsize(p)
                with open(p, 'rb') as h: b = h.read(32780) if n > 1 << 28 else h.read()
                s.donnees(os.path.relpath(p, d), b, 0)
if __name__ == '__main__':
    T = roms(sys.argv[2]); a = Analyse(T); t = time.time(); a.dossier(sys.argv[1])
    print(f'{len(T)} ROM connues · {len(a.trouve)} éléments · {len(a.refus)} écartés · {time.time()-t:.2f} s')
    for x in a.trouve: print(f"  {x['genre']:<15} {x['titre'][:44]:<45} {x['chemin'][:70]}" + ('  = doublon' if x['double'] else ''))
    for c, m in a.refus: print('  ÉCARTÉ', c, ':', m)
