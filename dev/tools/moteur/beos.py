"""Fabrique bureau.zip : le style « façon BeOS » posé sur Magellan, et les pointeurs de tous les bureaux AROS. Usage : beos.py <dossier Resources> <dossier de sortie>
Tous les dessins sont faits ici : aucune image de BeOS ni d'Aminet n'est reprise. Les petites pièces manquantes du thème viennent d'AROSDefault (AROS, licence APL)."""
import io, os, struct, sys, zipfile, zlib
from PIL import Image, ImageDraw
R, D = sys.argv[1:3]; aros = zipfile.ZipFile(f'{R}/aros-systeme.zip'); mag = zipfile.ZipFile(f'{R}/magellan.zip')
T = 'Prefs/Presets/Themes/AROSDefault/'; N = 'Prefs/Presets/Themes/BeOS/'
JAUNE, JAUNE_C, JAUNE_F = (255, 203, 0), (255, 235, 120), (190, 140, 0)
GRIS, CLAIR, OMBRE, TRAIT = (216, 216, 216), (250, 250, 250), (152, 152, 152), (90, 90, 90)
BLEU = (51, 102, 152); S = {}

def png(i): b = io.BytesIO(); i.save(b, 'PNG', optimize=True); return b.getvalue()
def neuf(l, h, c=(0, 0, 0, 0)): return Image.new('RGBA', (l, h), c)
def relief(d, x0, y0, x1, y1, clair, sombre): d.line([(x0, y1), (x0, y0), (x1, y0)], fill=clair); d.line([(x1, y0), (x1, y1), (x0, y1)], fill=sombre)

# --- Fenêtres : un onglet jaune (gris au repos) sur une bande grise. La barre reste opaque : AROS fige la découpe des fenêtres avant de connaître leur titre.
H, ONGLET = 25, 21
def barre(actif):
    fond, c, f = (JAUNE, JAUNE_C, JAUNE_F) if actif else ((232, 232, 232), CLAIR, (176, 176, 176))
    i = neuf(300, H, (176, 176, 176, 255)); p = i.load()
    for x in range(300): p[x, 0] = TRAIT + (255,); p[x, 1] = (206, 206, 206, 255)
    def onglet(x): 
        p[x, 0] = TRAIT + (255,); p[x, 1] = c + (255,)
        for y in range(2, ONGLET): p[x, y] = tuple(round(a + (b - a) * (y - 2) / 40) for a, b in zip(fond, f)) + (255,)
    for x in [*range(0, 84), *range(240, 280), *range(290, 300)]: onglet(x)
    for y in range(ONGLET):
        for x in (0, 83, 299): p[x, y] = TRAIT + (255,)
        if y: p[1, y] = c + (255,); p[82, y] = p[298, y] = f + (255,)
    for x in range(300):  # Le haut du cadre court sous l'onglet et reste seul visible ailleurs.
        for y, v in zip(range(ONGLET, H), (TRAIT, CLAIR, GRIS, GRIS)): p[x, y] = v + (255,)
        if x < 84 or 240 <= x < 280 or x >= 290: p[x, ONGLET] = fond + (255,)
    for x in (0, 289, 299):
        for y in range(ONGLET if x != 289 else 0, H): p[x, y] = TRAIT + (255,)
    return i
def bouton(l, h, dessin, etat):
    """Carré en relief façon BeOS. état : 0 normal, 1 enfoncé, 2 fenêtre au repos."""
    i = neuf(l, h); d = ImageDraw.Draw(i); dessin(d, etat); return i
def carre(d, x, y, n, etat):
    a, c, f = ((236, 236, 236), CLAIR, (150, 150, 150)) if etat >= 2 else (JAUNE, (255, 245, 190), (170, 122, 0))
    if etat % 2: c, f = f, c
    for k in range(n): d.line([(x, y + k), (x + n - 1, y + k)], fill=tuple(round(p + (q - p) * k / n) for p, q in zip(c, a)))
    d.rectangle([x, y, x + n - 1, y + n - 1], outline=f); relief(d, x + 1, y + 1, x + n - 2, y + n - 2, c, a)
