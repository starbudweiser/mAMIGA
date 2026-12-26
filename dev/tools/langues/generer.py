"""Fabrique Resources/Langues/*.json depuis textes.txt et vérifie que chaque clé employée existe. Usage : generer.py <projet>"""
import sys, json, re, glob
P = sys.argv[1]; T = {c: {} for c in ('fr', 'en', 'es', 'it')}
for n, l in enumerate(open(P + '/dev/tools/langues/textes.txt', encoding='utf-8'), 1):
    if not l.strip(): continue
    c = l.rstrip('\n').split('|'); assert len(c) == 5, (n, l); assert c[0] not in T['fr'], c[0]
    for k, v in zip(T, c[1:]): T[k][c[0]] = v.replace("'", '’')
for k, t in T.items(): json.dump(t, open(f'{P}/Resources/Langues/{k}.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1, sort_keys=True)
s = ''.join(open(f, encoding='utf-8').read() for f in glob.glob(P + '/Sources/**/*.swift', recursive=True) if '/Commun/' not in f and 'Essai' not in f)
mots = set(re.findall(r'"([a-zA-Z0-9.]+)"', s)); directes = set(re.findall(r'\b(?:L|inter|entete|l|bouton|ErreurAmiga|e)\("([a-zA-Z0-9.]+)"', s))
print('absentes :', sorted(directes - set(T['fr']))); print('inutilisées :', sorted(k for k in T['fr'] if k not in mots and k.split('.')[0] not in ('genre', 'un', 'mach', 'motif', 'src', 'ong', 'theme', 'rendu', 'port', 'acc', 'disk', 'aros', 'os32', 'af', 'amikit')))
print(len(T['fr']), 'textes')
