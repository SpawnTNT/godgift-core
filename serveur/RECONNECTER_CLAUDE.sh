#!/bin/bash
# citadelle-2 : le jeton de Claude a été révoqué (compte rendu du 31/12/2026, 14 h 36). Ce geste demande un NOUVEAU lien de connexion au programme officiel de Claude, déjà en place.
# Arthur approuve lui-même chez Claude ; le code obtenu revient CHIFFRÉ pour ce serveur seul (cle.html), comme le 25/12. Ni code ni jeton n'est affiché ou envoyé.
# Le lien et le coffre (publics) repartent SIGNÉS par la citadelle : un faux compte rendu ne peut pas faire approuver le lien d'un autre. aede-ia le recopie dans le Drive.
# Si le jeton marche encore : rien n'est touché. Sans lien obtenu : tout est remis comme avant.
set -u; umask 077; export LC_ALL=C.UTF-8 TZ=Europe/Paris
R=${ESSAI_R:-}; N=${ESSAI_N:-$(cat /var/lib/aede-poseur/nom 2>/dev/null)}; SITE=${SITE_ESSAI:-https://www.angedeleau.com/api/gestes}
I=$R/var/lib/aede-ia; K=$R/var/lib/aede-coffre; L=$R/usr/local/lib/aede-ia; X=${ESSAI_X:-/opt/claude-2.1.352/claude}; D=$(mktemp -d) || exit 1; trap 'rm -rf "$D"' EXIT; chmod 755 "$D"
H=$(python3 -I -c 'import json,sys; v=json.load(open(sys.argv[1]))["vus"]; print(max(v, key=v.get)[:32])' $R/var/lib/aede-poseur/face.json 2>/dev/null); [[ "$H" =~ ^[0-9a-f]{32}$ ]] || { echo "ROUGE 0 repère du geste illisible : rien touché"; exit 1; }
if [ "$N" = aede-ia ]; then
  echo "== Lien de connexion de Claude - $(date '+%d/%m/%Y %H:%M:%S') Paris"
  for i in $(seq ${ESSAI_TOURS:-60}); do curl -fs -A AEDE --max-time 10 "$SITE?rapport=$H&t=$(date +%s)" | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["rapports"]["citadelle-2"])' > $D/r 2>/dev/null && [ -s $D/r ] && { cat $D/r; echo "== FIN VERTE"; exit 0; }; sleep ${ESSAI_PAUSE:-6}; done
  echo "ROUGE compte rendu non reçu"; exit 1
fi
[ "$N" = citadelle-2 ] || { echo "ROUGE 0 serveur inattendu : rien touché"; exit 1; }
J=$D/j; : > $J; dire(){ echo "$*" | tee -a $J; }
rendre(){ python3 -I -c 'import json,sys; t=open(sys.argv[2],"rb").read()[-3300:].decode("utf-8","ignore"); sys.stdout.buffer.write(json.dumps({"s":"citadelle-2","h":sys.argv[1],"r":t},ensure_ascii=False).encode())' "$H" $J > $D/envoi
  curl -fs -A AEDE --retry 4 --retry-all-errors --retry-delay 3 --max-time 15 -o /dev/null -H 'Content-Type: application/json' --data-binary @$D/envoi "$SITE?rapport" || echo "compte rendu non parti"; exit "$1"; }
