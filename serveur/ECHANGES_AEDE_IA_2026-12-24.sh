#!/bin/bash
# aede-ia : relève chaque minute les messages PUBLICS du phare vers ECHANGES_PHARE.json (dossier d'échange), pour le tableau de bord d'Arthur.
# Ajoute un petit script et une minuterie. Ne touche ni au phare ni au relevé des présences. Aucun secret, aucune signature.
# Retour arrière : systemctl disable --now aede-echanges.timer
set -u
L=/usr/local/lib/aede-echanges; U=/etc/systemd/system/aede-echanges
ok(){ echo "VERT $*"; }; ko(){ echo "ROUGE $*"; }
systemctl is-active --quiet godgift-phare || { ko "0 phare inactif : ARRÊT, rien touché"; exit 1; }
set -- $(sed -n 's/^ExecStart=.*pousser_presences.py //p' /etc/systemd/system/godgift-presences.service 2>/dev/null)  # accès Drive déjà en service
[ $# = 2 ] && [[ "$1" =~ ^[A-Za-z0-9_-]+:$ && "$2" =~ ^[A-Za-z0-9_-]+$ ]] || { ko "1 accès Drive introuvable : ARRÊT, rien touché"; exit 1; }
ok "1 dossier d'échange trouvé"
install -d -m 755 $L
cat > $L/releve.py <<'PYFIN'
#!/usr/bin/python3 -I
# Relève les messages PUBLICS du phare local (lecture seule) -> ECHANGES_PHARE.json dans le dossier d'échange du Drive. Aucun secret, aucune signature.
import json, subprocess, sys, urllib.request
from datetime import datetime, timezone
PHARE, REMOTE, DOSSIER = sys.argv[1], sys.argv[2], sys.argv[3]


def lire(p):
    with urllib.request.urlopen(PHARE + p, timeout=10) as r:
        return json.loads(r.read(4_000_000))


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
j = json.dumps(out, ensure_ascii=False, separators=(",", ":"))
if REMOTE == "-":
    print(j)
else:
    subprocess.run(["rclone", "rcat", REMOTE + "ECHANGES_PHARE.json", "--drive-root-folder-id", DOSSIER], input=j.encode(), timeout=50, check=True)
PYFIN
chmod 755 $L/releve.py
cat > $U.service <<EOF
[Unit]
Description=Echanges du phare vers le Drive (lecture seule du phare)
After=network-online.target
[Service]
Type=oneshot
User=claude
ExecStart=$L/releve.py http://127.0.0.1:8790 $1 $2
TimeoutStartSec=90
NoNewPrivileges=yes
PrivateTmp=yes
MemoryMax=300M
EOF
cat > $U.timer <<'EOF'
[Unit]
Description=Echanges du phare, chaque minute
[Timer]
OnBootSec=90
OnUnitInactiveSec=60
AccuracySec=5
[Install]
WantedBy=timers.target
EOF
systemctl daemon-reload
if systemctl start aede-echanges.service; then ok "2 premier relevé déposé"; else
  ko "2 premier relevé : $(journalctl -u aede-echanges -n 6 --no-pager | tail -3) - RETRAIT"; rm -f $U.service $U.timer $L/releve.py; systemctl daemon-reload; exit 1; fi
systemctl enable --now aede-echanges.timer >/dev/null 2>&1; systemctl is-active --quiet aede-echanges.timer && ok "3 minuterie active" || { ko "3 minuterie"; exit 1; }
systemctl is-active --quiet godgift-phare && ok "4 phare toujours actif"
$L/releve.py http://127.0.0.1:8790 - - | head -c 1500; echo
