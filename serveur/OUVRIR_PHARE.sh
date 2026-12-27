#!/bin/bash
# La citadelle permanente de ce serveur devient aussi un phare. Même script pour citadelle-2, citadelle-chatgpt et citadelle-gemini.
# Accord d'Arthur : 27/12/2026, 14 h 32. Ce qui change : trois réglages de la citadelle (publique, phare, lire les autres phares) et une porte, 8777.
# Deviennent lisibles par tous : la carte, les présences, les messages du réseau et le registre signé de cette citadelle. Le cockpit reste fermé (vérifié avant d'ouvrir).
# Un contrôle rouge : la porte se referme et les réglages d'avant reviennent. Aucun secret. Pour refermer plus tard : ufw delete allow 8777/tcp
set -u; umask 022
ok(){ echo "VERT $*"; }; ko(){ echo "ROUGE $*"; }
B=/opt/godgift; C=$B/citadelle; S=godgift; U=/etc/systemd/system; PORT=8777; N=$(hostname -s); G=$C/config.json; A=/var/lib/aede-phare; L=http://127.0.0.1:$PORT
echo "== Phare sur $N - $(TZ=Europe/Paris date '+%d/%m/%Y %H:%M:%S') Paris"
case "$N" in citadelle-2|citadelle-chatgpt|citadelle-gemini) ;; *) ko "0 serveur inattendu : rien touché"; exit 1;; esac
[ "$(id -u)" = 0 ] && [ -f $U/$S.service ] && [ -f $G ] && [ -f $C/identite.json ] && systemctl is-active --quiet $S || { ko "0 citadelle absente ou arrêtée : rien touché"; exit 1; }
# Pas pendant une mise à jour : le même verrou qu'elle
[ -d /var/lib/aede-maj-auto ] && { exec 9>/var/lib/aede-maj-auto/verrou; flock -w 600 9 || { ko "0 mise à jour en cours : rien touché"; exit 1; }; }
P=$(sed -n "s#^ExecStart=/usr/bin/python3 \($B/GodGift_Core_v[0-9.]*\)/godgift\.py start\$#\1#p" $U/$S.service)
[ -n "$P" ] && [ -f "$P/godgift.py" ] || { ko "1 service inattendu : rien touché"; exit 1; }
V=${P##*_v}; [ "$(printf '0.2.33\n%s\n' "$V" | sort -V | head -1)" = 0.2.33 ] && ok "1 programme v$V" || { ko "1 v$V : il faut la v0.2.33 ou plus, rien touché"; exit 1; }
IP=$(curl -fsS --retry 3 --max-time 10 http://169.254.169.254/hetzner/v1/metadata/public-ipv4 | tr -d '[:space:]')
python3 -c "import ipaddress,sys; sys.exit(0 if ipaddress.IPv4Address(sys.argv[1]).is_global else 1)" "$IP" 2>/dev/null && ok "2 adresse $IP" || { ko "2 adresse publique introuvable : rien touché"; exit 1; }
command -v ufw >/dev/null && ufw status | grep -q '^Status: active' && ok "3 pare-feu en marche" || { ko "3 pare-feu absent ou arrêté : rien touché"; exit 1; }
install -d -m 700 $A; [ -f $A/config.avant.json ] || { cp -p $G $A/config.neuf && mv $A/config.neuf $A/config.avant.json; } || { ko "4 copie des réglages : rien touché"; exit 1; }
retour(){ ko "$*"; ufw delete allow $PORT/tcp >/dev/null 2>&1; systemctl stop $S; cp -p $A/config.avant.json $G; systemctl start $S; sleep 6
  ufw status | grep -q "^$PORT/tcp" && echo "ATTENTION : la porte $PORT est encore dans le pare-feu" || echo "porte $PORT fermée"
  systemctl is-active --quiet $S && echo "RETOUR FAIT : réglages d'avant, citadelle en marche" || echo "RETOUR : réglages d'avant, mais la citadelle ne redémarre pas"; exit 1; }
systemctl stop $S   # la citadelle n'écrit pas ses réglages en même temps que nous
(cd / && sudo -u gg env HOME=$B GODGIFT_HOME=$C GODGIFT_TEMOINS=$B/temoins GODGIFT_SANS_CONSOLE=1 python3 -B - "$P/godgift.py" "http://$IP:$PORT" <<'PY'
import importlib.util, sys
s = importlib.util.spec_from_file_location("g", sys.argv[1]); g = importlib.util.module_from_spec(s); s.loader.exec_module(g)
g.regler_public(True, sys.argv[2]); g.regler_phare(True); g.regler_phares_reseau(True)
c = g.read_json(g.P("config.json"), {})
assert c.get("public") is True and c.get("phare") is True and c.get("phares_reseau") is True and c.get("url_publique") == sys.argv[2]
PY
) && ok "4 réglages de phare écrits" || retour "4 réglages refusés"
systemctl start $S; for i in $(seq 1 30); do sleep 1; curl -fs --max-time 5 -o /dev/null $L/gg/carte && break; done
systemctl is-active --quiet $S && ok "5 citadelle en marche" || retour "5 la citadelle ne démarre pas"
curl -s --max-time 10 $L/gg/carte | python3 -c "
import json,sys
c=json.load(sys.stdin); i=json.load(open('$C/identite.json'))['citadelle']
sys.exit(0 if c['citadelle']==i and c['phare'] is True and c['url']=='http://$IP:$PORT' and c['version'].startswith('$V') else 1)" && ok "6 carte signée : même identité, phare annoncé à http://$IP:$PORT" || retour "6 carte inattendue"
code(){ curl -s -o /dev/null --max-time 10 -w '%{http_code}' "$@"; }
[ "$(code $L/gg/presences)" = 200 ] && [ "$(code "$L/gg/relais?depuis=0")" = 200 ] && ok "7 présences et messages servis" || retour "7 présences ou messages non servis"
# Vu d'Internet : par la vraie adresse, le cockpit et ses commandes doivent être refusés
for c in / /cockpit /installer /api/etat /api/reglages /api/propositions; do [ "$(code http://$IP:$PORT$c)" = 403 ] || retour "8 $c n'est pas refusé à l'extérieur"; done
[ "$(code -X POST -H 'Content-Type: application/json' -d '{}' http://$IP:$PORT/api/reglages)" = 403 ] || retour "8 une commande n'est pas refusée à l'extérieur"
ok "8 cockpit et commandes refusés à l'extérieur"
ufw allow $PORT/tcp >/dev/null && ufw status | grep -q "^$PORT/tcp .*ALLOW" && ok "9 porte $PORT ouverte" || retour "9 porte non ouverte"
sleep 5; systemctl is-active --quiet $S && ok "10 citadelle toujours en marche" || retour "10 citadelle arrêtée"
echo "== FIN : phare $N, http://$IP:$PORT"
