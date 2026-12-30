"""Veille du réseau : lit reseau.json et ouvre UNE alerte (ticket GitHub, donc un courriel à Arthur) pour un vrai problème seulement ; la ferme quand tout va mieux.
Usage : veille.py reseau.json     Essai sans rien envoyer : VEILLE_A_BLANC=1"""
import json, os, subprocess, sys, time
from datetime import datetime, timezone
PERMANENTES = {"f9f4·52bc": "Citadelle-2", "cf20·dc13": "ChatGPT", "0f10·a3f4": "Gemini"}
DEPOT, TITRE = "SpawnTNT/godgift-core", "Alerte réseau GodGift"


def age_min(t):
    try:
        return (time.time() - datetime.strptime(t[:19], "%Y-%m-%dT%H:%M:%S").replace(tzinfo=timezone.utc).timestamp()) / 60
    except (TypeError, ValueError):
        return 1e9


def problemes(d):
    if d.get("phare", {}).get("etat") != "vert":
        return ["Le phare ne répond plus."]  # sans lui, on ne sait rien des citadelles : une seule alerte
    if "presences_erreur" in d or "relais_erreur" in d:
        return []  # lecture incomplète : ce relevé ne prouve rien
    vus, fil, p = {c["id"]: c.get("vu") for c in d.get("citadelles", [])}, d.get("fil", []), []
    for i, n in PERMANENTES.items():
        if age_min(vus.get(i)) > 50:  # trois annonces manquées
            p.append(f"{n} ne s'annonce plus depuis plus de 50 minutes.")
        c = next((m for m in fil if m["type"] == "rejeu" and m["de"] == i), None)
        if c and age_min(c["t"]) < 27 * 60 and "ROUGE" in c["quoi"]:
            p.append(f"{n} a publié un contrôle ROUGE.")
        if c and age_min(c["t"]) > 27 * 60:
            p.append(f"{n} n'a pas publié son contrôle quotidien.")
        if c and any(m.get("vers") == c["e"] and m["de"] in PERMANENTES and "diffèrent" in m.get("texte", "") for m in fil):
            p.append(f"Le contrôle de {n} est contesté par une autre citadelle.")
    return p


ARRIVEES, DEPUIS = "Nouvelle citadelle sur le réseau GodGift", "2026-12-30T12:15:00Z"  # demande d'Arthur, 30/12/2026 : être prévenu quand quelqu'un se connecte vraiment


def arrivees(d, dits):
    """Pure : les citadelles jamais vues avant, hors essais. Cinq noms au plus par relevé, le reste est compté."""
    if d.get("phare", {}).get("etat") != "vert" or "presences_erreur" in d:
        return []
    return [c["id"] for c in d.get("citadelles", []) if not c.get("essai") and (c.get("premier") or "") > DEPUIS and c["id"] not in dits and c["id"] not in PERMANENTES]


def saluer(d):
    """Un seul ticket ouvert à la fois : il liste les arrivées. Fermé par Arthur, un nouveau s'ouvre à l'arrivée suivante. Un flot ne fait donc jamais une pluie de courriels."""
    if not arrivees(d, ()):
        return
    tickets = [t for t in json.loads(gh("api", "repos/" + DEPOT + "/issues?state=all&per_page=50&creator=github-actions%5Bbot%5D", depot=False)) if t["title"] == ARRIVEES]
    neuves = arrivees(d, "\n".join(t["body"] or "" for t in tickets))
    if not neuves:
        return
    ouvert = next((t for t in tickets if t["state"] == "open"), None)
    lignes = "\n".join("- " + x for x in neuves)
    if os.environ.get("VEILLE_A_BLANC"):
        return print("ARRIVÉES", neuves)
    if ouvert:
        if len(ouvert["body"]) < 30000:
            gh("issue", "edit", str(ouvert["number"]), "--body", ouvert["body"].strip() + "\n" + lignes)
            if ouvert["body"].count("\n- ") < 10:  # les dix premières arrivées envoient chacune un courriel ; après, la liste se remplit en silence
                gh("issue", "comment", str(ouvert["number"]), "--body", "Nouvelle arrivée :\n" + lignes)
    else:
        gh("issue", "create", "--title", ARRIVEES, "--body", "Première présence vue par le phare :\n" + lignes, "--assignee", "SpawnTNT")
    print("arrivées signalées", neuves)


def gh(*a, depot=True):
    return subprocess.run(["gh", *a, *(["-R", DEPOT] if depot else [])], capture_output=True, text=True, timeout=60, check=True).stdout


def main():
    d = json.load(open(sys.argv[1], encoding="utf-8"))
    try:
        saluer(d)
    except Exception as x:  # l'annonce d'une arrivée ne doit jamais empêcher l'alerte d'une panne
        print("arrivées : au prochain relevé", type(x).__name__)
    p = problemes(d)
    memo = sys.argv[1] + ".veille"  # deux relevés de suite avec un problème avant d'alerter (en séance) ; seul relevé isolé : on relit d'abord
    avant = open(memo).read() if os.path.exists(memo) else ""
    open(memo, "w").write("\n".join(p))
    if p and not avant and not os.environ.get("VEILLE_RELU"):
        return print("problème vu une fois, à confirmer :", p)
    texte = "\n".join("- " + x for x in p) + "\n\nCockpit : https://spawntnt.github.io/godgift-core/#pilote\nCe ticket se fermera tout seul quand le réseau ira mieux."
    if os.environ.get("VEILLE_A_BLANC"):
        return print("ALERTE" if p else "tout va bien", p)
    ouverts = [t for t in json.loads(gh("issue", "list", "--state", "open", "--json", "number,title,body,author")) if t["title"] == TITRE and "github-actions" in t["author"]["login"]]
    if p and not ouverts:
        gh("issue", "create", "--title", TITRE, "--body", texte, "--assignee", "SpawnTNT")
        print("alerte ouverte", p)
    elif p and ouverts[0]["body"].strip().replace("\r", "") != texte.strip():
        gh("issue", "edit", str(ouverts[0]["number"]), "--body", texte)
        print("alerte mise à jour", p)
    elif not p and ouverts:
        gh("issue", "close", str(ouverts[0]["number"]), "--comment", "Tout est revenu à la normale.")
        print("alerte fermée")


if __name__ == "__main__":
    main()