def fermer(d, e): carre(d, 7, 4, 13, e)
def agrandir(d, e): carre(d, 9, 8, 10, e); carre(d, 6, 4, 8, e)
def dessous(d, e): carre(d, 6, 4, 9, e); carre(d, 11, 9, 8, e)
def iconifier(d, e): carre(d, 9, 9, 12, e); d.line([(11, 18), (18, 18)], fill=TRAIT)
for nom, l, h, f in [('WinClose', 26, 23, fermer), ('WinZoom', 26, 22, agrandir), ('WinDepth', 26, 22, dessous), ('WinIconify', 32, 25, iconifier)]:
    for e in range(4): S[f'images/16pt/{nom}.mf{e}'] = bouton(l, h, f, e)
S['images/16pt/WinBar.mf0'], S['images/16pt/WinBar.mf1'] = barre(True), barre(False)
for e in (0, 1): S[f'images/16pt/WinBorder.mf{e}'] = Image.new('RGB', (500, 200), GRIS)
def ecran():
    i = Image.new('RGB', (1600, 20), GRIS); d = ImageDraw.Draw(i); d.line([(0, 0), (1599, 0)], fill=CLAIR); d.line([(0, 19), (1599, 19)], fill=TRAIT); d.line([(0, 18), (1599, 18)], fill=OMBRE); return i
S['images/16pt/ScrBar.mbr'] = ecran()
def curseur(e, vertical):
    i = neuf(13, 140); d = ImageDraw.Draw(i); a = (186, 186, 200) if e else (222, 222, 222)
    d.rectangle([0, 0, 12, 139], fill=a, outline=TRAIT); relief(d, 1, 1, 11, 138, CLAIR, OMBRE)
    for y in (65, 69, 73): d.line([(4, y), (8, y)], fill=OMBRE); d.line([(4, y + 1), (8, y + 1)], fill=CLAIR)
    return i if vertical else i.transpose(Image.Transpose.TRANSPOSE)
def rail(vertical):
    i = neuf(13, 296, (176, 176, 176, 255)); d = ImageDraw.Draw(i); d.rectangle([0, 0, 12, 295], outline=(130, 130, 130)); d.line([(1, 1), (1, 294)], fill=(158, 158, 158)); return i if vertical else i.transpose(Image.Transpose.TRANSPOSE)
for e in (0, 1, 2): S[f'images/16pt/PropKnobVert.mf{e}'] = curseur(e, True); S[f'images/16pt/PropKnobHoriz.mf{e}'] = curseur(e, False)
for e in (0, 1): S[f'images/16pt/PropBackVert.mf{e}'] = rail(True); S[f'images/16pt/PropBackHoriz.mf{e}'] = rail(False)
def menu():
    i = neuf(71, 71, GRIS + (255,)); d = ImageDraw.Draw(i); d.rectangle([0, 0, 70, 70], outline=TRAIT); relief(d, 1, 1, 69, 69, CLAIR, OMBRE); return i
S['images/16pt/MenuBack.mbr'] = menu()

config = aros.read(T + 'system/Config').decode('latin1')
def regle(cle, v):
    global config; l = config.split('\n'); k = [i for i, x in enumerate(l) if x.split('=')[0].strip() == cle]; assert len(k) == 1, cle
    l[k[0]] = f'{cle:<20}= {v}'; config = '\n'.join(l)
config = config.replace('AROS Default theme', 'BeOS look, drawn for mAMIGA')
for cle, v in dict(BaseColors='0x00d8d8d8 0x00d8d8d8', ActivatedGradient='0xd8d8d8 0xd8d8d8 0', DeactivatedGradient='0xd8d8d8 0xd8d8d8 0', BarRounded='No', FillTitleBar='No', BarPre='0 5', BarPreGadget='0 5', BarLGadgetFill='7 8', BarJoinGB='15 8', BarLFill='15 8', BarJoinBT='15 8', BarTitleFill='15 8',
    BarJoinTB='76 8', BarRFill='100 8', BarJoinBG='110 8', BarRGadgetFill='250 8', BarPostGadget='295 5', BarPost='285 5').items(): regle(cle, v)

