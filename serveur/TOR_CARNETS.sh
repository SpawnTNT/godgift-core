#!/bin/bash
# Lecture seule des carnets Tor d'un phare. Demandes d'Arthur : 30/12/2026, 20 h 19 (« tout tourne bien avec tor ? ») et 23 h 11 (« Tor doit être ok »).
# Depuis le 29/12, chaque phare fait un essai par Tor une fois par heure pendant 48 h et note le résultat dans /var/lib/aede-tor/essais.csv :
# le phare de Claude et le phare principal se lisent eux-mêmes (TOR_SEUL.sh) ; ceux de ChatGPT et de Gemini se lisent l'un l'autre (TOR_DEUX_PHARES.sh).
# Ce script LIT ce carnet et l'état de Tor, puis envoie un compte rendu au site. Il ne change RIEN : ni Tor, ni le phare, ni un réglage, ni un fichier
# (hors son dossier temporaire, effacé à la fin). Il ne lit pas la clé de l'adresse .onion et ne donne de l'adresse que ses 8 premiers caractères.
# Aucun retour arrière n'est nécessaire : rien n'est posé.
set -u; umask 077; export LC_ALL=C.UTF-8 TZ=Europe/Paris
SITE=${SITE_ESSAI:-https://www.angedeleau.com/api/gestes}
N=$(cat /var/lib/aede-poseur/nom 2>/dev/null)
[ "$(id -u)" = 0 ] || { echo "ROUGE 0 il faut root"; exit 1; }
case "$N" in citadelle-2|aede-ia) VERS="lui-même";; citadelle-chatgpt) VERS="le phare de Gemini";; citadelle-gemini) VERS="le phare de ChatGPT";; *) echo "ROUGE 0 serveur inattendu : rien lu"; exit 1;; esac
A=/var/lib/aede-tor; HS=/var/lib/tor/godgift_phare; F=$A/essais.csv
D=$(mktemp -d /tmp/carnets.XXXXXX) || { echo "ROUGE 0 pas de dossier temporaire"; exit 1; }
J=$D/journal; : > "$J"; trap 'rm -rf "$D"' EXIT; trap 'exit 1' TERM INT
dire(){ echo "$*" | tee -a "$J"; }
# Le repère de ce geste signé : le dernier noté par face.py, juste avant de lancer ce script. Il ne sert qu'à ranger le compte rendu au bon endroit.
H=$(python3 -I -c 'import json; v=json.load(open("/var/lib/aede-poseur/face.json"))["vus"]; print(max(v, key=v.get)[:32])' 2>/dev/null); [[ "$H" =~ ^[0-9a-f]{32}$ ]] || H=
MAL=0
dire "== Carnets Tor du phare $N - $(date '+%d/%m/%Y %H:%M:%S') Paris (lecture seule)"

# 1. Tor tourne-t-il ?
if systemctl is-active --quiet tor@default; then dire "VERT 1 Tor tourne"; else dire "ROUGE 1 Tor ne tourne pas"; MAL=1; fi

# 2. L'adresse .onion existe-t-elle ? (8 premiers caractères seulement ; la clé n'est pas lue)
O=$(timeout 5 head -c 80 "$HS/hostname" 2>/dev/null | head -1)
if [[ "$O" =~ ^[a-z2-7]{56}\.onion$ ]]; then dire "VERT 2 adresse ${O:0:8}….onion présente"; else dire "ROUGE 2 pas d'adresse .onion"; MAL=1; fi
O=

# 3. Le carnet : un essai par heure pendant 48 h (date ; VERT ou ROUGE ; durée en millisecondes). Vert seulement si 9 essais sur 10 sont verts ET si le dernier l'est.
NB=0; AGE=-1
if [ -f "$F" ] && [ -r "$F" ]; then
  timeout 30 python3 -I - "$F" "$D/chiffres" "$VERS" > "$D/carnet" 2>/dev/null <<'PY'
import os, re, sys, time
with open(sys.argv[1], "rb") as h:
    h.seek(max(0, os.fstat(h.fileno()).st_size - 200000)); t = h.read(200000).decode("utf-8", "replace")
l = []
for x in t.splitlines()[-400:]:
    m = re.fullmatch(r"(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d);(VERT|ROUGE);(\d{1,7})", x.strip())
    if m: l.append((m.group(1), m.group(2), int(m.group(3))))
if not l:
    print("ROUGE 3 carnet vide ou illisible"); sys.exit(1)
