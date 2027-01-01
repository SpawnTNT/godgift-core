#!/bin/bash
# Pourquoi le débat ralentit-il ? LECTURE SEULE sur les trois serveurs des IA : mémoire, minuterie, réussites et échecs de la journée, dernier écran, journal, réponse de l'arbitre.
# Rien n'est changé, rien n'est publié, aucune question n'est posée à une IA. Les clés ne sont ni lues ni affichées ; tout ce qui leur ressemble est masqué. aede-ia recopie les trois comptes rendus dans le Drive d'Arthur (01/01/2027).
set -u; umask 077; export LC_ALL=C.UTF-8 TZ=Europe/Paris
R=${ESSAI_R:-}; N=${ESSAI_N:-$(cat /var/lib/aede-poseur/nom 2>/dev/null)}; SITE=${SITE_ESSAI:-https://www.angedeleau.com/api/gestes}; TROIS="citadelle-2 citadelle-chatgpt citadelle-gemini"
I=$R/var/lib/aede-ia; L=$R/usr/local/lib/aede-ia; D=$(mktemp -d) || exit 1; trap 'rm -rf "$D"' EXIT; chmod 755 "$D"
H=$(python3 -I -c 'import json,sys; v=json.load(open(sys.argv[1]))["vus"]; print(max(v, key=v.get)[:32])' $R/var/lib/aede-poseur/face.json 2>/dev/null); [[ "$H" =~ ^[0-9a-f]{32}$ ]] || { echo "ROUGE 0 repère du geste illisible"; exit 1; }
masque(){ sed -E 's/(sk-|AIza|AQ\.)[A-Za-z0-9_.-]{6,}/[masqué]/g; s/[A-Za-z0-9_+\/=-]{40,}/[masqué]/g; s/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+/[adresse]/g'; }
case "$N" in
aede-ia)
  echo "== Comptes rendus des trois IA - $(date '+%d/%m/%Y %H:%M:%S') Paris"; M=$TROIS
  for i in $(seq ${ESSAI_TOURS:-50}); do
    curl -fs -A AEDE --max-time 10 "$SITE?rapport=$H&t=$(date +%s)" > $D/tout 2>/dev/null; RESTE=
    for s in $M; do python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["rapports"][sys.argv[2]])' $D/tout $s > $D/r 2>/dev/null && [ -s $D/r ] && { echo; cat $D/r; } || RESTE="$RESTE $s"; done
    M=$RESTE; [ -z "${M// }" ] && { echo "== FIN VERTE"; exit 0; }; sleep ${ESSAI_PAUSE:-6}
  done
  echo "ROUGE compte rendu non reçu :$M"; exit 1;;
citadelle-2|citadelle-chatgpt|citadelle-gemini) ;;
*) echo "ROUGE 0 serveur inattendu"; exit 1;; esac
{
echo "== $N - $(date '+%d/%m/%Y %H:%M:%S') Paris (lecture seule)"
echo "mémoire libre $(free -m 2>/dev/null | awk '/^Mem/{print $7}') Mo, disque libre $(df -m --output=avail / | tail -1 | tr -d ' ') Mo"
[ -s $I/cle ] && echo "clé présente, posée le $(date -r $I/cle '+%d/%m à %H:%M')" || echo "pas de fichier de clé (normal pour ChatGPT)"
echo "minuterie : $(systemctl is-active aede-ia-tour.timer 2>&1) ; dernier passage : $(systemctl show aede-ia-tour.service -p Result -p ExecMainStatus --value 2>/dev/null | tr '\n' ' ')"
python3 -I - $I/questions.json <<'PY'
import json, sys, time
try:
    d = json.load(open(sys.argv[1])); h = {}
    for x in d: k = time.strftime("%d/%m %Hh", time.localtime(x[0])); a = h.setdefault(k, [0, 0]); a[0 if x[1] else 1] += 1
    print("questions en 24 h :", len(d), "dont", sum(1 for x in d if not x[1]), "échecs")
    print("heure, réussies/échecs :", " ; ".join(f"{k} {a}/{b}" for k, (a, b) in h.items()))
except Exception as e: print("questions : non lues,", type(e).__name__)
PY
echo "-- dernier écran"; head -c 700 $I/dernier.txt 2>/dev/null | tr -s '\n'; echo
echo "-- journal, lignes différentes"; journalctl -u aede-ia-tour.service --since "-14 hours" --no-pager -o cat 2>/dev/null | grep -v "^Start\|^Finish\|Deactivated\|Consumed\|^aede-ia-tour" | cut -c1-200 | sort | uniq -c | sort -rn | head -12
echo "-- l'arbitre"; (cd /; timeout 150 sudo -u aede-ia sudo -n -u gg $L/dialogue.sh lire 2>&1 | tail -1 | cut -c1-160); echo
} 2>&1 | masque | tr -d '\000' > $D/j
cat $D/j
python3 -I -c 'import json,sys; t=open(sys.argv[3], "rb").read()[:3300].decode("utf-8","ignore"); sys.stdout.buffer.write(json.dumps({"s": sys.argv[1], "h": sys.argv[2], "r": t}, ensure_ascii=False).encode())' "$N" "$H" $D/j > $D/envoi
curl -fs -A AEDE --retry 4 --retry-all-errors --retry-delay 3 --max-time 15 -o /dev/null -H 'Content-Type: application/json' --data-binary @$D/envoi "$SITE?rapport" && echo "== FIN VERTE" || { echo "ROUGE compte rendu non parti"; exit 1; }
