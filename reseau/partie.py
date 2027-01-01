"""La partie : elle commence quand la première citadelle extérieure rejoint le réseau (décision d'Arthur, 27/12/2026).
Tient reseau.json["partie"] = {debut, joueurs: {id: arrivée = niveau 1}, niveau2: {id: date}, notifs} et écrit de temps en temps dans UN ticket GitHub (donc une notification à Arthur).
Interrupteur : ticket fermé = notifications coupées, ticket rouvert = remises. Au plus un message par heure, plus un point à 19 h s'il s'est passé quelque chose.
Usage : partie.py reseau.json     Essai sans rien envoyer : VEILLE_A_BLANC=1"""
import json, os, re, subprocess, sys
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo
import enigmes
NOTRES = {"da10·8079", "3893·58e5", "f9f4·52bc", "0b42·dc36", "cf20·dc13", "0f10·a3f4", "2bd6·4ec8"}
DEPOT, TICKET, MAX = "SpawnTNT/godgift-core", 1, 2000  # 500 avant le 01/01/2027 : le 501e joueur n'aurait pas eu de points
PARIS = ZoneInfo("Europe/Paris")


def date(t):
    try:
        return datetime.strptime(str(t)[:19], "%Y-%m-%dT%H:%M:%S").replace(tzinfo=timezone.utc)
    except ValueError:
        return None


def repetition():
    try:
        with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "repetition.txt"), encoding="utf-8") as f:
            return {x.strip() for x in f if re.fullmatch(r"[0-9a-f]{4}·[0-9a-f]{4}", x.strip())}
    except OSError:
        return set()


