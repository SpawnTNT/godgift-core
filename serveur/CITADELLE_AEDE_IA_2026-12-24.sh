#!/bin/bash
# Citadelle GodGift Core v0.2.27 sur aede-ia, À CÔTÉ du phare (compte, dossier et service à part). Lancé en root par le poseur, après l'accord d'Arthur.
# Aucun port ouvert : elle n'écoute que sur 127.0.0.1:8777. Le phare n'est pas touché. Aucun secret. Relançable sans danger.
set -u; umask 022
V=0.2.27; B=/opt/godgift-citadelle; C=$B/citadelle; T=$B/temoins; P=$B/GodGift_Core_v$V; S=/etc/systemd/system/godgift-citadelle.service
H=1c871b7eee11119cf400d999622ec792d88e7465d70a9690977559ef34db7877; U=ggcitadelle; PHARE=http://2.31.204.41:8790
ok(){ echo "VERT $*"; }; stop(){ echo "ROUGE $* : ARRÊT"; exit 1; }
echo "== Citadelle v$V sur $(hostname) - $(TZ=Europe/Paris date '+%d/%m/%Y %H:%M:%S') Paris"
[ "$(id -u)" = 0 ] && systemctl is-active --quiet godgift-phare || stop "0 il faut root, sur aede-ia, avec le phare en marche"
for c in python3 ssh-keygen curl sudo; do command -v $c >/dev/null || stop "0 $c absent"; done
systemctl is-active --quiet godgift-citadelle || ! curl -s -o /dev/null --max-time 3 http://127.0.0.1:8777/ || stop "0 le port 8777 sert déjà à autre chose"
id $U >/dev/null 2>&1 || useradd --system --home-dir $B --no-create-home --shell /usr/sbin/nologin $U || stop "1 compte $U"
install -d -m 755 $B && install -d -o $U -g $U -m 700 $C $T || stop "1 dossiers"
if [ ! -d $P ]; then
  D=$(mktemp -d); curl -fsS --retry 3 --max-time 120 -o $D/a.tgz https://www.angedeleau.com/telecharger/GodGift_Core_v${V}_mac_linux.tar.gz
  [ "$(sha256sum $D/a.tgz | cut -d' ' -f1)" = $H ] && tar xzf $D/a.tgz -C $D --no-same-owner && mv $D/GodGift_Core_v$V $P; rm -rf $D
fi
[ -d $P ] && (cd $P && sha256sum -c --quiet MANIFEST.sha256) >/dev/null 2>&1 || stop "1 archive ou manifeste"
chown -R root:root $P; chmod -R a+rX,go-w $P; ok "1 programme v$V conforme"
g(){ sudo -u $U env HOME=$B GODGIFT_HOME=$C GODGIFT_TEMOINS=$T GODGIFT_SANS_CONSOLE=1 GODGIFT_OUVRIR=0 python3 $P/godgift.py "$@"; }
if [ ! -f $C/identite.json ]; then  # phrase de la clé humaine : tirée au hasard, utilisée une fois, jamais écrite
  X=$(head -c 48 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 32); printf '%s\n%s\nNON\n' "$X" "$X" | g install --oui >/dev/null 2>&1; unset X
fi
ID=$(python3 -c "import json;print(json.load(open('$C/identite.json'))['citadelle'][:16])" 2>/dev/null); [ ${#ID} = 16 ] || stop "2 identité"
grep -q premiere_pierre $C/registre.jsonl || stop "2 installation incomplète (première pierre absente)"
ok "2 identité $ID"; (cd / && g annoncer on) >/dev/null 2>&1 || stop "2 annonce au phare"
AVANT=; systemctl is-active --quiet godgift-citadelle && AVANT=1  # relance : on ne retire jamais une citadelle qui marchait
cat > $S <<EOF
[Unit]
Description=GodGift Core v$V - citadelle d'aede-ia (à côté du phare)
After=network-online.target godgift-phare.service
Wants=network-online.target
[Service]
User=$U
Group=$U
WorkingDirectory=$B
Environment=HOME=$B GODGIFT_HOME=$C GODGIFT_TEMOINS=$T GODGIFT_SANS_CONSOLE=1 GODGIFT_OUVRIR=0
ExecStart=/usr/bin/python3 $P/godgift.py start
Restart=always
RestartSec=5
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
ReadWritePaths=$C $T
PrivateTmp=yes
PrivateDevices=yes
ProtectKernelTunables=yes
ProtectKernelModules=yes
ProtectControlGroups=yes
RestrictSUIDSGID=yes
LockPersonality=yes
MemoryMax=400M
TasksMax=128
[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload; systemctl enable godgift-citadelle >/dev/null 2>&1; systemctl restart godgift-citadelle
retour(){ [ -n "$AVANT" ] && stop "$1 (elle tournait déjà : service laissé en place)"; systemctl disable --now godgift-citadelle >/dev/null 2>&1; rm -f $S; systemctl daemon-reload; stop "$1 (service retiré, données gardées dans $C)"; }
for i in $(seq 20); do sleep 1; curl -s -o /dev/null --max-time 2 http://127.0.0.1:8777/ && break; done
systemctl is-active --quiet godgift-citadelle && curl -s -o /dev/null --max-time 3 http://127.0.0.1:8777/ && ok "3 service actif" || retour "3 service"
curl -s -o /dev/null --max-time 3 http://2.31.204.41:8777/ && retour "4 la citadelle répond hors du serveur"; ok "4 aucune porte ouverte"
VU=; for i in $(seq 30); do curl -s --max-time 5 $PHARE/gg/presences | grep -q "$ID" && { VU=1; break; }; sleep 5; done
[ -n "$VU" ] && ok "5 vue par le phare" || retour "5 pas vue par le phare en 150 s"
systemctl is-active --quiet godgift-phare && ok "6 phare toujours actif" || stop "6 phare : voir journalctl -u godgift-phare"
echo "== FIN - retirer : systemctl disable --now godgift-citadelle"
