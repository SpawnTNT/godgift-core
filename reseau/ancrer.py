"""Ancrage des preuves dans Bitcoin (demande d'Arthur, 29/12/2026). Gratuit, sans portefeuille ni clé : OpenTimestamps.
Chaque ligne du registre public (joueur, niveau 2, énigme résolue, total de points) devient une empreinte SHA-256. Un feuillet rassemble ces empreintes et porte celle du feuillet d'avant :
changer une ligne ou un feuillet ancien se voit. Seule l'empreinte du feuillet part vers Bitcoin. Un feuillet déjà écrit n'est jamais modifié.
  python3 ancrer.py feuillet reseau.json DOSSIER    écrit un feuillet s'il y a du nouveau, le dépose, puis complète les anciens
  python3 ancrer.py verifier reseau.json DOSSIER [abcd·1234]    refait tout le calcul : chaîne, lignes, blocs
Les points (30/12/2026) : un total n'est écrit que s'il est égal au total recalculé depuis les preuves ; une preuve déjà notée qui disparaît du registre donne ROUGE (sortie 2).
« Gravé » n'est écrit que si la racine calculée est celle du vrai bloc, lue sur un explorateur public."""
import hashlib, json, os, re, subprocess, sys, urllib.request
from datetime import datetime, timezone
import enigmes

EXPLORATEURS = ("https://blockstream.info/api", "https://mempool.space/api")
TITRE = "GodGift Core, registre des preuves, format 1"


def lignes(d):
    """Les faits publics du registre, une ligne chacun, recalculables par tous depuis reseau.json."""
    p = d.get("partie") or {}
    l = [f"joueur|{i}|{t}" for i, t in (p.get("joueurs") or {}).items()] + [f"niveau2|{i}|{t}" for i, t in (p.get("niveau2") or {}).items()]
    l += [f"niveau2|{i}|{t}" for i, t in (p.get("essais_niveau2") or {}).items()]
    return l + [f"defaut|{i}|{g}|{n}|{t}" for i, x in (p.get("resolues") or {}).items() for g, h in x.items() for n, t in h.items()]


def totaux(d, maintenant):
    """(lignes de points, erreurs). Chaque total affiché est recalculé depuis les preuves ; un total faux n'est jamais écrit.
    Un total daté du futur (points d'accueil de la manche, avant son ouverture) attend son heure."""
    p, l, faux = d.get("partie") or {}, [], []
    for ou, n2 in (("classement", p.get("niveau2") or {}), ("essais", p.get("essais_niveau2") or {})):
        for g in ("e", "1"):
            affiches = {x[0]: tuple(x[1:]) for x in (p.get(ou) or {}).get(g) or []}
            ids = set(affiches) | {i for i in (p.get("resolues") or {}) if (i in (p.get("joueurs") or {})) == (ou == "classement")}
            for i in sorted(ids):
                t2 = int(datetime.strptime(n2[i][:19], "%Y-%m-%dT%H:%M:%S").replace(tzinfo=timezone.utc).timestamp()) if n2.get(i) else None
                q = enigmes.compter((p.get("resolues") or {}).get(i), t2, g)
                if affiches.get(i, (0, 0, 0)) != q:
                    faux.append(f"{i} manche {g} : affiché {affiches.get(i)}, recalculé {q}")
                elif q[0] and q[2] <= maintenant.timestamp():
                    l.append(f"points|{g}|{i}|{q[0]}|{q[1]}|{q[2]}")
    return l, faux


def reperes(d):
    """Une empreinte par énigme résolue, sans l'heure : sert à voir qu'une preuve a disparu."""
    return {h(f"repere|{i}|{g}|{n}") for i, x in ((d.get("partie") or {}).get("resolues") or {}).items() for g, k in x.items() for n in k}


def h(b):
    return hashlib.sha256(b if isinstance(b, bytes) else b.encode()).hexdigest()


def feuillets(A):
    return sorted(f for f in os.listdir(A) if re.fullmatch(r"\d{5}\.txt", f))


def lire(A, f):
    b = open(os.path.join(A, f), "rb").read()
    t = b.decode().split("\n")
    assert t[0] == TITRE and t[2].startswith("precedent: ") and t[3] == "" and t[-1] == "", f"{f} : forme inattendue"
    return b, t[2][11:], t[4:-1]


def chaine(A):
    """Vérifie la chaîne entière ; rend (empreinte du dernier feuillet, toutes les empreintes de lignes)."""
    avant, vues = "aucun", {}
    for k, f in enumerate(feuillets(A), 1):
        b, prec, l = lire(A, f)
        assert f == f"{k:05d}.txt" and prec == avant, f"{f} : la chaîne est rompue"
        for x in l:
            vues.setdefault(x, f)
        avant = h(b)
    return avant, vues