try: age = int(time.time() - time.mktime(time.strptime(l[-1][0], "%Y-%m-%d %H:%M:%S")))
except ValueError: age = -1
open(sys.argv[2], "w").write("%d %d\n" % (len(l), age))
v = sorted(d for _, e, d in l if e == "VERT"); r = [t for t, e, _ in l if e == "ROUGE"]
bon = len(v) * 10 >= len(l) * 9 and l[-1][1] == "VERT"
print(("VERT" if bon else "ROUGE") + " 3 %d essais vers %s par Tor, du %s au %s : %d verts, %d rouges" % (len(l), sys.argv[3], l[0][0][5:16], l[-1][0][5:16], len(v), len(r)))
print("  dernier essai : %s%s" % (l[-1][1], ", il y a %d min" % (age // 60) if age >= 0 else ""))
if v: print("  durée d'un essai vert : %.1f s au milieu, %.1f s au plus" % (v[len(v) // 2] / 1000, v[-1] / 1000))
if r: print("  rouges : " + ", ".join(t[5:16] for t in r[-8:]) + (" (les 8 derniers)" if len(r) > 8 else ""))
sys.exit(0 if bon else 1)
PY
  [ $? = 0 ] || MAL=1
  if [ -s "$D/carnet" ]; then while IFS= read -r x; do dire "$x"; done < "$D/carnet"; else dire "ROUGE 3 carnet non lu"; MAL=1; fi
  read -r NB AGE < "$D/chiffres" 2>/dev/null; [[ "$NB" =~ ^[0-9]+$ ]] || NB=0; [[ "$AGE" =~ ^-?[0-9]+$ ]] || AGE=-1
else dire "ROUGE 3 pas de carnet ($F)"; MAL=1; fi

# 4. Où en est l'observation ? Sa date de fin est écrite dans l'unité posée le 29/12 (dernier mot de ExecStart) : on ne dit « 48 h finies » que si elle est passée
FIN=$(timeout 5 awk '/^ExecStart=/{print $NF; exit}' /etc/systemd/system/aede-tor-essai.service 2>/dev/null); [[ "$FIN" =~ ^[0-9]{10}$ ]] || FIN=""
LA=$(date +%s); QD=""; [ -n "$FIN" ] && QD=$(TZ=Europe/Paris date -d "@$FIN" '+%d/%m à %H:%M'); JQ=""; [ -n "$QD" ] && JQ=", jusqu'au $QD"
if systemctl is-active --quiet aede-tor-essai.timer; then
  if [ "$NB" -gt 0 ] && { [ "$AGE" -lt 0 ] || [ "$AGE" -gt 7200 ]; }; then dire "ROUGE 4 l'essai par heure est censé tourner, mais le dernier essai a plus de 2 h"; MAL=1
  else dire "4 l'essai par heure tourne encore$JQ"; fi
elif [ -z "$FIN" ]; then dire "ROUGE 4 l'essai par heure est arrêté et sa date de fin est illisible : à regarder"; MAL=1
elif [ "$LA" -le "$FIN" ]; then dire "ROUGE 4 l'essai par heure est arrêté avant la fin des 48 h ($NB essais, fin prévue le $QD) : à regarder"; MAL=1
elif [ "$NB" -gt 0 ] && [ "$AGE" -ge 0 ] && [ $(( LA - AGE )) -ge $(( FIN - 7200 )) ]; then dire "4 l'essai par heure s'est arrêté seul : les 48 h sont finies depuis le $QD ($NB essais)"
else dire "ROUGE 4 les 48 h sont finies depuis le $QD, mais les essais se sont arrêtés plus de 2 h avant : à regarder"; MAL=1; fi
dire "mémoire libre : $(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo) Mo"
[ $MAL = 0 ] && dire "== FIN VERTE $(date '+%H:%M:%S')" || dire "== FIN ROUGE $(date '+%H:%M:%S')"

# Le compte rendu part au site (il informe, il ne commande rien) ; il reste aussi dans la sortie de ce script
python3 -I -c 'import json,sys; print(json.dumps({"s": sys.argv[1], "h": sys.argv[2], "r": open(sys.argv[3], encoding="utf-8", errors="replace").read()[-3400:]}))' "$N" "$H" "$J" > "$D/envoi"
[ -n "$H" ] && timeout 100 curl -fs -A AEDE --retry 4 --retry-all-errors --retry-delay 3 --retry-max-time 60 --max-time 15 -o /dev/null -H 'Content-Type: application/json' --data-binary @"$D/envoi" "$SITE?rapport" || echo "compte rendu non parti vers le site"
exit $MAL
