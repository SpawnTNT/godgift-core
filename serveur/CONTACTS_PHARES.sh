#!/bin/bash
# aede-ia : le relevé des échanges (chaque minute, vers ECHANGES_PHARE.json) porte aussi les contacts directs entre les quatre phares, pour les étincelles du cockpit d'Arthur (31/12/2026).
# Un seul fichier change : releve.py. Il ne lit que des pages publiques. Ni le phare, ni ses clés, ni la minuterie ne sont touchés. Un contrôle rouge : l'ancien relevé est remis.
set -u; umask 022; export LC_ALL=C.UTF-8 TZ=Europe/Paris
F=${ESSAI_F:-/usr/local/lib/aede-echanges/releve.py}; S=aede-echanges
ok(){ echo "VERT $*"; }; ko(){ echo "ROUGE $*"; }
echo "== Contacts entre phares - $(date '+%d/%m/%Y %H:%M:%S') Paris"
[ -f "$F" ] && [ ! -L "$F" ] && grep -q 'ECHANGES_PHARE.json' "$F" || { ko "1 relevé des échanges introuvable : rien touché"; exit 1; }
ok "1 relevé en place"
A=$(mktemp "$F.avant.XXXXXX") && cp -p "$F" "$A" && N=$(mktemp "$F.neuf.XXXXXX") || { ko "2 copie impossible : rien touché"; exit 1; }
cat > "$N" <<'PYFIN'
#!/usr/bin/python3 -I
# Relève les messages PUBLICS du phare local (lecture seule) -> ECHANGES_PHARE.json dans le dossier d'échange du Drive. Aucun secret, aucune signature.
import json, re, subprocess, sys, urllib.request
from datetime import datetime, timedelta, timezone
PHARE, REMOTE, DOSSIER = sys.argv[1], sys.argv[2], sys.argv[3]
PHARES = sys.argv[4].split(",") if len(sys.argv) > 4 else [PHARE, "http://5.222.107.198:8777", "http://2.31.6.125:8777", "http://2.31.9.179:8777"]
CID, HEURE = re.compile(r"[0-9a-f]{4}·[0-9a-f]{4}"), re.compile(r"\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ")


def lire(p):
    with urllib.request.urlopen(PHARE + p, timeout=10) as r:
        return json.loads(r.read(4_000_000))


def pouls():
    """À qui chaque phare vient de parler, et quand (v0.2.39 et suivantes ; avant, l'adresse n'existe pas : rien). Un phare muet n'empêche pas les autres ; tout ce qui n'a pas la forme attendue est jeté."""
    L, tot = [], (datetime.now(timezone.utc) - timedelta(seconds=100)).strftime("%Y-%m-%dT%H:%M:%SZ")
    for u in PHARES:
        try:
            with urllib.request.urlopen(u + "/gg/pouls", timeout=4) as r:
                p = json.loads(r.read(20_000))
            de = court(p["citadelle"])
            for x in p["contacts"][-64:]:
                a, t = court(x["a"]), str(x["t"])
                if CID.fullmatch(de) and CID.fullmatch(a) and a != de and HEURE.fullmatch(t) and t >= tot:
                    L.append({"de": de, "a": a, "t": t})
        except Exception:
            continue
    return sorted(L, key=lambda x: x["t"])


def court(c):
    c = str(c or "")
    return c[:4] + "·" + c[4:8]


def iso(ms):
    return datetime.fromtimestamp(ms / 1000, timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ") if ms > 10 ** 12 else None  # avant la v0.2.25 : simple rang


out = {"maj": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), "etat": "vert", "messages": []}
try:
    depuis = 0
    for _ in range(50):  # pages de 200 messages
        r = lire("/gg/relais?depuis=%d" % depuis)
        for x in r["messages"]:
            m, c = x["m"], x["m"]["corps"]
            out["messages"].append({"id": x["e"], "recu": iso(x["seq"]), "t": m["t"], "de": court(m["de"]["citadelle"]), "version": m["de"].get("version"),
                                    "type": m["type"], "titre": str(c.get("sujet") or c.get("titre") or c.get("resume") or c.get("banc") or "")[:120],
                                    "texte": str(c.get("texte") or c.get("note") or "")[:600], "verdict": c.get("verdict"),
                                    "vers": c.get("reponse_a") or c.get("proposition") or c.get("resultat")})
        if not r["messages"] or r["curseur"] <= depuis:
            break
        depuis = r["curseur"]
    out["total"] = len(out["messages"])
    out["messages"] = out["messages"][-60:]
except Exception as e:
    out.update(etat="rouge", erreur=type(e).__name__)
out["contacts"] = pouls()
j = json.dumps(out, ensure_ascii=False, separators=(",", ":"))
if REMOTE == "-":
    print(j)
else:
    subprocess.run(["rclone", "rcat", REMOTE + "ECHANGES_PHARE.json", "--drive-root-folder-id", DOSSIER], input=j.encode(), timeout=50, check=True)
PYFIN
python3 -I -c 'import ast,sys; ast.parse(open(sys.argv[1], encoding="utf-8").read())' "$N" && ok "2 nouveau relevé lisible" || { rm -f "$N" "$A"; ko "2 nouveau relevé illisible : rien touché"; exit 1; }
chmod --reference="$A" "$N"; chown --reference="$A" "$N"; mv "$N" "$F"
retour(){ mv "$A" "$F"; [ -n "${ESSAI_F:-}" ] || systemctl start $S.service; ko "$1 : ancien relevé remis"; exit 1; }
"$F" ${ESSAI_URL:-http://127.0.0.1:8790} - - ${ESSAI_PHARES:-} | python3 -I -c '
import json,sys
d=json.load(sys.stdin); assert d["etat"]=="vert" and isinstance(d["contacts"],list) and d["total"]>=len(d["messages"])
c=d["contacts"]; print("VERT 3 relevé essayé :",d["total"],"messages,",len(c),"contacts directs,",len({(x["de"],x["a"]) for x in c}),"liaisons")' || retour "3 le nouveau relevé échoue"
[ -n "${ESSAI_F:-}" ] || { systemctl start $S.service && systemctl is-active --quiet $S.timer; } || retour "4 dépôt au Drive"
ok "4 déposé au Drive, minuterie active"; rm -f "$A"; echo "== FIN VERTE $(date +%T)"
