"""@Observable refuse « var a = 1, b = 2 » : une déclaration par variable. Usage : separer_variables.py fichier…"""
import re, sys
def couper(s):
    r, n, q, d = [], 0, False, 0
    for i, c in enumerate(s):
        if c == '"': q = not q
        if q: continue
        if c in '([{<': n += 1
        if c in ')]}>': n -= 1
        if c == ',' and n == 0: r.append(s[d:i].strip()); d = i + 1
    return r + [s[d:].strip()]
for p in sys.argv[1:]:
    out, dans = [], False
    for l in open(p):
        if '@Observable' in l: dans = True
        elif re.match(r'^(struct|enum|final|@MainActor|extension|})', l): dans = False
        m = re.match(r'^    ((?:@ObservationIgnored )?(?:private\(set\) |private )?var )(.*)$', l.rstrip('\n'))
        if dans and m and ' {' not in m[2] and '//' not in m[2] and ';' not in m[2]:
            v = couper(m[2])
            if len(v) > 1: out += ['    ' + m[1] + x + '\n' for x in v]; continue
        out.append(l)
    open(p, 'w').writelines(out)