def ecrire(d, A, maintenant):
    """Un feuillet neuf avec les seules lignes nouvelles, ou None."""
    avant, vues = chaine(A)
    neuves = sorted({h(x) for x in lignes(d) + totaux(d, maintenant)[0]} - set(vues))
    if not neuves:
        return None
    f = f"{len(feuillets(A)) + 1:05d}.txt"
    with open(os.path.join(A, f), "x", encoding="utf-8", newline="") as s:
        s.write("\n".join([TITRE, "date: " + maintenant.strftime("%Y-%m-%dT%H:%M:%SZ"), "precedent: " + avant, "", *neuves, ""]))
    return f


def racines(ots, contenu):
    """[(hauteur, racine de Merkle)] prouvés par le fichier .ots pour ce contenu exact."""
    from opentimestamps.core.notary import BitcoinBlockHeaderAttestation
    from opentimestamps.core.serialize import StreamDeserializationContext
    from opentimestamps.core.timestamp import DetachedTimestampFile
    with open(ots, "rb") as s:
        x = DetachedTimestampFile.deserialize(StreamDeserializationContext(s))
    if x.file_digest != hashlib.sha256(contenu).digest():
        raise ValueError("ce .ots ne correspond pas au feuillet")
    return sorted((a.height, m[::-1].hex()) for m, a in x.timestamp.all_attestations() if isinstance(a, BitcoinBlockHeaderAttestation))


def vrai_bloc(hauteur):
    for e in EXPLORATEURS:
        try:
            r = lambda u: urllib.request.urlopen(urllib.request.Request(e + u, headers={"User-Agent": "godgift-ancrage/1"}), timeout=20).read().decode()
            return json.loads(r("/block/" + r(f"/block-height/{int(hauteur)}").strip()))["merkle_root"]
        except (OSError, ValueError, KeyError):
            continue
    return None


def bloc(A, f, vrai=vrai_bloc):
    o = os.path.join(A, f + ".ots")
    if not os.path.exists(o):
        return None
    for n, racine in racines(o, open(os.path.join(A, f), "rb").read()):
        if vrai(n) == racine:
            return n
    return None


def ots(*a):
    return subprocess.run(["ots", *a], capture_output=True, text=True, timeout=180).returncode == 0


def main():
    quoi, d, A = sys.argv[1], json.load(open(sys.argv[2], encoding="utf-8")), sys.argv[3]
    if quoi == "feuillet":
        maintenant = datetime.now(timezone.utc)
        neuf = ecrire(d, A, maintenant)
        print("feuillet neuf :", neuf or "rien de nouveau")
        e = os.path.join(A, "etat.json")
        ancien = json.load(open(e, encoding="utf-8")) if os.path.exists(e) else {}
        connus = {x["feuillet"]: x for x in ancien.get("feuillets", [])}
        etat = []
        for f in feuillets(A):
            c = os.path.join(A, f)
            b, _, l = lire(A, f)
            n = connus.get(f, {}).get("bloc")
            if not n:
                if not os.path.exists(c + ".ots"):
                    ots("stamp", c)
                else:
                    ots("upgrade", c + ".ots")
                    if os.path.exists(c + ".ots.bak"):
                        os.remove(c + ".ots.bak")
                n = bloc(A, f)
            etat.append({"feuillet": f, "sha256": h(b), "lignes": len(l), "depose": os.path.exists(c + ".ots"), "bloc": n})
        ici, notes = reperes(d), set(ancien.get("preuves", []))
        with open(e, "w", encoding="utf-8") as s:  # une preuve notée le reste, même disparue : l'alerte ne s'éteint pas seule
            json.dump({"feuillets": etat, "preuves": sorted(notes | ici)}, s, ensure_ascii=False, indent=1)
        print(json.dumps(etat[-3:], ensure_ascii=False))
        faux = totaux(d, maintenant)[1]
        for x in faux:
            print("ROUGE total de points faux :", x)
        if notes - ici:
            print("ROUGE", len(notes - ici), "preuve(s) déjà notée(s) ont disparu du registre")
        if faux or notes - ici:
            sys.exit(2)
        sys.exit(0 if all(x["depose"] for x in etat) else 1)
    _, vues = chaine(A)
    print("VERT  chaîne intacte :", len(feuillets(A)), "feuillet(s)")
    blocs = {f: bloc(A, f) for f in feuillets(A)}
    for x in sorted(lignes(d) + totaux(d, datetime.now(timezone.utc))[0]):
        if len(sys.argv) > 4 and sys.argv[4] not in x:
            continue
        f = vues.get(h(x))
        print(("ATTENTE pas encore dans un feuillet" if not f else f"VERT  gravé, bloc {blocs[f]}" if blocs[f] else "ATTENTE déposé, pas encore gravé") + f"  {f or ''}  {x}")


if __name__ == "__main__":
    main()
