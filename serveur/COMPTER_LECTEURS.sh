#!/bin/bash
# Tour de guet du phare (aede-ia seulement) : combien d'adresses reviennent lire le phare, comme le fait chaque GodGift Core allumé, même sans avoir rejoint le réseau.
# Demande d'Arthur, 27/12/2026, 21 h 50. Le noyau note les adresses qui ouvrent la porte 8790 ; toutes les 20 minutes on compte, puis on efface.
# Aucune adresse n'est écrite sur le disque ni envoyée : seulement des nombres, dans GUET_PHARE.json (dossier d'échange du Drive). La table ne bloque JAMAIS rien (politique « accept »).
# Le phare et le pare-feu d'aujourd'hui ne sont pas modifiés. Arrêt : systemctl disable --now aede-guet.timer; nft delete table inet aede_guet
set -u; umask 022
ok(){ echo "VERT $*"; }; ko(){ echo "ROUGE $*"; }
L=/usr/local/lib/aede-guet; U=/etc/systemd/system/aede-guet
echo "== Tour de guet du phare - $(TZ=Europe/Paris date '+%d/%m/%Y %H:%M:%S') Paris"
[ "$(id -u)" = 0 ] && systemctl is-active --quiet godgift-phare || { ko "0 ce n'est pas le phare, ou il est arrêté : rien touché"; exit 1; }
NFT=$(command -v nft) && [ "$NFT" = /usr/sbin/nft ] || { ko "0 outil nft absent : rien touché"; exit 1; }
set -- $(sed -n 's/^ExecStart=.*pousser_presences.py //p' /etc/systemd/system/godgift-presences.service 2>/dev/null)  # accès Drive déjà en service
[ $# = 2 ] && [[ "$1" =~ ^[A-Za-z0-9_-]+:$ && "$2" =~ ^[A-Za-z0-9_-]+$ ]] || { ko "1 accès Drive introuvable : rien touché"; exit 1; }
ok "1 phare en marche, dossier d'échange trouvé"
AVANT=$(nft list ruleset | sed -E 's/packets [0-9]+ bytes [0-9]+//; s/expires [0-9a-z]+//' | sha256sum)
install -d -m 755 $L
cat > $L/guet.py.neuf <<'PYGUET'
#!/usr/bin/python3 -I
"""Compte les adresses qui reviennent lire le phare. Usage : guet.py <remote:> <dossier Drive>    Essai : remote « - » écrit à l'écran."""
import hashlib, ipaddress, json, os, secrets, subprocess, sys, time
from datetime import datetime, timezone
NFT, TABLE, SET = "/usr/sbin/nft", "aede_guet", "vus"
ETAT = os.environ["RUNTIME_DIRECTORY"] + "/etat.json"  # en mémoire vive : disparaît à l'arrêt du serveur
REGLES = """table inet aede_guet {
  set vus {
    type ipv4_addr
    size 8192
    flags dynamic,timeout
    timeout 1h
  }
  chain entree {
    type filter hook input priority -350; policy accept;
    tcp dport 8790 tcp flags & (syn | ack) == syn update @vus { ip saddr counter }
  }
}
"""
NOUS = {"2.31.204.41"}  # le phare lui-même
SERVEURS = {"5.222.107.198", "2.31.6.125", "2.31.9.179"}  # les trois citadelles permanentes : elles doivent être vues, c'est le contrôle du compteur
CLOUDFLARE = [ipaddress.ip_network(x) for x in "173.245.48.0/20 103.21.244.0/22 103.22.200.0/22 103.31.4.0/22 141.101.64.0/18 108.162.192.0/18 190.93.240.0/20 188.114.96.0/20 197.234.240.0/22 198.41.128.0/17 162.158.0.0/15 104.16.0.0/13 104.24.0.0/14 172.64.0.0/13 131.0.72.0/22".split()]
FENETRE, GARDEES, VUES, TROP, COURTE, TAILLE = 1200, 4, 3, 45, 900, 8192  # un programme lit tous les quarts d'heure : vu 3 fois sur 4 fenêtres de 20 min. Au-delà de 45 ouvertures par fenêtre : « très actif », le relevé du cockpit (chaque minute) OU une citadelle qui a rejoint le réseau


def nft(*a, entree=None):
    return subprocess.run([NFT, *a], input=entree, capture_output=True, text=True, timeout=20)


def lire():
    """{adresse: ouvertures} depuis le dernier passage, puis remise à zéro. None si la table vient d'être créée."""
    r = nft("-j", "list", "set", "inet", TABLE, SET)
    if r.returncode:
        nft("-f", "-", entree=REGLES).check_returncode()
        return None
    vus = {}
    for x in json.loads(r.stdout)["nftables"]:
        for e in (x.get("set") or {}).get("elem") or []:
            e = e.get("elem", e) if isinstance(e, dict) else {}
            if isinstance(e.get("val"), str):
                vus[e["val"]] = int((e.get("counter") or {}).get("packets", 1))
    nft("flush", "set", "inet", TABLE, SET).check_returncode()
    return vus


def compter(etat, vus, t):
    """Range la fenêtre sous forme d'empreintes salées, garde les 4 dernières, rend des nombres seulement."""
    f = {"serveurs": 0, "autres": {}, "plein": len(vus) >= TAILLE - 200}
    for a, n in vus.items():
        i = ipaddress.ip_address(a)
        if a in SERVEURS:
            f["serveurs"] += 1
        elif a not in NOUS and i.is_global and not any(i in r for r in CLOUDFLARE):
            f["autres"][hashlib.sha256((etat["sel"] + a).encode()).hexdigest()[:20]] = n
    etat["fenetres"] = (etat["fenetres"] + [f])[-GARDEES:]
    par, plein = {}, any(w["plein"] for w in etat["fenetres"])
    for w in etat["fenetres"]:
        for k, n in w["autres"].items():
            par.setdefault(k, []).append(n)
    reguliers = [v for v in par.values() if len(v) >= VUES]
    return {"maj": datetime.fromtimestamp(t, timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), "fenetres": len(etat["fenetres"]), "pret": len(etat["fenetres"]) == GARDEES and not plein, "table_pleine": plein,
            "serveurs_vus": f["serveurs"], "programmes": sum(1 for v in reguliers if max(v) <= TROP), "tres_actifs": sum(1 for v in reguliers if max(v) > TROP),
            "rythmes": sorted((round(sum(v) / len(v)) for v in reguliers))[:50], "de_passage": len(par) - len(reguliers),
            "note": "programmes = adresses qui reviennent comme un GodGift Core allumé. Deux ordinateurs derrière la même box comptent pour un, et la box d'Arthur compte si son programme est allumé. tres_actifs = relevé du cockpit ou citadelle qui a rejoint le réseau : ne jamais conclure « personne » sans le regarder. Indice, pas une preuve."}


def deposer(remote, dossier, sortie):
    if remote == "-":
        print(json.dumps(sortie, ensure_ascii=False))
        return
    try:
        r = subprocess.run(["/usr/sbin/runuser", "-u", "claude", "--", "rclone", "rcat", remote + "GUET_PHARE.json", "--drive-root-folder-id", dossier], input=json.dumps(sortie, ensure_ascii=False).encode(), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=60, cwd="/").returncode
    except (OSError, subprocess.TimeoutExpired):
        r = -1
    if r:
        sys.exit("dépôt Drive refusé (code %d)" % r)  # sans recopier la commande : elle contient l'identifiant du dossier
    print("compte déposé :", sortie["fenetres"], "fenêtre(s)")


def main():
    remote, dossier = sys.argv[1:3]
    try:
        etat = json.load(open(ETAT))
        if not (isinstance(etat.get("sel"), str) and isinstance(etat.get("fenetres"), list)) or time.time() - etat["t"] > 3 * FENETRE:
            raise ValueError
    except (OSError, ValueError, KeyError, AttributeError, TypeError):
        etat = {"sel": secrets.token_hex(16), "fenetres": [], "t": 0}
    t = time.time()
    if 0 <= t - etat["t"] < COURTE and not nft("list", "set", "inet", TABLE, SET).returncode:  # passage trop rapproché : une fenêtre courte ferait croire qu'un programme allumé est absent
        if etat["fenetres"]:
            print("passage trop rapproché : rien compté")
            return
        deposer(remote, dossier, {"maj": datetime.fromtimestamp(t, timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), "fenetres": 0, "pret": False, "note": "compteur en route, première réponse dans 1 h 20"})
        return
    vus, neuf = lire(), not etat["t"]
    etat["t"] = time.time()
    if vus is None or neuf:
        etat["fenetres"], sortie = [], None
    else:
        sortie = compter(etat, vus, etat["t"])
    with open(os.open(ETAT + ".neuf", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
        json.dump(etat, f)
    os.replace(ETAT + ".neuf", ETAT)
    if sortie is None:
        print("table prête, premier compte dans 20 minutes")
    else:
        deposer(remote, dossier, sortie)


if __name__ == "__main__":
    main()
PYGUET
python3 -c "import ast,sys; ast.parse(open(sys.argv[1],encoding='utf-8').read())" $L/guet.py.neuf && mv -f $L/guet.py.neuf $L/guet.py && chmod 755 $L/guet.py && ok "2 programme écrit" || { ko "2 programme illisible : rien lancé"; exit 1; }
cat > $U.service <<EOF
[Unit]
Description=Tour de guet du phare : compte des programmes allumés
After=network-online.target
[Service]
Type=oneshot
ExecStart=$L/guet.py $1 $2
RuntimeDirectory=aede-guet
RuntimeDirectoryMode=0700
RuntimeDirectoryPreserve=yes
TimeoutStartSec=120
PrivateTmp=yes
MemoryMax=200M
EOF
cat > $U.timer <<'EOF'
[Unit]
Description=Tour de guet du phare, toutes les 20 minutes
[Timer]
OnActiveSec=1200
OnBootSec=120
OnUnitActiveSec=1200
AccuracySec=5
[Install]
WantedBy=timers.target
EOF
systemctl daemon-reload
retirer(){ ko "$*"; systemctl disable --now aede-guet.timer >/dev/null 2>&1; nft delete table inet aede_guet 2>/dev/null; rm -f $U.service $U.timer $L/guet.py; rm -rf /run/aede-guet; systemctl daemon-reload; echo "RETOUR FAIT : tour de guet retirée, phare inchangé"; exit 1; }
nft delete table inet aede_guet 2>/dev/null; rm -rf /run/aede-guet
systemctl start aede-guet.service && nft list table inet aede_guet >/dev/null 2>&1 && ok "3 table posée" || retirer "3 table : $(journalctl -u aede-guet -n 4 --no-pager -o cat | tail -2)"
nft list chain inet aede_guet entree | grep -q 'policy accept' && ! nft list table inet aede_guet | grep -qE 'drop|reject' && ok "4 la table ne bloque rien" || retirer "4 table inattendue"
[ "$(nft list ruleset | awk '/^table inet aede_guet /{s=1} !s{print} s&&/^}/{s=0}' | sed -E 's/packets [0-9]+ bytes [0-9]+//; s/expires [0-9a-z]+//' | sha256sum)" = "$AVANT" ] && ok "5 pare-feu d'avant inchangé" || echo "INFO 5 le pare-feu a bougé pendant la pose (bannissements automatiques ?) : à relire"
curl -s -o /dev/null --max-time 10 http://127.0.0.1:8790/gg/carte && ok "6 phare toujours lisible" || retirer "6 phare muet"
systemctl start aede-guet.service && ok "7 premier dépôt dans le Drive" || retirer "7 dépôt : $(journalctl -u aede-guet -n 4 --no-pager -o cat | tail -2)"
systemctl enable --now aede-guet.timer >/dev/null 2>&1; systemctl is-active --quiet aede-guet.timer && ok "8 un compte toutes les 20 minutes" || retirer "8 minuterie"
systemctl is-active --quiet godgift-phare && ok "9 phare toujours en marche"
echo "== FIN : réponse fiable dans 1 h 20 environ"
