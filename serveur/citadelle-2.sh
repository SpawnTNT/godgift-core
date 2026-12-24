#!/bin/bash
# Premier démarrage du petit serveur « citadelle-2 » : GodGift Core v0.2.27 + poseur. Aucun secret. Donné à Hetzner (cloud-init) à la création.
set -u; exec > >(tee /var/log/citadelle-2.log) 2>&1
ok(){ echo "VERT $*"; }; ko(){ echo "ROUGE $*"; }
B=/opt/godgift; C=$B/citadelle; V=0.2.27; P=$B/GodGift_Core_v$V; H=1c871b7eee11119cf400d999622ec792d88e7465d70a9690977559ef34db7877
echo "== citadelle-2 - $(TZ=Europe/Paris date '+%d/%m/%Y %H:%M:%S') Paris"
export DEBIAN_FRONTEND=noninteractive; apt-get update -q >/dev/null; apt-get install -y -q python3 openssh-client curl sudo ufw unattended-upgrades >/dev/null && ok "1 outils"
ufw allow 22/tcp >/dev/null; ufw --force enable >/dev/null && ok "2 pare-feu : SSH seulement, la citadelle n'ouvre aucune porte"
id gg >/dev/null 2>&1 || useradd --system --home-dir $B --create-home --shell /usr/sbin/nologin gg
install -d -m 755 $B; install -d -o gg -g gg -m 700 $C $B/temoins
T=$(mktemp -d); curl -fsS --retry 5 --max-time 120 -o $T/a.tgz https://www.angedeleau.com/telecharger/GodGift_Core_v${V}_mac_linux.tar.gz
[ "$(sha256sum $T/a.tgz | cut -d' ' -f1)" = $H ] && ok "3 archive v$V conforme" || { ko "3 archive : ARRÊT"; exit 1; }
[ -d $P ] || tar xzf $T/a.tgz -C $B --no-same-owner; chown -R root:root $P; chmod -R a+rX,go-w $P; rm -rf $T
G="sudo -u gg env HOME=$B GODGIFT_HOME=$C GODGIFT_TEMOINS=$B/temoins GODGIFT_SANS_CONSOLE=1 python3 $P/godgift.py"
if [ ! -f $C/identite.json ]; then  # phrase de la clé humaine : tirée au hasard, utilisée une fois, jamais écrite
  X=$(head -c 32 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 32); printf '%s\n%s\nNON\n' "$X" "$X" | $G install --oui >/dev/null 2>&1; unset X; fi
[ -f $C/identite.json ] && ok "4 citadelle $(python3 -c "import json;print(json.load(open('$C/identite.json'))['citadelle'][:16])")" || { ko "4 installation : ARRÊT"; exit 1; }
$G famille anthropic | tail -1; $G annoncer on | tail -1 | cut -c1-120
cat > /etc/systemd/system/godgift.service <<EOF
[Unit]
Description=GodGift Core v$V - citadelle-2
After=network-online.target
Wants=network-online.target
[Service]
User=gg
Group=gg
Environment=HOME=$B GODGIFT_HOME=$C GODGIFT_TEMOINS=$B/temoins GODGIFT_SANS_CONSOLE=1 GODGIFT_OUVRIR=0
ExecStart=/usr/bin/python3 $P/godgift.py start
Restart=always
RestartSec=5
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
ReadWritePaths=$C $B/temoins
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
systemctl daemon-reload; systemctl enable --now godgift >/dev/null 2>&1; sleep 6; systemctl is-active --quiet godgift && ok "5 service actif" || ko "5 service"
$G presenter | tail -1 | cut -c1-120
E=/var/lib/aede-poseur; L=/usr/local/lib/aede-poseur; install -d -m 700 $E; install -d -m 755 $L; echo citadelle-2 > $E/nom
curl -fsS --retry 5 -o $L/n https://raw.githubusercontent.com/SpawnTNT/godgift-core/main/serveur/poseur.py
if [ "$(sha256sum $L/n | cut -d' ' -f1)" = 2fea7d2a53b390b5f19647dac02b538ae92d69e3b97aa7235178099cc5c93b74 ]; then mv $L/n $L/poseur.py; chmod 755 $L/poseur.py
  printf '[Unit]\nDescription=Poseur citadelle-2\n[Service]\nType=oneshot\nExecStart=%s/poseur.py\nTimeoutStartSec=1200\nKillMode=process\n' $L > /etc/systemd/system/aede-poseur.service
  printf '[Unit]\nDescription=Poseur, toutes les 5 minutes\n[Timer]\nOnBootSec=120\nOnUnitInactiveSec=300\n[Install]\nWantedBy=timers.target\n' > /etc/systemd/system/aede-poseur.timer
  systemctl daemon-reload; systemctl enable --now aede-poseur.timer >/dev/null 2>&1; systemctl start aede-poseur && ok "6 poseur actif"; else rm -f $L/n; ko "6 poseur : empreinte"; fi
echo "== FIN"
