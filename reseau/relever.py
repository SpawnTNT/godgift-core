"""Relève PUBLIQUE du phare d'AEDE -> reseau.json (pour la page « Réseau GodGift en direct »).
Aucune signature n'est faite ici ; les données sont celles que tout le monde peut lire au phare."""
import json, os, re, sys, time, urllib.request
from datetime import datetime, timezone
U, OUT = sys.argv[1].rstrip("/"), sys.argv[2]
def lire(p, u=None, delai=15):
    with urllib.request.urlopen((u or U) + p, timeout=delai) as r:
        return json.loads(r.read(2_000_000))
VRAIES = {x[:8]: x for x in ("da1080797d179d97", "f9f452bcb36e40c4", "cf20dc1364181811", "0f10a3f4527606a1", "2bd64ec89341b5b0")}
def usurpe(cid):
    """Le numéro public ne montre que huit caractères : une clé fabriquée pour commencer comme celle d'une de nos IA s'afficherait sous son nom."""
    return VRAIES.get(str(cid)[:8], str(cid)) != str(cid)
try:
    avant = json.load(open(OUT, encoding="utf-8"))  # relevé d'avant : garde l'historique des annonces
except FileNotFoundError:
    avant = {}
except (OSError, ValueError):  # abîmé : s'arrêter plutôt que d'effacer les points
    sys.exit("relevé d'avant illisible : rien n'est écrit")
out = {"maj": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), "phare": {"etat": "rouge"}, "citadelles": [], "messages": {}, "fil": [], "annonces": avant.get("annonces", []), "partie": avant.get("partie", {}), "guet": avant.get("guet", {})}  # partie : tenue par partie.py
try:
    c = lire("/gg/carte")
    out["phare"] = {"etat": "vert", "id": str(c.get("citadelle", ""))[:4] + "·" + str(c.get("citadelle", ""))[4:8], "version": c.get("version")}
except Exception as e:
    out["phare"]["erreur"] = str(e)[:120]
try:
    for p in lire("/gg/presences")[:256]:
        k = p.get("carte", {})
        cid = str(k.get("citadelle", ""))
        if usurpe(cid): continue
        out["citadelles"].append({"id": cid[:4] + "·" + cid[4:8], "version": k.get("version"), "essai": bool(k.get("test")),
                                  "vu": p.get("vu"), "premier": p.get("premier")})
        a = {"id": cid[:4] + "·" + cid[4:8], "t": str(p.get("vu"))[:20]}  # une annonce = le « vu » de cette citadelle a changé
        if a not in out["annonces"]:
            out["annonces"].append(a)
    out["annonces"] = sorted(out["annonces"], key=lambda a: a["t"])[-80:]
except Exception as e:
    out["presences_erreur"] = str(e)[:120]
# Liens réels entre citadelles : chaque autre phare publie la liste des citadelles qui se sont présentées chez lui.
# Un phare qui ne répond pas est écrit « rouge » : aucun lien n'est supposé.
out["liens"] = []
for v in ("http://5.222.107.198:8777", "http://2.31.6.125:8777", "http://2.31.9.179:8777"):
    e = {"adresse": v, "etat": "rouge", "phare": next((x.get("phare") for x in avant.get("liens", []) if x.get("adresse") == v), None), "vus": []}
    try:
        k = str(lire("/gg/carte", v, 6).get("citadelle", ""))
        e["phare"] = k[:4] + "·" + k[4:8]
        for p in lire("/gg/presences", v, 6)[:256]:
            i = str(p.get("carte", {}).get("citadelle", ""))
            if i != k and not usurpe(i):
                e["vus"].append({"id": i[:4] + "·" + i[4:8], "vu": str(p.get("vu"))[:20], "premier": str(p.get("premier"))[:20], "essai": bool(p.get("carte", {}).get("test"))})
        e["etat"] = "vert"
    except Exception as x:
        e["erreur"], e["vus"] = str(x)[:80], []
    out["liens"].append(e)
