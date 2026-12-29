"""Dessine assets/icone.svg : boule à damier rouge et blanc, sphère de 8 bandes de latitude et 16 fuseaux, vue de face, axe penché. Aplats seuls, sans ombre ni effet."""
import math, sys
CX, CY, R, PENCHE, TOUR = 512, 512, 322, math.radians(18), math.radians(0)
ROUGE, BLANC, FOND = '#e0262b', '#ffffff', '#0055aa'
def point(lat, lon):
    x, y = R * math.cos(lat) * math.sin(lon), -R * math.sin(lat)
    return CX + x * math.cos(PENCHE) - y * math.sin(PENCHE), CY + x * math.sin(PENCHE) + y * math.cos(PENCHE)
s = []
for i in range(8):
    a, b = (math.pi * (i / 8 - 0.5) for i in (i, i + 1))
    for k in range(-5, 5):
        if (i + k) % 2: continue
        g, d = (max(-math.pi / 2, min(math.pi / 2, k_ * math.pi / 8 + TOUR)) for k_ in (k, k + 1))
        if d - g < 1e-6: continue
        n = 12; bord = [point(a, g + (d - g) * t / n) for t in range(n + 1)] + [point(a + (b - a) * t / n, d) for t in range(1, n + 1)] + [point(b, d - (d - g) * t / n) for t in range(1, n + 1)] + [point(b - (b - a) * t / n, g) for t in range(1, n)]
        s.append('M' + 'L'.join(f'{x:.1f} {y:.1f}' for x, y in bord) + 'z')
open(sys.argv[1], 'w').write(f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
<rect x="100" y="100" width="824" height="824" rx="186" fill="{FOND}"/>
<circle cx="{CX}" cy="{CY}" r="{R}" fill="{BLANC}"/>
<path d="{''.join(s)}" fill="{ROUGE}"/>
</svg>
''')