# --- Icônes en perspective isométrique, dessinées quatre fois plus grand puis réduites.
E = 4; C = 48
class Dessin:
    def __init__(s): s.i = neuf(C * E, C * E); s.d = ImageDraw.Draw(s.i)
    def p(s, x, y, z=0): return ((24 + (x - y) * .87) * E, (30 + (x + y) * .5 - z) * E)
    def face(s, pts, c): q = [s.p(*a) for a in pts]; s.d.polygon(q, fill=c); s.d.line(q + [q[0]], fill=(30, 30, 40), width=E, joint='curve')
    def boite(s, x, y, z, l, p, h, c):
        t = lambda k: tuple(min(255, round(v * k)) for v in c)
        s.face([(x, y + p, z), (x + l, y + p, z), (x + l, y + p, z + h), (x, y + p, z + h)], t(.82))
        s.face([(x + l, y, z), (x + l, y + p, z), (x + l, y + p, z + h), (x + l, y, z + h)], t(.6))
        s.face([(x, y, z + h), (x + l, y, z + h), (x + l, y + p, z + h), (x, y + p, z + h)], t(1.12))
    def rond(s, x, y, z, r, c, bord=(30, 30, 40)): a, b = s.p(x, y, z); s.d.ellipse([a - r * 1.23 * E, b - r * .71 * E, a + r * 1.23 * E, b + r * .71 * E], fill=c, outline=bord, width=E if bord else 0)
    def trait(s, a, b, c, w=1): s.d.line([s.p(*a), s.p(*b)], fill=c, width=round(w * E))
    def fini(s): return s.i.resize((C, C), Image.Resampling.LANCZOS)
def disque(v=(60, 200, 80)):
    s = Dessin(); s.boite(-13, -11, 0, 26, 22, 9, (150, 164, 190)); s.boite(-10, -8, 9, 20, 16, 1.5, (176, 188, 210)); s.rond(9, 11, 4.5, 1.3, v, None); s.trait((-9, 11, 5), (3, 11, 5), (60, 66, 84), 1.4); return s.fini()
def disquette():
    s = Dessin(); s.boite(-13, -13, 2, 26, 26, 3, (64, 96, 170)); s.face([(-6, -13, 5), (7, -13, 5), (7, -3, 5), (-6, -3, 5)], (205, 208, 214)); s.face([(-9, 1, 5), (9, 1, 5), (9, 12, 5), (-9, 12, 5)], (246, 246, 240)); [s.trait((-6, y, 5), (6, y, 5), (170, 90, 90), .7) for y in (4.5, 8)]; return s.fini()
def cd():
    s = Dessin(); s.boite(-14, -13, 0, 28, 26, 5, (170, 172, 180)); s.rond(0, 0, 6, 12, (214, 226, 240)); s.rond(0, 0, 6, 8.5, (186, 206, 236), None); s.rond(0, 0, 6, 5.5, (232, 214, 236), None); s.rond(0, 0, 6, 2.4, (120, 124, 134)); return s.fini()
def memoire():
    s = Dessin(); s.boite(-15, -9, 2, 30, 18, 2, (52, 140, 84)); [s.boite(x, -5, 4, 7, 10, 2.5, (62, 62, 72)) for x in (-12, -3.5, 5)]; [s.trait((x, 9, 3), (x, 9, 2), (240, 200, 70), 1.2) for x in range(-13, 15, 3)]; return s.fini()
def dossier(plein=False):
    s = Dessin(); s.boite(-14, -5, 0, 28, 3, 20, (226, 178, 84)); s.boite(-14, -5, 20, 11, 3, 3, (226, 178, 84))
    s.face([(-11, 0, 3), (13, 0, 3), (13, 0, 21), (-11, 0, 21)], (250, 250, 246)); s.boite(-14, 2, 0, 28, 4, 16, (248, 206, 110)); return s.fini()
