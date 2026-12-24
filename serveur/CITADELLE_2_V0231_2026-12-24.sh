#!/bin/bash
# citadelle-2 : passe de la v0.2.27 à la v0.2.31 (archive du site, empreinte vérifiée). Identité, clés et registre inchangés.
# Si la nouvelle version ne démarre pas ou si le registre n'est plus intact : retour automatique à la version d'avant.
set -u
B=${B:-/opt/godgift}; C=$B/citadelle; V=0.2.31; P=$B/GodGift_Core_v$V; U=${U:-/etc/systemd/system/godgift.service}
H=83389b8dd9e7bb605f0dd83c7f1a6496f8eabf7c93e30f5889ad905017c749c5
ok(){ echo "VERT $*"; }; ko(){ echo "ROUGE $*"; }
G(){ sudo -u gg env HOME=$B GODGIFT_HOME=$C GODGIFT_TEMOINS=$B/temoins GODGIFT_SANS_CONSOLE=1 python3 -B "$P/godgift.py" "$@"; }
A=$(sed -n 's|^ExecStart=/usr/bin/python3 \(/[A-Za-z0-9_./]*\)/godgift.py start$|\1|p' $U)
[ -n "$A" ] && [ -f "$A/godgift.py" ] || { ko "1 service introuvable : ARRÊT, rien touché"; exit 1; }
if [ "$A" = "$P" ]; then  # relancé : on contrôle, on ne refait rien
  systemctl is-active --quiet godgift && G verify | grep -q intact && { ok "déjà en v$V, service actif, registre intact"; exit 0; }
  ko "déjà en v$V, mais service arrêté ou registre abîmé"; exit 1
fi
T=$(mktemp -d); curl -fsS --retry 5 --max-time 120 -o $T/a.tgz https://www.angedeleau.com/telecharger/GodGift_Core_v${V}_mac_linux.tar.gz
[ "$(sha256sum $T/a.tgz | cut -d' ' -f1)" = $H ] && ok "1 archive v$V conforme" || { ko "1 archive : ARRÊT, rien touché"; rm -rf $T; exit 1; }
chown root:root $B; rm -rf "$P"  # le dossier des programmes est à root ; citadelle et témoins restent à gg
tar xzf $T/a.tgz -C $B --no-same-owner; rm -rf $T; chown -R root:root "$P"; chmod -R a+rX,go-w "$P"
G verify | grep -q intact && ok "2 registre intact, lu par la v$V" || { ko "2 registre : ARRÊT, l'ancienne version continue"; exit 1; }
cp -p $U $U.avant; sed -i "s|$A/godgift.py|$P/godgift.py|; s|^Description=.*|Description=GodGift Core v$V - citadelle-2|" $U
systemctl daemon-reload; systemctl restart godgift; sleep 10; N=$(systemctl show -p NRestarts --value godgift); sleep 10
if systemctl is-active --quiet godgift && [ "$(systemctl show -p NRestarts --value godgift)" = "$N" ] && G verify | grep -q intact; then
  rm -f $U.avant; ok "3 service actif en v$V, registre intact"
else
  ko "3 v$V ne tient pas : RETOUR à la version d'avant"; mv $U.avant $U; systemctl daemon-reload; systemctl restart godgift; sleep 5
  systemctl is-active --quiet godgift && ok "retour réussi" || ko "retour"; exit 1
fi
G presenter | tail -1 | cut -c1-160
