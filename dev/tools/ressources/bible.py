"""Fabrique Resources/bible.json.gz : jeux Amiga de Wikidata (données CC0), avec éditeur, année et type.
Usage : python3 -I bible.py <dossier de cache> <Resources>. Le cache garde les réponses ; une réponse présente n'est pas redemandée."""
import collections, concurrent.futures as cf, gzip, json, os, re, sys, time, urllib.error, urllib.parse, urllib.request
CACHE, RES = sys.argv[1:3]; os.makedirs(CACHE, exist_ok=True)
PLATEFORMES = ["Q100047", "Q695161", "Q471094", "Q384656", "Q1969923", "Q379575", "Q323890", "Q471144"]
def ouvrir(u):
    for k in range(12):
        try: return json.load(urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "mAMIGA-catalogue/1.0"}), timeout=40))
        except urllib.error.HTTPError as e: err = e; time.sleep(min(90, int(e.headers.get("Retry-After") or 0) + 5 * (k + 1)))
        except Exception as e: err = e; time.sleep(2 + 3 * k)
    raise SystemExit(f"échec : {err}")
def jeux():
    f = os.path.join(CACHE, "jeux.json")
    if not os.path.exists(f):
        l = set()
        for p in PLATEFORMES: l |= {b["g"]["value"].rsplit("/", 1)[1] for b in ouvrir("https://query.wikidata.org/sparql?format=json&query=" + urllib.parse.quote("SELECT ?g WHERE { ?g wdt:P400 wd:%s }" % p))["results"]["bindings"]}
        json.dump(sorted(l), open(f, "w"))
    return json.load(open(f))
def entites(ids, props, nom):
    """Fiches complètes, cinquante à la fois, gardées en cache."""
    ids = sorted(ids); lots = [ids[i:i + 50] for i in range(0, len(ids), 50)]
    def un(i):
        f = os.path.join(CACHE, f"{nom}-{i}.json")
        if not os.path.exists(f):
            time.sleep(1); json.dump(ouvrir("https://www.wikidata.org/w/api.php?action=wbgetentities&format=json&languages=en|fr|es|it|de|mul&props=" + props + "&ids=" + "|".join(lots[i]))["entities"], open(f, "w"))
        return json.load(open(f))
    r = {}
    with cf.ThreadPoolExecutor(1) as ex:
        for d in ex.map(un, range(len(lots))): r.update(d)
    return r
def valeurs(e, p): return [c["mainsnak"]["datavalue"]["value"] for c in e.get("claims", {}).get(p, []) if c["mainsnak"].get("datavalue") and c.get("rank") != "deprecated"]
def nom(e, langues=("en", "mul", "fr", "de", "it", "es")): return next((e["labels"][l]["value"] for l in langues if l in e.get("labels", {})), "")
if __name__ == "__main__":
    # Type de jeu : le premier motif trouvé dans les genres Wikidata, du plus précis au plus général.
    TYPES = [("aventure", r"point-and-click|(?<!action-)(?<!action )adventure|interactive fiction|visual novel"), ("role", r"role-playing|dungeon|roguelike"), ("plateforme", r"platform|metroidvania"), ("course", r"racing|driving"), ("combat", r"fighting|beat 'em up|hack and slash"),
             ("tir", r"shoot|shmup|run and gun|rail shooter|bullet"), ("simulation", r"simulat|flight|vehicle|submarine|tank"), ("sport", r"sport|football|golf|tennis|hockey|soccer|baseball|basketball|wrestling|boxing|billiard|pool|snooker|bowling|cricket|olympic|chess boxing"),
             ("reflexion", r"puzzle|chess|board|card|tile|quiz|trivia|pinball.?puzzle|logic|word|game show|mahjong"), ("flipper", r"pinball"), ("gestion", r"business|management|city|construction|god game|economic"), ("strategie", r"strategy|tactic|war|4x|artillery"), ("educatif", r"educat|edutainment"), ("arcade", r"maze|action|arcade|breakout|brick|party|music|casino|gambling")]
    E = entites(jeux(), "labels|aliases|claims", "jeu"); lies = {v["id"] for e in E.values() for p in ("P136", "P178", "P123") for v in valeurs(e, p) if "id" in v}
    N = {k: nom(e) for k, e in entites(lies, "labels", "lie").items()}
    J = {}
    for k, e in E.items():
        n = nom(e); a = {v["value"] for v in e.get("labels", {}).values()} | {x["value"] for l in e.get("aliases", {}).values() for x in l}
        annees = [int(v["time"][1:5]) for v in valeurs(e, "P577") if v.get("precision", 0) >= 9]
        J[k] = {"n": n, "a": a, "y": min(annees, default=0), **{c: [N[v["id"]] for v in valeurs(e, p) if N.get(v.get("id"))] for c, p in (("g", "P136"), ("d", "P178"), ("e", "P123"))}}
    out = []; types = collections.Counter(); sans = collections.Counter()
    for k, x in J.items():
        if not x["n"] or re.match(r"Q\d+$", x["n"]): continue
        s = " / ".join(x["g"]).lower(); t = next((c for c, m in TYPES if re.search(m, s)), "")
        types[t or "?"] += 1
        if not t: sans.update(x["g"] or ["(aucun)"])
        a = sorted(y for y in x["a"] if y != x["n"] and len(y) > 2)[:8]
        out.append([k, re.sub(r"\s*\((video game|jeu vidéo|\d{4} video game)\)$", "", x["n"]), a, x["y"], (x["d"] or [""])[0], (x["e"] or [""])[0], t])
    out.sort(key=lambda r: r[1].lower())
    b = json.dumps(out, ensure_ascii=False, separators=(",", ":")).encode()
    open(os.path.join(RES, "bible.json.gz"), "wb").write(gzip.compress(b, 9, mtime=0))
    print(len(out), "jeux,", len(b), "octets ;", types.most_common(), "\nsans type :", sans.most_common(25))