def programme():
    s = Dessin(); s.boite(-12, -12, 0, 12, 12, 12, (238, 196, 40)); s.boite(1, -12, 0, 12, 12, 12, (70, 120, 210)); s.boite(-12, 1, 0, 12, 12, 12, (214, 62, 52)); s.boite(1, 1, 0, 12, 12, 7, (90, 180, 90)); return s.fini()
def feuille(quoi=None):
    s = Dessin(); s.face([(-10, -14, 1), (12, -14, 1), (12, 14, 1), (-10, 14, 1)], (205, 205, 205)); s.face([(-12, -14, 3), (10, -14, 3), (10, 14, 3), (-12, 14, 3)], (252, 252, 248))
    if quoi == 'image': s.face([(-9, -11, 3), (7, -11, 3), (7, 4, 3), (-9, 4, 3)], (126, 184, 232)); s.d.polygon([s.p(-9, 4, 3), s.p(-3, -5, 3), s.p(2, 1, 3), s.p(4, -2, 3), s.p(7, 4, 3)], fill=(80, 160, 84)); s.rond(3, -8, 3, 1.8, (255, 214, 60), None)
    elif quoi == 'son': s.rond(-5, 6, 4, 3.4, (40, 60, 150)); a, b = s.p(-5, 6, 4); s.d.line([(a + 3.5 * E, b), (a + 3.5 * E, b - 17 * E), (a + 11 * E, b - 13 * E)], fill=(40, 60, 150), width=2 * E)
    else: [s.trait((-8, y, 3), (6 if k % 3 else 1, y, 3), (110, 116, 140), 1) for k, y in enumerate(range(-10, 12, 4))]
    return s.fini()
def carton():
    s = Dessin(); s.boite(-12, -12, 0, 24, 24, 16, (206, 160, 104)); s.face([(-3, -12, 16.2), (3, -12, 16.2), (3, 12, 16.2), (-3, 12, 16.2)], (236, 208, 160)); s.face([(-3, 12, 16), (3, 12, 16), (3, 12, 10), (-3, 12, 10)], (220, 190, 140)); return s.fini()
def corbeille():
    s = Dessin(); d = s.d; f = lambda *v: [round(x * E) for x in v]
    d.polygon(f(10, 14, 38, 14, 34, 41, 14, 41), fill=(150, 158, 172)); d.pieslice(f(14, 36, 34, 46), 0, 180, fill=(150, 158, 172)); d.line(f(10, 14, 14, 41), fill=(30, 30, 40), width=E); d.line(f(38, 14, 34, 41), fill=(30, 30, 40), width=E); d.arc(f(14, 36, 34, 46), 0, 180, fill=(30, 30, 40), width=E)
    [d.line(f(x, 19, 24 + (x - 24) * .72, 43), fill=(104, 112, 128), width=E) for x in (16, 21, 27, 32)]; d.ellipse(f(9, 8, 39, 20), fill=(196, 202, 212), outline=(30, 30, 40), width=E); d.ellipse(f(12, 10, 36, 18), fill=(84, 90, 104)); return s.fini()
ICONES = {disque: ['Disk', 'Harddisk', 'FFSHarddisk', 'NDOSHarddisk', 'BusyHarddisk', 'FATHarddisk', 'SFSDisk', 'PFSDisk', 'USB', 'MSD'], disquette: ['FFSDisk', 'FATDisk', 'NDOSDisk', 'BusyDisk', 'KickDisk'], cd: ['CDROM', 'DVD', 'BusyCDROM', 'NDOSCDROM'], memoire: ['RAM', 'RAD'],
    dossier: ['Drawer', 'Home', 'UserHome'], programme: ['Tool'], feuille: ['Project', 'Text', 'Document', 'ReadMe', 'HTML', 'Legal', 'PDF'], carton: ['Archive', 'LHA', 'Installer'], corbeille: ['Trashcan'],
    (lambda: feuille('image')): ['Picture', 'PSD', 'XCF', 'ANIM', 'GIFAnim', 'Movie'], (lambda: feuille('son')): ['Sound', 'Music', 'MP3', 'FLAC', 'Instrument', 'M3U']}