def suivre(d, maintenant, essais=frozenset()):
    """Ajoute les nouveaux joueurs. Un joueur parti reste compté ; nos citadelles, le phare et les essais ne jouent pas."""
    p = dict(d["partie"]) if isinstance(d.get("partie"), dict) else {}
    j = dict(p.get("joueurs") or {})
    if (essais | NOTRES) & set(j):  # une répétition ajoutée après coup est retirée, et le départ recalculé ; de même un de nos serveurs, né avant d'être inscrit ici (Mistral, 01/01/2027)
        j, p["debut"] = {i: t for i, t in j.items() if i not in essais and i not in NOTRES}, None
    exclus = NOTRES | essais | {d.get("phare", {}).get("id")} | {l.get("phare") for l in d.get("liens") or []} | set(d.get("noms", {})) | set(d.get("bancs", []))
    # aussi les citadelles vues chez les trois autres phares : un jour de foule, l'entrée du principal est pleine et un joueur passe par un autre
    for c in [*d.get("citadelles", []), *(v for l in d.get("liens") or [] if l.get("etat") == "vert" for v in l.get("vus") or [])]:
        i = str(c.get("id"))
        if c.get("essai") or i in exclus or i in j or len(j) >= MAX or not re.fullmatch(r"[0-9a-f]{4}·[0-9a-f]{4}", i):
            continue
        t = date(c.get("premier"))
        j[i] = min(t or maintenant, maintenant).strftime("%Y-%m-%dT%H:%M:%SZ")
    n2 = {i: t for i, t in (p.get("niveau2") or {}).items() if i in j}
    # Un flot de fausses citadelles peut remplir le tableau (installer ne coûte rien). Celui qui a écrit et reçu sa réponse signée y entre toujours :
    # il prend la place de la dernière arrivée restée au niveau 1. Les accueils sont plafonnés à 6 par jour, un flot ne peut pas en abuser.
    prouve = {i: min(t for h in x.values() for t in h.values()) for i, x in (d.get("preuves") or {}).items() if any(x.values())}  # une preuve juste vaut un accueil
    entrants = {**{i: datetime.fromtimestamp(t, timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ") for i, t in prouve.items()}, **(d.get("accueils") or {})}
    solides = set(n2) | set(entrants) | set(p.get("resolues") or {})
    for i, t in entrants.items():
        if i in j or i in exclus or not date(t) or not re.fullmatch(r"[0-9a-f]{4}·[0-9a-f]{4}", i):
            continue
        if len(j) >= MAX:
            faibles = [x for x in j if x not in solides]
            if not faibles:
                break
            del j[max(faibles, key=lambda x: j[x])]
        j[i] = min(date(t), maintenant).strftime("%Y-%m-%dT%H:%M:%SZ")
    p["repetition"] = sorted(essais)
    for i, t in (d.get("accueils") or {}).items():
        if i in j and i not in n2 and date(t):
            n2[i] = t
    p["niveau2"] = n2
    # Qui de nos serveurs a dit bonjour à chaque arrivante : le message s'efface en 7 jours, on garde le premier
    s = {i: x for i, x in (p.get("saluees") or {}).items() if i in j}
    for m in d.get("fil") or []:
        # un message peut nommer jusqu'à 30 arrivées, séparées par des virgules (accueil v4)
        x = re.match(r"Bienvenue à ((?:[0-9a-f]{4}-[0-9a-f]{4}(?:, )?){1,30}) !", str(m.get("texte"))) if m.get("quoi") == "Bienvenue sur le réseau GodGift" and m.get("de") in ("f9f4·52bc", "cf20·dc13", "0f10·a3f4") else None
        for i in x[1].replace("-", "·").split(", ") if x else ():
            if i in j and date(m.get("t")) and (i not in s or str(m["t"]) < s[i]["t"]):
                s[i] = {"t": str(m["t"])[:20], "de": m["de"]}
    p["saluees"] = s
    p["joueurs"], p["debut"] = j, p.get("debut") or (min(j.values()) if j else None)
    return p


def points(d, essais=frozenset()):
    """Énigmes résolues et points, recalculables par tous (enigmes.py). Les messages s'effacent en 7 jours : ici, une preuve juste reste acquise.
    p["resolues"] = {id: {manche: {n: heure}}} ; p["classement"] = {manche: [[id, points, défauts prouvés, heure du dernier point]]} ; les répétitions sont à part."""
    p = d["partie"]
    r = {i: {g: dict(h) for g, h in x.items()} for i, x in (p.get("resolues") or {}).items()}
    connus = set(p.get("joueurs") or {}) | essais
    for i, x in (d.get("preuves") or {}).items():
        if i in connus and i not in NOTRES:
            for g, h in x.items():
                for n, t in h.items():
                    k = r.setdefault(i, {}).setdefault(g, {})
                    k[n] = min(t, k.get(n, t))
    p["resolues"] = {i: x for i, x in r.items() if i in connus}
    a2 = {**{i: t for i, t in (d.get("accueils") or {}).items() if i in essais}, **(p.get("essais_niveau2") or {})}
    p["essais_niveau2"] = {i: t for i, t in a2.items() if i in essais}
    p["classement"], p["essais"] = {}, {}
    for g in ("e", "1"):
        for ou, ids, n2 in ((p["classement"], set(p.get("joueurs") or {}), p.get("niveau2") or {}), (p["essais"], essais, p["essais_niveau2"])):
            l = []
            for i in ids:
                t2 = date(n2.get(i))
                q = enigmes.compter(p["resolues"].get(i), int(t2.timestamp()) if t2 else None, g)
                if q[0]:
                    l.append([i, *q])
            ou[g] = sorted(l, key=lambda y: (-y[1], y[3], y[0]))
    return p


PLACES, SEMAINES = 21, 4


def compagnons(d, essais=frozenset()):
    """Compagnons fondateurs (29/12/2026) : les 21 premières citadelles à publier une preuve juste, vues sur le réseau chaque semaine pendant quatre semaines.
    p["presence"] = {id: [jours vus]}, tenu ici parce que « jours » ne garde que 8 jours ; p["compagnons"] = [[id, heure de la première preuve, semaines tenues sur 4]]."""
    p = d["partie"]
    vus = {i: set(l) for i, l in (p.get("presence") or {}).items()}
    connus = set(p.get("joueurs") or {}) | essais
    for k, x in (d.get("jours") or {}).items():
        for i in (x.get("c") or {}) if re.fullmatch(r"\d{4}-\d\d-\d\d", str(k)) else ():
            if i in connus:
                vus.setdefault(i, set()).add(k)
    p["presence"] = {i: sorted(l)[-70:] for i, l in sorted(vus.items()) if i in connus}
    l = sorted((min(t for h in x.values() for t in h.values()), i) for i, x in (p.get("resolues") or {}).items() if i in (p.get("joueurs") or {}) and any(x.values()))[:PLACES]
    p["compagnons"] = []
    for t, i in l:
        d0 = datetime.fromtimestamp(t, PARIS).date()
        n = {(datetime.strptime(k, "%Y-%m-%d").date() - d0).days // 7 for k in vus.get(i, ())} | {0}
        p["compagnons"].append([i, t, len(n & set(range(SEMAINES)))])
    return p


def message(d, p, dits, maintenant):
    """Le texte à envoyer maintenant, ou None. dits : [(heure, joueurs annoncés, niveaux 2 annoncés)] de nos messages passés."""
    j = p["joueurs"]
    dernier, connus, connus2 = max(dits, default=(None, 0, 0))  # seul le dernier message compte : une répétition retirée fait redescendre le total
    if dits and len(j) < connus:
        return f"Répétition retirée. Joueurs : {len(j)}.\n<!-- joueurs={len(j)} niveau2={len(p.get('niveau2', {}))} -->"
    if not j:  # un seul message d'essai, puis silence jusqu'au premier joueur
        return None if dits else "Les notifications de la partie marchent. Prochaine nouvelle : la première citadelle extérieure.\n<!-- joueurs=0 niveau2=0 -->"
    n2 = p.get("niveau2", {})
    k = len(n2) - connus2
    n, ici = len(j) - connus, maintenant.astimezone(PARIS)
    if dernier and maintenant - dernier < timedelta(hours=1):
        return None
    actes = sum(1 for m in d.get("fil", []) if m.get("de") in j and date(m.get("t")) and maintenant - date(m["t"]) < timedelta(days=1))
    if n > 0:
        neufs = list(j)[-n:]  # ordre où on les a vus
        t = "**La partie commence !** La première citadelle extérieure est arrivée" if not connus else f"{n} nouvelle{'s' * (n > 1)} citadelle{'s' * (n > 1)}"
        t += " : " + ", ".join(f"{i} ({date(j[i]).astimezone(PARIS):%d/%m à %H:%M})" for i in neufs[:5]) + (f" et {n - 5} autres" if n > 5 else "") + "."
    elif k > 0:
        t = f"{k} joueur{'s' * (k > 1)} de plus au niveau 2 : " + ", ".join(list(n2)[-k:][:5]) + "."
    elif actes and ici.hour == 19 and dernier.astimezone(PARIS).date() < ici.date():
        t = "Point du soir."
    else:
        return None
    return f"{t}\n\nJoueurs : {len(j)}, dont {len(n2)} au niveau 2. Messages des joueurs en 24 h : {actes}.\nCockpit : https://spawntnt.github.io/godgift-core/#pilote\nPour couper ces notifications, fermer ce ticket.\n<!-- joueurs={len(j)} niveau2={len(n2)} -->"


MIENS = 2  # le PC et le Mac d'Arthur : les seuls ordinateurs attendus chez les particuliers


def guetter(d, maintenant):
    """Tour de guet : (texte, record) si on n'a jamais vu autant d'ordinateurs allumés le même jour, sinon None. Donc un message par nouveau record, jamais en boucle."""
    g = d.get("guet") if isinstance(d.get("guet"), dict) else {}
    j = g.get("jours") if isinstance(g.get("jours"), dict) else {}
    k = maintenant.strftime("%Y-%m-%d")
    n = (j.get(k) or {}).get("maison", 0)
    if not isinstance(n, int) or n <= max(MIENS, g.get("record", 0)):
        return None
    pays = ", ".join(f"{c} {x}" for c, x in sorted((j[k].get("pays") or {}).items(), key=lambda y: -y[1])[:5] if re.fullmatch(r"[A-Z]{2}", str(c)) and isinstance(x, int))
    return f"**Tour de guet** : {n} ordinateurs avec GodGift Core allumés aujourd'hui, dont {MIENS} au plus à Arthur ({pays}). Ils n'ont pas forcément rejoint le réseau. Indice, pas une preuve : le nom du programme peut être imité.", n


def gh(*a):
    return subprocess.run(["gh", *a, "-R", DEPOT], capture_output=True, text=True, timeout=60, check=True).stdout


def main():
    f = sys.argv[1]
    d, maintenant = json.load(open(f, encoding="utf-8")), datetime.now(timezone.utc)
    p = d["partie"] = suivre(d, maintenant, repetition())
    try:
        points(d, repetition())
        compagnons(d, repetition())
    except Exception as e:  # une donnée anormale ne prive pas la partie de ses joueurs
        print("points en panne :", type(e).__name__, str(e)[:100])
    try:
        if os.environ.get("VEILLE_A_BLANC"):
            print("à blanc :", message(d, p, [], maintenant))
        elif TICKET:
            t = json.loads(gh("issue", "view", str(TICKET), "--json", "state,comments"))
            p["notifs"] = "marche" if t["state"] == "OPEN" else "arret"
            if p["notifs"] == "marche":
                dits = [(date(c["createdAt"]), int(m[1]), int(m[2] or 0)) for c in t["comments"] if c["author"]["login"] in ("github-actions", "github-actions[bot]")
                        for m in [re.search(r"<!-- joueurs=(\d+)(?: niveau2=(\d+))? -->", c["body"])] if m]
                x = message(d, p, dits, maintenant)
                if x:
                    gh("issue", "comment", str(TICKET), "--body", x)
                    print("notification envoyée")
                y = guetter(d, maintenant)
                if y:
                    gh("issue", "comment", str(TICKET), "--body", y[0])
                    d["guet"]["record"] = y[1]
    except Exception as e:  # GitHub muet : la partie est quand même enregistrée
        print("notification impossible :", type(e).__name__)
    s = json.dumps(d, ensure_ascii=False)
    open(f + ".neuf", "w", encoding="utf-8").write(s)
    os.replace(f + ".neuf", f)


if __name__ == "__main__":
    main()
