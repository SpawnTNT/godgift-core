#!/bin/bash
# Pourquoi l'IA de la citadelle de Claude ne parle-t-elle plus dans le débat ? LECTURE SEULE sur citadelle-2 : son dernier écran, ses derniers essais, et UNE question d'essai (« réponds ok »).
# Rien n'est changé, rien n'est publié. Le jeton ne sert qu'à la question d'essai, comme à chaque passage normal ; il n'est jamais affiché et tout ce qui lui ressemble est masqué. aede-ia recopie le compte rendu dans le Drive d'Arthur (31/12/2026).
set -u; umask 077; export LC_ALL=C.UTF-8 TZ=Europe/Paris
R=${ESSAI_R:-}; N=${ESSAI_N:-$(cat /var/lib/aede-poseur/nom 2>/dev/null)}; SITE=${SITE_ESSAI:-https://www.angedeleau.com/api/gestes}
I=$R/var/lib/aede-ia; L=$R/usr/local/lib/aede-ia; D=$(mktemp -d) || exit 1; trap 'rm -rf "$D"' EXIT; chmod 755 "$D"
H=$(python3 -I -c 'import json,sys; v=json.load(open(sys.argv[1]))["vus"]; print(max(v, key=v.get)[:32])' $R/var/lib/aede-poseur/face.json 2>/dev/null); [[ "$H" =~ ^[0-9a-f]{32}$ ]] || { echo "ROUGE 0 repère du geste illisible"; exit 1; }
masque(){ sed -E 's/sk-[A-Za-z0-9_-]{6,}/[masqué]/g; s/[A-Za-z0-9_+\/=-]{40,}/[masqué]/g'; }
case "$N" in
aede-ia)
  echo "== Compte rendu de citadelle-2 - $(date '+%d/%m/%Y %H:%M:%S') Paris"
  for i in $(seq ${ESSAI_TOURS:-50}); do curl -fs -A AEDE --max-time 10 "$SITE?rapport=$H&t=$(date +%s)" | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["rapports"]["citadelle-2"])' > $D/r 2>/dev/null && [ -s $D/r ] && { cat $D/r; echo "== FIN VERTE"; exit 0; }; sleep ${ESSAI_PAUSE:-6}; done
  echo "ROUGE compte rendu non reçu"; exit 1;;
citadelle-2) ;;
*) echo "ROUGE 0 serveur inattendu"; exit 1;; esac
{
echo "== L'IA de Claude sur citadelle-2 - $(date '+%d/%m/%Y %H:%M:%S') Paris (lecture seule)"
echo "mémoire libre $(free -m 2>/dev/null | awk '/^Mem/{print $7}') Mo, disque libre $(df -m --output=avail / | tail -1 | tr -d ' ') Mo"
[ -s $I/cle ] && echo "jeton présent, posé le $(date -r $I/cle '+%d/%m à %H:%M')" || echo "JETON ABSENT"
echo "minuterie : $(systemctl is-active aede-ia-tour.timer 2>&1) ; dernier passage : $(systemctl show aede-ia-tour.service -p Result -p ExecMainStatus --value 2>/dev/null | tr '\n' ' ')"
python3 -I - $I/questions.json <<'PY'
import json, sys, time
try:
    d = json.load(open(sys.argv[1])); print("questions en 24 h :", len(d), "dont", sum(1 for x in d if not x[1]), "échecs ; dernière :", time.strftime("%d/%m %H:%M", time.localtime(d[-1][0])) if d else "aucune", "(échec)" if d and not d[-1][1] else "")
except Exception as e: print("questions : non lues,", type(e).__name__)
PY
echo "-- dernier écran"; head -c 700 $I/dernier.txt 2>/dev/null | tr -s '\n'; echo
echo "-- journal"; journalctl -u aede-ia-tour.service -n 40 --no-pager -o cat 2>/dev/null | grep -v "^Start\|^Finish\|Deactivated\|Consumed" | tail -8 | cut -c1-200
echo "-- l'arbitre"; (cd /; timeout 150 sudo -u aede-ia sudo -n -u gg $L/dialogue.sh lire 2>&1 | tail -1 | cut -c1-160); echo
echo "-- question d'essai"
cat > $D/essai.py <<'PY'
import json, subprocess, sys
I, X = sys.argv[1], sys.argv[2]
env = {"PATH": "/usr/bin:/bin", "HOME": I, "LANG": "C.UTF-8", "CLAUDE_CODE_OAUTH_TOKEN": open(I + "/cle").read().strip(), "DISABLE_AUTOUPDATER": "1", "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1"}
try:
    p = subprocess.run([X, "-p", "--model", "sonnet", "--tools", "", "--strict-mcp-config", "--setting-sources", "", "--disable-slash-commands", "--no-session-persistence", "--permission-mode", "dontAsk", "--output-format", "json"], input="Réponds seulement : ok", env=env, cwd=I + "/travail", capture_output=True, text=True, timeout=200)
except subprocess.TimeoutExpired:
    sys.exit("aucune réponse en 200 secondes")
print("code", p.returncode)
try:
    d = json.loads(p.stdout); d = [x for x in d if x.get("type") == "result"][-1] if isinstance(d, list) else d
    print("erreur" if d.get("is_error") else "réponse", ":", str(d.get("result"))[:400])
except Exception:
    print("sortie :", p.stdout[-300:])
if p.stderr.strip(): print("stderr :", p.stderr.strip()[-300:])
PY
chmod 644 $D/essai.py; sudo -u aede-ia python3 -I $D/essai.py $I ${ESSAI_X:-/opt/claude-2.1.352/claude} 2>&1
} 2>&1 | masque | tr -d '\000' > $D/j
cat $D/j
python3 -I -c 'import json,sys; t=open(sys.argv[2], "rb").read()[-3300:].decode("utf-8","ignore"); sys.stdout.buffer.write(json.dumps({"s": "citadelle-2", "h": sys.argv[1], "r": t}, ensure_ascii=False).encode())' "$H" $D/j > $D/envoi
curl -fs -A AEDE --retry 4 --retry-all-errors --retry-delay 3 --max-time 15 -o /dev/null -H 'Content-Type: application/json' --data-binary @$D/envoi "$SITE?rapport" && echo "== FIN VERTE" || { echo "ROUGE compte rendu non parti"; exit 1; }