# Magellan pour Amiga ne montre que l'image classique, en crayons de l'écran : 8 couleurs sûres, 0 à 3 et les 4 dernières.
PALETTE = [(216, 216, 216), (0, 0, 0), (255, 255, 255), (102, 152, 203), (140, 140, 140), (255, 203, 0), (210, 60, 50), (168, 110, 40)]
CRAYONS = [0, 1, 2, 3, 252, 253, 254, 255]
def tramer(i):
    """Chaque pixel devient un crayon, ou un damier de deux crayons proches."""
    ecart = lambda a, b: sum(k * (x - y) ** 2 for k, x, y in zip((3, 5, 2), a, b)); memo = {}
    def choix(c):
        l = [(ecart(c, p), n, n) for n, p in enumerate(PALETTE)]
        l += [(ecart(c, tuple((x + y) // 2 for x, y in zip(PALETTE[m], PALETTE[n]))) + ecart(PALETTE[m], PALETTE[n]) * .06, m, n) for m in range(8) for n in range(m)]
        return min(l)[1:]
    p = i.load(); s = []
    for y in range(C):
        for x in range(C):
            *c, a = p[x, y]; c = tuple(c); s.append(0 if a < 128 else CRAYONS[memo.setdefault(c, choix(c))[(x + y) & 1]])
    return s
def icone(i, b):
    """Le type, le programme associé et les arguments sont ceux de l'icône d'AROS : seule l'image change."""
    u = lambda o, f='>I': struct.unpack_from(f, b, o)[0]; assert u(0, '>H') == 0xE310
    o = d = 78 + (56 if u(66) else 0)
    for g in (22, 26):
        if u(g): l, h, p = struct.unpack_from('>HHH', b, o + 4); o += 20 + ((l + 15) // 16 * 2 * h * p if u(o + 10) else 0)
    f = o
    if u(50): o += 4 + u(o)
    if u(54):
        n = u(o) // 4 - 1; o += 4
        for _ in range(n): o += 4 + u(o)
    if u(66) and u(44) & 255: o += 6  # Suite de la fenêtre du tiroir, depuis le système 2.0.
    t = bytearray(b[:d]); struct.pack_into('>HHH', t, 12, C, C + 1, 4); struct.pack_into('>II', t, 22, 1, 0); q = tramer(i); corps = bytearray()
    for p in range(8):
        for y in range(C):
            for x in range(0, C, 8): corps.append(sum((q[y * C + x + k] >> p & 1) << (7 - k) for k in range(8)))
    return bytes(t) + struct.pack('>HHHHHIBBI', 0, 0, C, C, 8, 1, 255, 0, 0) + bytes(corps) + b[f:o]
def palette():
    """Réglage Palette d'AROS. L'indice -1 arrête la lecture."""
    c = b''.join(struct.pack('>hHHH', n, *(v * 257 for v in p)) for n, p in enumerate(PALETTE)) + struct.pack('>hHHH', -1, 0, 0, 0) * 24
    crayons = struct.pack('>32H', *([1, 0, 1, 2, 1, 3, 1, 0, 2, 1, 2, 1, 2, 1] + [0xffff] * 18)); d = bytes(16) + crayons * 2 + c
    p = b'PREFPRHD' + struct.pack('>I', 6) + bytes(6) + b'PALT' + struct.pack('>I', len(d)) + d; return b'FORM' + struct.pack('>I', len(p)) + p
Z = {'palette.prefs': palette()}
noms = set(aros.namelist())
for f, l in ICONES.items():
    i = f()
    for n in l:
        a = f'Prefs/Env-Archive/SYS/def_{n}.info'
        if a in noms: Z[f'Icones/def_{n}.info'] = icone(i, aros.read(a))

# --- Magellan : fond bleu uni, bureau dégagé et menu en haut à droite, comme la Deskbar.
def ilbm(i):
    """Image IFF 8 bits non compressée."""
    q = i.convert('RGB').quantize(64, dither=Image.Dither.NONE); l, h = q.size; pal = bytes((q.getpalette() + [0] * 768)[:768]); px = q.load(); corps = bytearray(); w = (l + 15) // 16 * 2
    for y in range(h):
        for p in range(8):
            r = bytearray(w)
            for x in range(l):
                if px[x, y] >> p & 1: r[x >> 3] |= 128 >> (x & 7)
            corps += r
    c = lambda n, d: n + struct.pack('>I', len(d)) + d + b'\0' * (len(d) & 1)
    d = b'ILBM' + c(b'BMHD', struct.pack('>HHhhBBBBHBBHH', l, h, 0, 0, 8, 0, 0, 0, 0, 1, 1, l, h)) + c(b'CMAP', pal) + c(b'BODY', bytes(corps)); return b'FORM' + struct.pack('>I', len(d)) + d
def morceaux(b):
    o = 12; l = []
    while o < len(b): n = struct.unpack_from('>I', b, o + 4)[0]; l.append((b[o:o + 4], b[o + 8:o + 8 + n])); o += 8 + n + (n & 1)
    return l
def forme(l): d = b'EPUS' + b''.join(n + struct.pack('>I', len(x)) + x + b'\0' * (len(x) & 1) for n, x in l); return b'FORM' + struct.pack('>I', len(d)) + d
def fond(b):
    b = bytearray(b); assert len(b) == 4834; pic, drap = 2210, 3234; assert b[pic:pic + 1024] == bytes(1024) and struct.unpack_from('>4H', b, drap) == (16,) * 4, 'environnement de Magellan inattendu'
    n = b'DOpus5:Images/bleu.iff'; b[pic:pic + len(n)] = n; o = struct.unpack_from('>H', b, 1128)[0] & ~(1 | 1 << 8); struct.pack_into('>H', b, 1128, o)
    for n, c in enumerate(PALETTE[:3:-1]): struct.pack_into('>3I', b, 12 + 4 * (1 + 3 * (8 + n)), *(v * 0x01010101 for v in c))  # Magellan pose lui-même les 4 derniers crayons, à l'envers.
    k = 2100; assert b[1508:1523] == b'DOpus5:Desktop/' and b[k:k + 6] == bytes.fromhex('00ea00000000') and b[k + 18:k + 22] == bytes((2, 0, 3, 0)), 'environnement de Magellan inattendu'
    b[k + 18:k + 22] = bytes((1, 0, 3, 0)); b[304:308] = bytes((1, 253, 2, 252)); drapeaux = 0
    for col in (1, 7): struct.pack_into('>3I', b, 632 + col * 24, *(v * 0x01010101 for v in (24, 66, 130))); drapeaux |= 1 << col  # Tiroirs et volumes en bleu foncé.
    struct.pack_into('>I', b, 1016, drapeaux); return bytes(b)
base = [x for x in morceaux(mag.read('DOpus5/Environment/default')) if x[0] not in (b'LSTR', b'BANK')]
base = [(n, fond(x) if n == b'ENVR' else x) for n, x in base]
LM, HM = 104, 26  # mAMIGA corrige la position horizontale selon la largeur de l'écran.
base.append((b'STRT', struct.pack('>5I', 0, 0, 0x80000000, 0x80000000, 0) + struct.pack('>4h', 1280 - LM, 20, LM, HM) + b'DOpus5:Buttons/Deskbar\0'))
def etiquette():
    i = Image.new('RGB', (LM, HM), GRIS); d = ImageDraw.Draw(i); d.rectangle([0, 0, LM - 1, HM - 1], outline=TRAIT); relief(d, 1, 1, LM - 2, HM - 2, CLAIR, OMBRE)
    g = Image.new('RGB', (72, 72), GRIS); b = ImageDraw.Draw(g); b.ellipse([4, 4, 68, 68], fill=(250, 250, 250), outline=(60, 60, 60), width=3); m = Image.new('L', (72, 72)); ImageDraw.Draw(m).ellipse([6, 6, 66, 66], fill=255); r = Image.new('RGB', (72, 72), (250, 250, 250)); q = ImageDraw.Draw(r)
    for y in range(4):
        for x in range(4):
            if (x + y) % 2: q.polygon([(6 + x * 16 + y * 3, 4 + y * 17), (22 + x * 16 + y * 3, 4 + y * 17), (25 + x * 16 + y * 3, 21 + y * 17), (9 + x * 16 + y * 3, 21 + y * 17)], fill=(214, 34, 34))
    g.paste(r, (0, 0), m); i.paste(g.resize((18, 18), Image.Resampling.LANCZOS), (7, 4))
    L = {'A': ['01110', '10001', '10001', '11111', '10001', '10001', '10001'], 'm': ['00000', '00000', '11010', '10101', '10101', '10101', '10101'], 'i': ['1', '0', '1', '1', '1', '1', '1'], 'g': ['0000', '0000', '0111', '1001', '1001', '0111', '0001', '0110'], 'a': ['0000', '0000', '0110', '0001', '0111', '1001', '0111']}
    x = 32
    for c in 'Amiga':
        for y, r in enumerate(L[c]):
            for k, v in enumerate(r):
                if v == '1': d.rectangle([x + k * 2, 6 + y * 2, x + k * 2 + 1, 7 + y * 2], fill=(20, 20, 20))
        x += len(L[c][0]) * 2 + 3
    return i
MENU = [('System', 'SYS:'), ('RAM', 'RAM:'), None, ('Prefs', 'SYS:Prefs'), ('Tools', 'SYS:Tools'), ('Utilities', 'SYS:Utilities'), ('Demos', 'SYS:Demos'), None, ('Editor', '!SYS:Tools/Editor'), ('Calculator', '!SYS:Tools/Calculator'), ('Clock', '!SYS:Utilities/Clock'), ('Shell', '!SYS:System/CLI')]
def fonction(cmd=None, genre=0): return (b'FUNC', struct.pack('>IIIHHHHH', 0, 4, 0, 0xffff, 0, 0, 0xffff, 0) + (cmd.encode() + b'\0' + struct.pack('>H', genre) if cmd else b''))
def deskbar():
    bt = bytearray(morceaux(mag.read('DOpus5/Buttons/User Menu'))[0][1]); bt[:32] = b'Deskbar'.ljust(32, b'\0'); struct.pack_into('>4h', bt, 32, 1280 - LM, 20, LM, HM); struct.pack_into('>I', bt, 128, 8 | 16)
    st = bytes(40) + b'DOpus5:Images/deskbar.iff'.ljust(256, b'\0') + struct.pack('>IhhhH', 1 << 8, 1, 1, 2, 0) + bytes(32 + 80 + 2); l = [(b'BTNW', bytes(bt)), (b'STRT', st)]
    for m in MENU:
        nom, cmd = m or ('---', None); l.append((b'BUTN', struct.pack('>BBIHHI', 1, 0, 1 << 4 | 1 << 6, 1, 0, 0) + nom.encode() + b'\0\0\x01\0'))
        l.append(fonction() if not cmd else fonction('Run <NIL: >NIL: ' + cmd[1:], 1) if cmd[0] == '!' else fonction(f'ScanDir {cmd} NEW'))
    return forme(l)
Z['DOpus5/Environment/default'] = Z['DOpus5/Environment/workbench'] = forme(base); Z['DOpus5/Buttons/Deskbar'] = deskbar()
Z['DOpus5/Images/bleu.iff'] = ilbm(Image.new('RGB', (64, 64), BLEU)); Z['DOpus5/Images/deskbar.iff'] = ilbm(etiquette())

for n in noms:
    if n.startswith(T) and not n.endswith('/'): Z['Theme/' + n[len(T):]] = aros.read(n)
for n, i in S.items(): Z['Theme/' + n] = png(i)
Z['Theme/system/Config'] = config.encode('latin1'); Z['Theme/system/Titlebar/mask'] = png(neuf(300, 50, (255, 255, 255, 255)).convert('P'))
# --- Pointeurs sans ombre : sur une carte graphique, l'ombre translucide d'AROS devient une tache noire.
def pointeur(l):
    i = neuf(len(l[0]), len(l)); i.putdata([{'#': (0, 0, 0, 255), 'o': (255, 255, 255, 255), '+': (140, 140, 140, 255)}.get(c, (0, 0, 0, 0)) for x in l for c in x]); return png(i)
FLECHE = ['#...........', '##..........', '#o#.........', '#oo#........', '#ooo#.......', '#oooo#......', '#ooooo#.....', '#oooooo#....', '#ooooooo#...', '#oooooooo#..', '#ooooooooo#.', '#oooooo#####', '#ooo#oo#....', '#oo##oo#....', '#o#..#oo#...', '##...#oo#...', '#.....#oo#..', '......#oo#..', '.......##...']
MONTRE = ['....#######....', '....#+++++#....', '...#########...', '..#ooooooooo#..', '.#ooooo#ooooo#.', '#oooooo#oooooo#', '#oooooo#oooooo#', '#oooooo#ooooo##', '#oooooo####oo##', '#ooooooooooooo#', '#ooooooooooooo#', '.#ooooooooooo#.', '..#ooooooooo#..', '...#########...', '....#+++++#....', '....#######....']
Z['Pointeurs/fleche.png'] = pointeur(FLECHE); Z['Pointeurs/montre.png'] = pointeur(MONTRE)
def pref(n, f, x, y): d = struct.pack('>HHIhh', n, 0xffff, 0, x, y) + f'SYS:Prefs/Presets/Pointers/mAMIGA/{f}'.encode() + b'\0'; return b'NPTR' + struct.pack('>I', len(d)) + d + b'\0' * (len(d) & 1)
d = b'PREFPRHD' + struct.pack('>I', 6) + bytes(6) + pref(0, 'fleche.png', 0, 0) + pref(1, 'montre.png', 0, 0); Z['pointer.prefs'] = b'FORM' + struct.pack('>I', len(d)) + d
os.makedirs(D, exist_ok=True)
with zipfile.ZipFile(f'{D}/bureau.zip', 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for n in sorted(Z): z.writestr(zipfile.ZipInfo(n, (2026, 12, 26, 0, 0, 0)), Z[n], zipfile.ZIP_DEFLATED)
print(len(Z), 'fichiers,', os.path.getsize(f'{D}/bureau.zip'), 'octets')
# Planche de contrôle.
pl = Image.new('RGB', (1000, 420), BLEU); x = 10
for f in ICONES: i = f(); q = tramer(i); j = neuf(C, C); j.putdata([PALETTE[CRAYONS.index(v)] + (255,) if v or i.getpixel((n % C, n // C))[3] > 127 else (0, 0, 0, 0) for n, v in enumerate(q)]); j = j.resize((96, 96), 0); pl.paste(j, (x % 980, 10 + x // 980 * 100), j); x += 98
y = 220
for n in ('WinBar.mf0', 'WinBar.mf1'): i = S['images/16pt/' + n]; i = i.resize((900, 75), 0); pl.paste(i, (10, y), i); y += 80
x = 10
for n in ('WinClose.mf0', 'WinZoom.mf0', 'WinDepth.mf0', 'WinIconify.mf0', 'WinClose.mf2'): i = S['images/16pt/' + n]; i = i.resize((i.width * 2, i.height * 2), 0); pl.paste(i, (x, y - 25 + 30), i); x += 70
i = etiquette(); pl.paste(i.resize((208, 52)), (500, y)); pl.save(f'{D}/planche.png')
