#!/bin/bash
# aede-ia : les citadelles d'essai ne passent plus pour des arrivants au cockpit. Une ligne change dans le script qui écrit PRESENCES_PHARE.json :
# il lit enfin la mention « essai » que chaque citadelle d'essai porte dans sa carte signée. Le phare, ses clés et le réseau ne sont pas touchés.
# Un contrôle rouge : l'ancien script est remis. Demande d'Arthur : cockpit des arrivants juste (29/12/2026).
set -u; umask 022; export LC_ALL=C.UTF-8 TZ=Europe/Paris
F=${ESSAI_F:-/opt/godgift-presences/pousser_presences.py}; URL=${ESSAI_URL:-http://127.0.0.1:8790/gg/presences}; S=godgift-presences.service
ok(){ echo "VERT $*"; }; ko(){ echo "ROUGE $*"; }
echo "== Essais et arrivants - $(date '+%d/%m/%Y %H:%M:%S') Paris"
[ -f "$F" ] && [ ! -L "$F" ] || { ko "1 script introuvable : rien touché"; exit 1; }
if grep -q 'c.get("test") is True' "$F"; then ok "1 déjà corrigé, rien à faire"; exit 0; fi
[ "$(grep -c 'cid in essais' "$F")" = 1 ] && grep -q '^ *c = p.get("carte", {})' "$F" || { ko "1 le script n'est pas celui attendu : rien touché"; grep -n 'essai' "$F" | cut -c1-200 | head -8; exit 1; }
ok "1 ligne à corriger trouvée, une seule"
A=$(mktemp "$F.avant.XXXXXX") && cp -p "$F" "$A" && N=$(mktemp "$F.neuf.XXXXXX") || { ko "2 copie impossible : rien touché"; exit 1; }
sed 's/cid in essais/(cid in essais or c.get("test") is True)/' "$F" > "$N"
python3 -I -c 'import ast,sys; ast.parse(open(sys.argv[1], encoding="utf-8").read())' "$N" && [ "$(diff "$A" "$N" | grep -c '^>')" = 1 ] || { rm -f "$N" "$A"; ko "2 texte corrigé refusé : rien touché"; exit 1; }
chmod --reference="$F" "$N"; chown --reference="$F" "$N"; mv "$N" "$F"; ok "2 une seule ligne changée"
retour(){ mv "$A" "$F"; ko "$1 : ancien script remis"; exit 1; }
[ -n "${ESSAI_F:-}" ] || systemctl start $S || retour "3 le passage a échoué"
ok "3 premier passage réussi avec le script corrigé"
python3 -I - "$URL" <<'PY' || retour "4 lecture du phare impossible"
import json, sys, urllib.request
p = json.loads(urllib.request.urlopen(sys.argv[1], timeout=10).read()); e = sum(x.get("carte", {}).get("test") is True for x in p)
print(f"VERT 4 le phare voit {len(p)} citadelles, dont {e} d'essai, maintenant signalées")
PY
rm -f "$A"; echo "== FIN VERTE $(date +%T)"