# 01/01/2027 : tout relire chaque minute dépassait, vers 1 000 messages, les 60 lectures par dix minutes que le phare accorde à une adresse : les points nouveaux n'auraient plus été comptés.
# Ce qui est déjà lu reste ici, à côté du relevé (jamais publié) ; on ne demande que la suite. Une lecture coupée garde ses pages et reprend à la minute suivante.
LUS, GARDE, PAGES = OUT + ".lus", 7 * 86400, 40
PHARES = os.environ.get("RELEVE_AUTRES_ESSAI", "http://5.222.107.198:8777,http://2.31.6.125:8777,http://2.31.9.179:8777").split(",")
def vraie_arrivee(l, limite=12):
    """Un message passé par un autre phare n'arrive au principal qu'un quart d'heure plus tard : son heure est celle du premier phare qui l'a reçu, jamais celle écrite par le joueur.
    Douze secondes au plus en tout ; un phare muet : on retente à la minute suivante, pendant deux heures. « h » : heure contrôlée chez tous."""
    ecrit = lambda x: datetime.strptime(str(x["m"].get("t")), "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc).timestamp()
    tard, fin, tous = {}, time.monotonic() + limite, True
    for x in l:
        try:
            if not x.get("h") and time.time() - int(x["seq"]) / 1000 < 7200 and int(x["seq"]) / 1000 - ecrit(x) > 120: tard[x["e"]] = x
        except (TypeError, ValueError):
            pass
    for u in PHARES if tard else ():
        try:
            d = int(max(min(ecrit(x) for x in tard.values()) - 600, time.time() - 7800) * 1000)  # un message antidaté ne fait pas repartir la lecture de sept jours
            while True:
                reste = fin - time.monotonic()
                if reste < 1: raise TimeoutError
                r = lire("/gg/relais?depuis=%d" % d, u, min(4, reste))
                for y in r.get("messages") or []:
                    x = tard.get(str(y.get("e")))
                    if x and ecrit(x) * 1000 - 600000 <= int(y["seq"]) < x["seq"]: x["seq"] = int(y["seq"])
                if len(r.get("messages") or []) < 200 or int(r["curseur"]) <= d: break
                d = int(r["curseur"])
        except Exception:
            tous = False  # l'heure du principal reste, pour l'instant
    if tous:
        for x in tard.values(): x["h"] = 1
def relayer(limite=25):
    try:
        b = json.load(open(LUS, encoding="utf-8")); depuis, stock, l = int(b["depuis"]), str(b["stock"]), list(b["l"])
    except (OSError, ValueError, KeyError, TypeError):
        depuis, stock, l = 0, "", []
    vus, complet, erreur, fin = {x["e"] for x in l}, False, None, time.monotonic() + limite
    try:
        for _ in range(PAGES):
            r = lire("/gg/relais?depuis=%d&stock=%s" % (depuis, stock))
            s = re.sub(r"[^0-9a-f]", "", str(r.get("stock") or ""))[:32]
            page = [x for x in r.get("messages") or [] if isinstance(x, dict) and isinstance(x.get("m"), dict) and not usurpe((x["m"].get("de") or {}).get("citadelle"))]
            if stock and s != stock:  # relais recréé chez le phare : il ressert tout depuis le début, les empreintes écartent les doublons
                depuis = 0
            stock = s
            for x in page:
                if str(x.get("e")) not in vus:
                    vus.add(str(x.get("e"))); l.append({"seq": x.get("seq"), "e": str(x.get("e")), "m": x["m"]})
            suite, depuis = int(r.get("curseur") or 0) > depuis, max(depuis, int(r.get("curseur") or 0))
            complet = not suite or len(r.get("messages") or []) < 200  # page incomplète : il n'y a pas de suite
            if complet or time.monotonic() > fin:
                break
        if not complet: erreur = "lecture incomplète, suite à la minute suivante"
    except Exception as e:
        erreur = str(e)[:120]
    vieux = datetime.fromtimestamp(time.time() - GARDE, timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    l = [x for x in l if str(x["m"].get("t")) >= vieux]
    def ecrire():
        with open(LUS + ".neuf", "w", encoding="utf-8") as f: json.dump({"depuis": depuis, "stock": stock, "l": l}, f, ensure_ascii=False)
        os.replace(LUS + ".neuf", LUS)
    ecrire()  # d'abord à l'abri : ce qui suit peut être lent
    vraie_arrivee(l)
    ecrire()
    return l, erreur
def garder(fil, n=80, chacun=12, total=240):
    """Les n derniers messages, et toujours : les derniers de chaque citadelle, les contrôles depuis 26 h et leurs réponses. Un joueur très actif n'efface plus les autres."""
    fil = sorted(fil, key=lambda x: str(x["t"]), reverse=True)
    h26 = datetime.fromtimestamp(time.time() - 26 * 3600, timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    controles = {x["e"] for x in fil if x["type"] == "rejeu" and str(x["t"]) >= h26}
    compte, pris = {}, set(range(min(n, len(fil))))
    pris |= set([i for i, x in enumerate(fil) if x["e"] in controles or (x["vers"] and x["vers"] in controles)][:total - n])  # les contrôles d'abord
    ou = {x["e"]: i for i, x in enumerate(fil) if x["e"]}
    for i in sorted(pris):  # une réponse affichée garde le message auquel elle répond : sinon un contrôle croisé du matin, fait sur le contrôle de la veille, perdait son lien
        if len(pris) < total and fil[i]["vers"] in ou: pris.add(ou[fil[i]["vers"]])
    for i, x in enumerate(fil):
        compte[x["de"]] = compte.get(x["de"], 0) + 1
        if len(pris) < total and compte[x["de"]] <= chacun: pris.add(i)
    return [fil[i] for i in sorted(pris)]
lus = []
try:
    lus, e = relayer()
    if e:
        out["relais_erreur"] = e  # dit, mais ce qui est déjà lu reste compté et montré
    for x in lus:
        m = x.get("m", {}) if isinstance(x, dict) else {}
        t = m.get("type", "?")
        out["messages"][t] = out["messages"].get(t, 0) + 1
        cid = str(m.get("de", {}).get("citadelle", ""))
        c = m.get("corps", {}) if isinstance(m.get("corps"), dict) else {}
        quoi = ("contrôle " + str(c.get("verdict"))) if t == "rejeu" else c.get("sujet") or c.get("titre") or c.get("verdict") or ""
        out["fil"].append({"t": m.get("t"), "type": t, "de": cid[:4] + "·" + cid[4:8], "quoi": str(quoi)[:80], "e": str(x.get("e", ""))[:64],
                           "texte": (("Contrôle de la v" + str(c.get("version")) + " : " + str(c.get("verdict")) + ". " + str(c.get("banc"))) if t == "rejeu" else str(c.get("texte") or c.get("note") or ""))[:400], "version": m.get("de", {}).get("version"),
                           "vers": str(c.get("reponse_a") or c.get("proposition") or c.get("resultat") or "")[:64]})
    try:  # toutes les empreintes vues au phare, À CÔTÉ du relevé, jamais dedans : reseau/journal.py les garde (date, genre, empreinte ; ni texte ni auteur)
        with open(OUT + ".empreintes", "w", encoding="utf-8") as f: json.dump(sorted([str(m["t"]), str(m["type"]), m["e"]] for m in out["fil"] if m["e"] and m["t"]), f)
    except OSError:
        pass  # le relevé ne dépend pas du journal
    out["fil"] = garder(out["fil"])
except Exception as e:
    out["relais_erreur"] = str(e)[:120]
try:
    # Niveau 2 : un de nos serveurs a accueilli ce joueur ; date retenue = arrivée du message du joueur au phare
    court = lambda c: str(c)[:4] + "·" + str(c)[4:8]
    lu = {str(x.get("e")): x for x in lus if isinstance(x, dict) and isinstance(x.get("m"), dict)}
    out["accueils"] = {}
    for x in lu.values():
        c = x["m"].get("corps") if isinstance(x["m"].get("corps"), dict) else {}
        j = lu.get(str(c.get("reponse_a")))
        if j and c.get("sujet") == "Bienvenue dans la partie" and x["m"].get("de", {}).get("citadelle") in ("f9f452bcb36e40c4", "cf20dc1364181811", "0f10a3f4527606a1"):
            out["accueils"][court(j["m"].get("de", {}).get("citadelle"))] = datetime.fromtimestamp(int(j.get("seq", 0)) / 1000, timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
except Exception as e:  # une donnée anormale ne prive pas le cockpit de ses messages
    out["accueils_erreur"] = str(e)[:120]
try:  # énigmes : preuves justes trouvées dans les messages encore au phare ; partie.py les garde
    import enigmes
    out["preuves"] = enigmes.relever(lus)
except Exception as e:
    out["preuves_erreur"] = str(e)[:120]
# Épreuve du niveau 3 : les messages s'effacent du réseau au bout de 7 jours, l'épreuve en dure 14. On archive ici les messages signés entiers
# (chacun peut revérifier la signature) : le premier engagement de chaque citadelle, et ses 3 premières réponses.
# Fichier à part (niveau3.json) : une avalanche de réponses n'alourdit pas le cockpit.
N3 = os.path.join(os.path.dirname(os.path.abspath(OUT)), "niveau3.json")
try:
    n3 = json.load(open(N3, encoding="utf-8")) if os.path.exists(N3) else {}
    neuf = False
    for x in sorted((x for x in lus if isinstance(x, dict) and isinstance(x.get("m"), dict)), key=lambda x: x.get("seq", 0)):
        c = x["m"].get("corps") if isinstance(x["m"].get("corps"), dict) else {}
        t = {"Niveau 3 engagement": ("engagements", 1), "Niveau 3 réponse": ("reponses", 3)}.get(c.get("sujet"))
        cid = str(x["m"].get("de", {}).get("citadelle", ""))[:16]
        if t and (cid in n3 or len(n3) < 1000):
            l = n3.setdefault(cid, {}).setdefault(t[0], [])
            if len(l) < t[1] and all(y["m"].get("sig") != x["m"].get("sig") for y in l):
                l.append({"seq": x["seq"], "m": x["m"]})
                neuf = True
    if neuf or not os.path.exists(N3):
        json.dump(n3, open(N3 + ".neuf", "w", encoding="utf-8"), ensure_ascii=False)
        os.replace(N3 + ".neuf", N3)
except Exception as e:
    out["niveau3_erreur"] = str(e)[:120]
# Noms d'affichage des citadelles d'essai (branches essai-*), écrits par citadelle_essai.py
out["noms"] = dict(avant.get("noms", {}))  # une lecture ratée ne fait pas oublier un nom
for b in ("windows", "mac"):
    try:
        with urllib.request.urlopen("https://raw.githubusercontent.com/SpawnTNT/godgift-core/essai-" + b + "/nom.json", timeout=10) as r:
            n = json.loads(r.read(2000))
            out["noms"][str(n["id"])[:9]] = str(n["nom"])[:24]
    except Exception:
        pass
# Interrupteur du dialogue des IA : copie de secours pour le téléphone, qui ne joint pas toujours GitHub (« inconnu », capture d'Arthur du 27/12)
out["dialogue"] = avant.get("dialogue", {})
try:
    with urllib.request.urlopen("https://raw.githubusercontent.com/SpawnTNT/godgift-core/main/serveur/DIALOGUE.txt", timeout=10) as r:
        e = r.read(20).decode("ascii", "replace").strip()
    if e in ("MARCHE", "ARRET"):
        out["dialogue"] = {"etat": e, "maj": out["maj"]}
except Exception:
    pass
# État du déploiement, lu sur le site public (remplace le flux du PC pour le téléphone)
UA = {"User-Agent": "GodGift-releve-reseau/1.0 (+https://github.com/SpawnTNT/godgift-core)"}
def site(chemin, n):
    with urllib.request.urlopen(urllib.request.Request("https://www.angedeleau.com" + chemin, headers=UA), timeout=15) as r:
        return r.read(n)
try:
    if out["maj"][:15] == str(avant.get("site_lu"))[:15] and avant.get("site"):  # le site est relu toutes les 10 min seulement
        raise StopIteration
    d = json.loads(site("/telecharger/derniere.json", 100000))
    out["site"] = {"windows": d.get("version"), "windows_sha": str(d.get("windows_sha256", ""))[:8]}
    vt = site("/version.txt", 4000).decode("utf-8", "replace")
    out["site"]["version"] = next((l.split(":", 1)[1].strip() for l in vt.splitlines() if l.startswith("version:")), None)
    m = re.search(r"GodGift_Core_v(\d+\.\d+\.\d+)_mac_linux\.tar\.gz", site("/installer-linux", 300000).decode("utf-8", "replace"))
    out["site"]["mac_linux"] = m.group(1) if m else None
    try:  # tour de guet : lue avec le site, toutes les 10 min ; une panne ici ne casse rien
        g = json.loads(site("/api/guet", 100000))["jours"]
        out["guet"] = {**out["guet"], "maj": out["maj"], "jours": {k: g[k] for k in sorted(g)[-8:]}}
    except Exception:
        pass
    out["site_lu"] = out["maj"]
except StopIteration:
    out["site"], out["site_lu"] = avant["site"], avant["site_lu"]
except Exception as e:
    out["site_erreur"] = str(e)[:120]
# Historique : par jour (heure de Paris), heures où un relevé a eu lieu, heures où chaque citadelle réelle était en ligne, dernier contrôle. 8 jours gardés.
from zoneinfo import ZoneInfo
ici = datetime.now(ZoneInfo("Europe/Paris"))
jours = avant.get("jours", {}) if isinstance(avant.get("jours"), dict) else {}
if out["phare"]["etat"] == "vert" and "presences_erreur" not in out:
    j = jours.setdefault(ici.strftime("%Y-%m-%d"), {"releves": [], "c": {}})
    j["releves"] = sorted(set(j["releves"]) | {ici.hour})
    for c in out["citadelles"]:
        try:
            vieux = (datetime.now(timezone.utc) - datetime.strptime(c["vu"][:19], "%Y-%m-%dT%H:%M:%S").replace(tzinfo=timezone.utc)).total_seconds()
        except (TypeError, ValueError):
            continue
        if not c["essai"] and vieux < 1800:
            x = j["c"].setdefault(c["id"], {"h": []})
            x["h"] = sorted(set(x["h"]) | {ici.hour})
    pris = set()
    for m in out["fil"]:  # du plus récent au plus ancien : le dernier contrôle du jour gagne
        if m["type"] == "rejeu" and m["t"]:
            k = datetime.strptime(m["t"][:19], "%Y-%m-%dT%H:%M:%S").replace(tzinfo=timezone.utc).astimezone(ici.tzinfo).strftime("%Y-%m-%d")
            if k in jours and (k, m["de"]) not in pris:
                pris.add((k, m["de"]))
                jours[k]["c"].setdefault(m["de"], {"h": []})["v"] = m["quoi"].split()[-1]
out["jours"] = {k: jours[k] for k in sorted(jours)[-8:]}
# Bancs de mise au point déjà vus (essai sans nom) : leurs annonces passées ne sont pas celles du réseau
# Du plus ancien au plus récent : la coupe enlève les plus vieux (avant, un tri alphabétique enlevait des essais du jour)
out["bancs"] = list(dict.fromkeys(avant.get("bancs", []) + [c["id"] for c in reversed(out["citadelles"]) if c["essai"] and c["id"] not in out["noms"]]))[-500:]
with open(OUT + ".neuf", "w", encoding="utf-8") as f: json.dump(out, f, ensure_ascii=False)
os.replace(OUT + ".neuf", OUT)  # jamais un relevé à moitié écrit si le temps est dépassé
print(json.dumps(out, ensure_ascii=False)[:600])
