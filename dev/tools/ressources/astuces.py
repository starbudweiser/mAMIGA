"""Fabrique Resources/astuces.json.gz à partir de CheatCollection 1.9 de Dirk Stoecker (Aminet game/hint/CheatCollectE.lha).
Son auteur autorise la réutilisation dans une autre liste et la rediffusion. La traduction française est faite par un modèle
local (qwen-delegue), paragraphe par paragraphe ; un paragraphe dont un code, une touche ou un nombre a changé reste en anglais.
Usage : python3 -I astuces.py <dossier CheatCollection> <cache des traductions> <Resources> [traduire <minutes> <octets max par fiche>]"""
import collections, concurrent.futures as cf, glob, gzip, hashlib, json, os, re, subprocess, sys, time, urllib.request
SRC, CACHE, RES = sys.argv[1:4]
def tabuler(t):
    """Tabulations de 8 dans les tableaux, de 4 ailleurs."""
    return "\n\n".join(p.expandtabs(8 if sum(bool(re.search(r"\S\t+\S", l)) for l in p.split("\n")) > 2 else 4) for p in t.split("\n\n"))
def propre(t):
    t = re.sub(r'(?m)^@(remark|next|prev|toc|help|font|index|width|wordwrap)\b.*\n?', "", t)
    t = re.sub(r'@\{\s*"([^"]*)"[^}]*\}', r"\1", t); t = re.sub(r"@\{[^}]*\}", "", t).replace("\\@", "@").replace("\\\\", "\\")
    return re.sub(r"\n{3,}", "\n\n", "\n".join(l.rstrip() for l in tabuler(t).splitlines())).strip()
def lire():
    r = []
    for f in sorted(glob.glob(SRC + "/CheatCollectionE*.guide")):
        for m in re.finditer(r'(?ims)^@node\s+("[^"]+"|\S+)[^\n]*\n(.*?)^@endnode', open(f, encoding="latin1").read()):
            n = m[1].strip('"')
            if n == "Main": continue
            k = re.search(r"(?m)^@remark\s+([A-Z|]+)", m[2]); r.append((n, "".join(sorted(set(k[1]) & set("CHSL"))) if k else "", propre(m[2])))
    return sorted(r, key=lambda x: x[0].lower())
cle = lambda p: hashlib.sha1(p.encode()).hexdigest()[:20]
def morceaux(t):
    """Paragraphes, les plus longs coupés à la ligne."""
    r = []
    for p in t.split("\n\n"):
        l = p.split("\n"); c = []
        for x in l:
            if sum(map(len, c)) + len(x) > 1500: r.append(("\n".join(c), "\n")); c = []
            c.append(x)
        r.append(("\n".join(c), "\n\n"))
    return r
def utile(p): return len(re.findall(r"[a-z]{2,}", p)) >= 3
def sacres(p):
    """Ce qui doit rester intact : textes entre guillemets, touches, codes et nombres."""
    return collections.Counter(re.findall(r"<[^<>\n]{1,24}>", p)) + collections.Counter(x.strip(" .,") for x in re.findall(r'"([^"\n]{1,60})"', p)) + collections.Counter(re.findall(r"\b(?=[A-Z0-9-]*[0-9])[A-Z0-9][A-Z0-9-]{1,}\b|\b[A-Z]{4,}\b", p))
def fidele(a, b):
    if not b or len(b) > 2.2 * len(a) + 60 or len(b) < 0.5 * len(a): return False
    plat = re.sub(r"\s+", " ", b)
    return all(re.sub(r"\s+", " ", k) in plat for k in sacres(a))
SYS = ("Tu traduis en français des astuces de jeux Amiga. Tutoie le joueur, phrases simples et naturelles. Réponds seulement par la traduction. Garde la mise en page, les retours à la ligne et les listes. "
       "Recopie À L'IDENTIQUE, sans les traduire : tout ce qui est entre guillemets \"…\", les touches entre <…>, les codes en majuscules, les nombres, les titres de jeux et les noms propres. N'ajoute rien, n'explique rien.")
def demander(p, temp):
    d = {"messages": [{"role": "system", "content": SYS}, {"role": "user", "content": p}], "temperature": temp, "max_tokens": 1400, "chat_template_kwargs": {"enable_thinking": False}}
    q = urllib.request.Request("http://127.0.0.1:18080/v1/chat/completions", json.dumps(d).encode(), {"Content-Type": "application/json"})
    t = json.load(urllib.request.urlopen(q, timeout=240))["choices"][0]["message"]["content"]; return re.sub(r"(?s)<think>.*?</think>", "", t).strip("\n ")
def fichier(p): return os.path.join(CACHE, cle(p) + ".txt")
def traduire(p):
    if os.path.exists(fichier(p)): return 0
    for temp in (0.1, 0.4):
        try: b = demander(p, temp)
        except Exception as e: print("erreur", e, file=sys.stderr); return -1
        if fidele(p, b): open(fichier(p), "w").write(b); return 1
    open(fichier(p), "w").write(""); return 2          # vide : le paragraphe reste en anglais
if __name__ == "__main__":
    L = lire()
    if len(sys.argv) > 4:
        minutes, maxi = float(sys.argv[5]), int(sys.argv[6]); fin = time.time() + 60 * minutes
        # Le serveur est lancé par qwen-delegue, donc par la file des calculs lourds.
        subprocess.run([os.path.expanduser("~/.local/bin/qwen-delegue"), "--garder", "-m", "8", "Réponds : ok"], check=True)
        reste = [p for n, k, t in sorted(L, key=lambda x: len(x[2])) if len(t) <= maxi for p, _ in morceaux(t) if utile(p) and not os.path.exists(fichier(p))]
        reste = list(dict.fromkeys(reste)); print(len(reste), "paragraphes à traduire", flush=True); c = collections.Counter(); d0 = time.time()
        with cf.ThreadPoolExecutor(4) as ex:
            for i in range(0, len(reste), 16):
                if time.time() > fin: break
                c.update(ex.map(traduire, reste[i:i + 16]))
                if i % 160 == 0: print(i + 16, dict(c), round(time.time() - d0), "s", flush=True)
        subprocess.run([os.path.expanduser("~/.local/bin/qwen-delegue"), "--arreter"]); print("fini", dict(c))
    out, fr, tot = [], 0, 0
    for n, k, t in L:
        s = []; complet = True
        for p, sep in morceaux(t):
            b = open(fichier(p)).read() if utile(p) and os.path.exists(fichier(p)) else None
            if utile(p): tot += len(p); fr += len(p) if b else 0; complet &= b is not None
            s.append((b or p) + sep)
        out.append([n, k, t, "".join(s).strip() if complet else ""])
    # Relecture humaine : textes que le modèle n'a pas su traduire, et mots égarés.
    main = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "astuces_main.json"), encoding="utf-8")); par = {x[0]: x for x in out}
    for n, t in main["textes"].items(): par[n][3] = t
    for n, x, y in main["corrections"]: assert x in par[n][3], n; par[n][3] = par[n][3].replace(x, y)
    b = json.dumps(out, ensure_ascii=False, separators=(",", ":")).encode(); open(os.path.join(RES, "astuces.json.gz"), "wb").write(gzip.compress(b, 9, mtime=0))
    print(len(out), "jeux ;", sum(1 for x in out if x[3]), "en français ;", round(100 * fr / tot), "% du texte ;", os.path.getsize(os.path.join(RES, "astuces.json.gz")) // 1024, "Ko")
