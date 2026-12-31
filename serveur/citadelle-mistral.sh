#!/bin/bash
# Premier démarrage du serveur « citadelle-mistral », quatrième citadelle permanente. Aucun secret. À donner à Hetzner (Cloud config) à la création.
# En le donnant, Arthur fait rejoindre son réseau à cette citadelle. Mistral, lui, n'est relié qu'avec la clé qu'Arthur crée ensuite.
# Chaque script est lu à une version figée de GitHub et refusé si son empreinte diffère.
set -u; umask 022; exec > >(tee -a /var/log/citadelle-mistral.log) 2>&1
ok(){ echo "VERT $*"; }; ko(){ echo "ROUGE $*"; printf '\n  ARRET : %s\n' "$*" > /dev/tty1; exit 1; }
[ "$(id -u)" = 0 ] && [ "$(hostname -s)" = citadelle-mistral ] || ko "0 le serveur doit s'appeler citadelle-mistral"
D=$(mktemp -d); command -v curl >/dev/null || { apt-get update -q; apt-get install -y -q curl; } >/dev/null
prendre(){ curl -fsS --retry 8 --retry-delay 5 --max-time 90 -o "$D/$1" "https://raw.githubusercontent.com/SpawnTNT/godgift-core/bbf262befedca80279b9e73f03aed560d90d4497/serveur/$1" && [ "$(sha256sum "$D/$1" | cut -d' ' -f1)" = "$2" ] && ok "script $1 conforme" || ko "script $1 : illisible ou différent"; }
prendre CITADELLE_PERMANENTE.sh 633a07f7e875dc0eec4e0ec892248dceb9682a4580c30d3ecec14e23c5422df7
prendre ACCEPTER_LICENCE.sh f34e233f88caae1dfaaecaffbb96cd9a987d4113881bd45b91cf7d6dab499a57
prendre BRANCHER_MISTRAL.sh 33303ffecc4e386bca3127ee6137d19560243b8b146afae5e62f0923d4187dc6
bash "$D/CITADELLE_PERMANENTE.sh"; systemctl is-active --quiet godgift || ko "1 citadelle non installée (voir /var/log/citadelle-permanente.log)"
bash "$D/ACCEPTER_LICENCE.sh"; systemctl is-active --quiet godgift || ko "2 citadelle arrêtée après la mise à jour"
ok "2 citadelle en $(grep -o 'GodGift_Core_v[0-9.]*[0-9]' /etc/systemd/system/godgift.service | head -1)"
bash "$D/BRANCHER_MISTRAL.sh" || ko "3 branchement de Mistral"
rm -rf "$D"; echo "== FIN : l'écran du serveur montre l'adresse du coffre"
