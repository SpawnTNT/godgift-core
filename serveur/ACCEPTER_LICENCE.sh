#!/bin/bash
# La mise à jour automatique accepte le fichier LICENSE (AGPL), présent depuis la v0.2.34. Même script pour les quatre serveurs.
# Une seule ligne ajoutée au contrôle : LICENSE n'est admis que s'il est écrit dans le manifeste, lui-même couvert par la signature d'Arthur. Tout autre fichier en plus reste refusé.
# Puis la mise à jour normale est lancée une fois : si la nouvelle version ne tient pas, elle remet d'elle-même celle d'avant.
set -u; umask 022
ok(){ echo "VERT $*"; }; ko(){ echo "ROUGE $*"; }
F=/usr/local/lib/aede-maj-auto/maj_auto.py; U=/etc/systemd/system; V=0.2.34
echo "== Licence acceptée sur $(hostname -s) - $(TZ=Europe/Paris date '+%d/%m/%Y %H:%M:%S') Paris"
if [ -f $U/godgift-phare.service ]; then S=godgift-phare; elif [ -f $U/godgift.service ]; then S=godgift; else ko "0 aucune citadelle : rien touché"; exit 1; fi
[ "$(id -u)" = 0 ] && [ -f $F ] || { ko "0 mise à jour automatique absente : rien touché"; exit 1; }
exec 9>/var/lib/aede-maj-auto/verrou; flock -w 600 9 || { ko "0 mise à jour en cours : rien touché"; exit 1; }
python3 -B - $F <<'PY'
import os, sys
f = sys.argv[1]; t = open(f, encoding="utf-8").read()
a = '    manifeste = fichier_de_l_exe(signe, "MANIFEST.sha256")\n'
n = '    FICHIERS = (["LICENSE"] if b"  LICENSE" in manifeste else []) + globals()["FICHIERS"]  # depuis la v0.2.34\n'
if a + n in t: print("déjà fait"); sys.exit(0)
if t.count(a) != 1 or t.count("FICHIERS = ") != 1: sys.exit("programme inattendu")
t = t.replace(a, a + n); compile(t, f, "exec")
with open(f + ".neuf", "w", encoding="utf-8") as g: g.write(t)
os.chmod(f + ".neuf", 0o755); os.replace(f + ".neuf", f)
PY
[ $? = 0 ] && ok "1 contrôle mis à jour" || { ko "1 programme inattendu : rien touché"; exit 1; }
exec 9>&-
systemctl start aede-maj-auto.service; systemctl daemon-reload
A=$(grep -o 'GodGift_Core_v[0-9.]*[0-9]' $U/$S.service | head -1)
[ "$A" = "GodGift_Core_v$V" ] && ok "2 $S en v$V" || ko "2 $S en ${A##*_v} : $(journalctl -u aede-maj-auto -n 12 --no-pager -o cat | grep -E 'ROUGE|rien|coup' | tail -1)"
systemctl is-active --quiet $S && ok "3 $S en marche" || { ko "3 $S arrêté"; exit 1; }
[ "$A" = "GodGift_Core_v$V" ] || exit 1
echo "== FIN"
