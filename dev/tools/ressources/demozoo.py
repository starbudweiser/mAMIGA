"""Réduit l'export public de Demozoo aux productions Amiga. Usage : demozoo.py <export.sql.gz> <Resources/demozoo.json.gz>"""
import gzip, json, sys, collections, re
AM = {'5', '6', '26'}                      # OCS/ECS, AGA, PPC/RTG
T = {k: [] for k in ('productions_production_platforms', 'productions_production_types', 'productions_production_author_nicks', 'demoscene_nick', 'productions_productionlink', 'productions_screenshot', 'productions_productiontype')}
prod, ids, plat = {}, set(), {}
N = {'\\N': ''}
def val(x): return '' if x == '\\N' else x.replace('\\t', ' ').replace('\\n', ' ').replace('\\r', '').replace('\\\\', '\\')
passes = 2
pouet, votes = {}, {}
nick, auteurs, types, noms, liens, images = {}, collections.defaultdict(list), collections.defaultdict(list), {}, collections.defaultdict(list), {}
for p in range(passes):
    t = None
    with gzip.open(sys.argv[1], 'rt', encoding='utf8', errors='replace') as f:
        for l in f:
            if t is None:
                if l.startswith('COPY public.'):
                    t = l[12:].split(' ', 1)[0]; col = l[l.index('(') + 1:l.index(')')].replace('"', '').split(', ')
                continue
            if l.startswith('\\.'): t = None; continue
            c = l.rstrip('\n').split('\t')
            if p == 0:
                if t == 'productions_production_platforms' and c[2] in AM: ids.add(c[1]); plat[c[1]] = c[2]
                elif t == 'productions_productiontype': noms[c[0]] = c[1]
                elif t == 'demoscene_nick': nick[c[0]] = val(c[2])
                continue
            if t == 'productions_production' and c[0] in ids:
                d = dict(zip(col, c)); prod[c[0]] = (val(d['title']), d['release_date_date'][:4] if d['release_date_date'] != '\\N' else '', d['supertype'])
            elif t == 'productions_production_author_nicks' and c[1] in ids: auteurs[c[1]].append(nick.get(c[2], ''))
            elif t == 'productions_production_types' and c[1] in ids: types[c[1]].append(noms.get(c[2], ''))
            elif t == 'productions_productionlink' and c[3] in ids and c[4] == 't': liens[c[3]].append((c[1], val(c[2])))
            elif t == 'productions_productionlink' and c[3] in ids and c[1] == 'PouetProduction': pouet[c[3]] = c[2]
            elif t == 'pouet_production': d = dict(zip(col, c)); votes[c[1]] = int(d['vote_up_count'] if d['vote_up_count'] != '\\N' else 0)
            elif t == 'productions_screenshot' and c[1] in ids and c[1] not in images: images[c[1]] = val(dict(zip(col, c))['standard_url'])
def url(k, v):
    if k == 'SceneOrgFile': return 'https://files.scene.org/get' + (v if v.startswith('/') else '/' + v)
    if k == 'AmigascneFile': return 'https://ftp.amigascne.org/pub/amiga' + v
    if k == 'UntergrundFile': return 'https://ftp.untergrund.net' + v
    if k == 'BaseUrl' and v.startswith('http'): return re.sub('^http:', 'https:', v)
    return ''
print('classes de liens :', collections.Counter(k for l in liens.values() for k, _ in l).most_common(12))
def genre(ty, sup):
    if sup == 'music': return 'musique'
    if sup == 'graphics': return 'image'
    s = ' '.join(ty)
    return 'jeu' if 'Game' in s else 'programme' if 'Tool' in s or 'Docsdisk' in s else 'demo'
S = []; ordre = ('AmigascneFile', 'SceneOrgFile', 'BaseUrl', 'UntergrundFile')
bon = re.compile(r'\.(lha|lzh|zip|dms|adf|adz|exe|mod|7z|rar|gz|xm|med)$', re.I)
for i, (titre, an, sup) in prod.items():
    l = [(ordre.index(k) if k in ordre else 9, url(k, v)) for k, v in liens[i]]
    l = sorted((o, u) for o, u in l if u and bon.search(u.split('?')[0]))
    u = l[0][1] if l else ''
    if not u and i not in images and sup != 'production': continue
    im = images.get(i, '')
    S.append([int(i), titre, ' & '.join(x for x in auteurs[i] if x)[:80], genre(types[i], sup), ', '.join(types[i])[:40], int(an or 0), {'5': 0, '6': 1, '26': 2}[plat[i]], u, im, votes.get(pouet.get(i, ''), 0)])
S.sort()
with gzip.GzipFile(sys.argv[2], 'wb', 9, mtime=0) as f: f.write(json.dumps(S, ensure_ascii=False, separators=(',', ':')).encode())
import os
print(len(S), 'fiches,', sum(1 for x in S if x[7]), 'téléchargeables,', sum(1 for x in S if x[8]), 'avec image,', os.path.getsize(sys.argv[2]) >> 10, 'Ko', collections.Counter(x[3] for x in S)); print(S[1000], S[5000])