[ -s $I/cle ] && [ -f $L/connexion.py ] && [ -x "$X" ] && { [ -n "$R" ] || systemctl cat aede-ia-connexion.service >/dev/null 2>&1; } || { dire "ROUGE 1 installation inattendue : rien touché"; rendre 1; }
cat > $D/essai.py <<'PY'
import json, re, subprocess, sys
I, X = sys.argv[1], sys.argv[2]
env = {"PATH": "/usr/bin:/bin", "HOME": I, "LANG": "C.UTF-8", "CLAUDE_CODE_OAUTH_TOKEN": open(I + "/cle").read().strip(), "DISABLE_AUTOUPDATER": "1", "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1"}
p = subprocess.run([X, "-p", "--model", "sonnet", "--tools", "", "--strict-mcp-config", "--setting-sources", "", "--disable-slash-commands", "--no-session-persistence", "--permission-mode", "dontAsk", "--output-format", "json"], input="Réponds seulement : ok", env=env, cwd=I + "/travail", capture_output=True, text=True, timeout=200)
d = json.loads(p.stdout); d = [x for x in d if x.get("type") == "result"][-1] if isinstance(d, list) else d
print("bon" if not d.get("is_error") else "refuse" if re.search(r"token revoked|token expired|authenticat", str(d.get("result")), re.I) else "autre")
PY
chmod 644 $D/essai.py; E=$(sudo -u aede-ia python3 -I $D/essai.py $I "$X" 2>/dev/null | tail -1)
[ "$E" = bon ] && { dire "VERT 2 le jeton marche : rien touché"; rendre 0; }
[ "$E" = refuse ] || { dire "ROUGE 2 Claude ne répond pas, mais pas à cause du jeton : rien touché"; rendre 1; }
dire "VERT 2 jeton refusé par Claude : un nouveau lien est nécessaire"
sc(){ [ -n "$R" ] && { ${ESSAI_SC:-true} "$@"; return; }; systemctl "$@"; }
cp -p $L/connexion.py $D/connexion.avant
sc stop aede-ia-connexion.service >/dev/null 2>&1; install -d -m 700 $K; rm -f $K/ecran.txt $K/vu
retour(){ sc disable --now aede-ia-connexion.service >/dev/null 2>&1; rm -f $K/prive.pem $K/public $K/ecran.txt; cp -p $D/connexion.avant $L/connexion.py; [ -s $I/cle ] || mv -f $I/cle.revoquee $I/cle; dire "ROUGE $1 : tout est remis comme avant"; rendre 1; }
# Une ligne de plus : l'écran de connexion (lien et coffre, publics) est aussi écrit dans un fichier lisible par root seul
grep -q 'ecran.txt' $L/connexion.py || { [ "$(grep -c '^def ecran(t):$' $L/connexion.py)" = 1 ] && sed -i 's|^def ecran(t):$|def ecran(t):\n    open(K + "/ecran.txt", "w").write(t)|' $L/connexion.py && python3 -I -c 'import ast,sys; ast.parse(open(sys.argv[1]).read())' $L/connexion.py; } || retour "3 programme de connexion inattendu"
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out $K/prive.pem 2>/dev/null; openssl pkey -in $K/prive.pem -pubout -outform DER 2>/dev/null | tail -c 65 > $K/public; chmod 600 $K/*; [ "$(stat -c %s $K/public)" = 65 ] || retour "3 clé de coffre"
mv -f $I/cle $I/cle.revoquee; rm -f $I/questions.json   # la pause d'une heure après échec ne retiendra pas le premier passage
sc daemon-reload; sc enable aede-ia-connexion.service >/dev/null 2>&1; sc restart aede-ia-connexion.service || retour "4 service de connexion"
LIEN=; for i in $(seq ${ESSAI_ATTENTE:-60}); do sleep 2; LIEN=$(python3 -I - $K/ecran.txt 2>/dev/null <<'PY'
import re, sys
t = open(sys.argv[1]).read(); a, b = t.split("Lien (public) :\n", 1)[1].split("Coffre (public) :\n", 1)
l = bytes.fromhex("".join(a.split())).decode("ascii")
assert re.fullmatch(r"https://claude\.(?:ai|com)/[a-z/]*oauth/authorize\?[A-Za-z0-9_\-%&=.:+/~]{20,1500}", l); print(l)
PY
); [ -n "$LIEN" ] && break; done
[ -n "$LIEN" ] || retour "4 Claude n'a pas donné de lien"
P=${ESSAI_P:-$(sed -nE 's#^ExecStart=\S+ (/opt/godgift/GodGift_Core_v[0-9.]+/godgift\.py) start.*#\1#p' /etc/systemd/system/godgift.service)}; [ -f "$P" ] || retour "5 programme de la citadelle introuvable"
S=$(cd / && sudo -u ${ESSAI_QUI:-gg} env HOME=/opt/godgift GODGIFT_HOME=${ESSAI_HOME:-/opt/godgift/citadelle} GODGIFT_TEMOINS=${ESSAI_TEM:-/opt/godgift/temoins} GODGIFT_SANS_CONSOLE=1 ${ESSAI_ENV:-A=1} python3 -B - "$P" "$LIEN" "$(od -An -tx1 -v $K/public | tr -d " \n")" "$H" <<'PY'
import importlib.util, json, sys
s = importlib.util.spec_from_file_location("g", sys.argv[1]); g = importlib.util.module_from_spec(s); s.loader.exec_module(g)
q = {"quoi": "connexion-claude", "lien": sys.argv[2], "coffre": sys.argv[3], "h": sys.argv[4], "t": g.now()}
c = {k: v for k, v in g.carte().items()}
print("SIGNE " + json.dumps({"q": q, "sig": g.sign(g.P("cles", "temoin"), g.canon(q)), "c": c}, ensure_ascii=False, separators=(",", ":")))
PY
); [[ "$S" == SIGNE\ * ]] || retour "5 la citadelle n'a pas signé"
[ ${#S} -lt 3100 ] || retour "5 compte rendu trop long (${#S})"
dire "VERT 3 lien obtenu et signé par la citadelle ; il attend douze heures"; dire "$S"; rendre 0
