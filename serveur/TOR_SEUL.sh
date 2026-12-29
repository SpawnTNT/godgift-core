#!/bin/bash
# Tor sur les deux derniers phares : celui de Claude d'abord, puis le phare principal (aede-ia). Demande d'Arthur : 29/12/2026, 20 h 20 et 21 h 53.
# 2e version : la première faisait parler les deux serveurs par une porte temporaire (8779) qui n'arrivait pas. Ici, aucune porte : chaque phare fait le tour
# complet par Tor jusqu'à lui-même, et le compte rendu passe par la boîte du site. aede-ia ne commence QUE si le phare de Claude a dit FIN VERTE.
# Le programme GodGift, ses réglages et ses clés ne sont pas touchés, le phare n'est jamais relancé.
# Tor mène à l'adresse PUBLIQUE du phare, jamais à 127.0.0.1 : un visiteur de Tor est un visiteur extérieur, le cockpit lui est refusé.
# Ni relais ni sortie. La clé de l'adresse .onion ne quitte pas le serveur. Un contrôle rouge jusqu'à l'étape 7 : Tor est arrêté, rien d'autre n'a changé.
# Retour à la main : systemctl disable --now tor; systemctl stop tor@default; systemctl disable --now aede-tor-essai.timer
set -u; umask 022; export LC_ALL=C.UTF-8 TZ=Europe/Paris
CLAUDE=5.222.107.198; AEDE=2.31.204.41; FIN=$(( $(date +%s) + 780 )); SITE=${SITE_ESSAI:-https://www.angedeleau.com/api/gestes}
N=$(cat /var/lib/aede-poseur/nom 2>/dev/null)
reste(){ echo $(( FIN - $(date +%s) )); }
[ "$(id -u)" = 0 ] || { echo "ROUGE 0 il faut root"; exit 1; }

case "$N" in
  citadelle-2) MOI=$CLAUDE; PORT=8777; S=godgift;;
  aede-ia) MOI=$AEDE; PORT=8790; S=godgift-phare;;
  *) echo "ROUGE 0 serveur inattendu : rien touché"; exit 1;; esac

A=/var/lib/aede-tor; RC=/etc/tor/torrc; HS=/var/lib/tor/godgift_phare; U=/etc/systemd/system; L=/usr/local/lib/aede-tor
install -d -m 700 $A; D=$(mktemp -d $A/boite.XXXXXX); J=$D/journal; : > $J
dire(){ echo "$*" | tee -a $J; }; ok(){ dire "VERT $*"; }
# Le repère de ce geste signé : le dernier noté par face.py, juste avant de lancer ce script. Il ne sert qu'à ranger le compte rendu au bon endroit.
H=$(python3 -I -c 'import json; v=json.load(open("/var/lib/aede-poseur/face.json"))["vus"]; print(max(v, key=v.get)[:32])' 2>/dev/null); [[ "$H" =~ ^[0-9a-f]{32}$ ]] || H=
ranger(){ rm -rf "$D"; }
rendre(){ # le compte rendu part au site, sans l'adresse .onion ; aede-ia le garde aussi pour le Drive. Il informe, il ne commande rien
  python3 -I -c 'import json,sys; print(json.dumps({"s": sys.argv[1], "h": sys.argv[2], "r": open(sys.argv[3], encoding="utf-8", errors="replace").read()[-3400:]}))' $N "$H" $J > $D/envoi
  [ -n "$H" ] && curl -fs -A AEDE --retry 4 --retry-all-errors --retry-delay 3 --max-time 15 -o /dev/null -H 'Content-Type: application/json' --data-binary @$D/envoi "$SITE?rapport" || echo "compte rendu non parti vers le site"
  [ $N = aede-ia ] && { echo; echo "--- Phare de Claude"; cat $D/recu 2>/dev/null || echo "aucun compte rendu reçu"; }
  ranger; exit "$1"; }
POSE=non; DEP=
arreter_tor(){ # un ordre à la fois : une minuterie absente ferait échouer tout l'ordre groupé (vu par le relecteur sur un vrai systemd)
  systemctl disable --now tor >/dev/null 2>&1; systemctl stop tor@default >/dev/null 2>&1; systemctl disable --now aede-tor-essai.timer >/dev/null 2>&1
  systemctl is-active --quiet tor@default && { systemctl kill -s KILL tor@default >/dev/null 2>&1; sleep 2; systemctl stop tor@default >/dev/null 2>&1; }; }
rouge(){ dire "ROUGE $*"
  if [ $POSE = oui ]; then arreter_tor; [ -f $A/torrc.avant ] && cp -p $A/torrc.avant $RC
    systemctl is-active --quiet tor@default && dire "ATTENTION : Tor tourne encore" || dire "RETOUR FAIT : Tor arrêté"
  else dire "rien n'a été posé"; fi
  [ -z "$DEP" ] || systemctl is-active --quiet $S || { systemctl start $S; dire "phare relancé"; }
  dire "== FIN ROUGE"; rendre 1; }
trap 'ranger' EXIT
trap 'exit 1' TERM INT
dire "== Tor sur le phare $N - $(date '+%d/%m/%Y %H:%M:%S') Paris"

# --- Le phare principal attend que celui de Claude soit vert ; sinon il ne touche à rien
if [ $N = aede-ia ]; then
[ -n "$H" ] || rouge "1 repère du geste illisible : rien touché"
while [ "$(reste)" -gt 330 ]; do curl -fs -A AEDE --max-time 10 "$SITE?rapport=$H&t=$(date +%s)" | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["rapports"]["citadelle-2"])' > $D/r 2>/dev/null && [ -s $D/r ] && { mv $D/r $D/recu; break; }; sleep 6; done
grep -q '^== FIN VERTE' $D/recu 2>/dev/null || rouge "1 le phare de Claude n'est pas vert : le phare principal n'est pas touché"
ok "1 le phare de Claude est vert"
fi

# --- Avant de poser : le phare se défend-il déjà d'un visiteur qui arrive par l'adresse publique ?
systemctl is-active --quiet $S || rouge "2 le phare ne tourne pas"
[ -d /var/lib/aede-maj-auto ] && { exec 9>/var/lib/aede-maj-auto/verrou; flock -w 120 9 || rouge "2 mise à jour en cours"; }
[ "$(ip -4 route get $MOI 2>/dev/null | grep -o 'src [0-9.]*' | head -1)" = "src $MOI" ] || rouge "2 l'adresse $MOI n'est pas portée par ce serveur"
carte(){ curl -fs --max-time "$1" "${@:2}" | python3 -I -c 'import json,sys; c=json.load(sys.stdin); print(c["citadelle"], c["cle"] if "cle" in c else "", c["version"])' 2>/dev/null; }
ICI=$(carte 10 http://$MOI:$PORT/gg/carte); [ -n "$ICI" ] || rouge "2 la carte du phare ne répond pas"
DEP=$(systemctl show -p NRestarts --value $S)/$(systemctl show -p MainPID --value $S)
PAGES="/ /cockpit /installer /api/etat /api/reglages /api/presences /api/propositions"
# defendu BASE [options curl] : tout ce qui est au cockpit doit répondre 403, quel que soit le nom d'hôte que le visiteur s'invente
code(){ local k v=000; for k in 1 2 3; do [ "$(reste)" -gt 45 ] || break; v=$(curl -s -o /dev/null --max-time 30 -w '%{http_code}' "$@"); [ "$v" = 000 ] || break; sleep 2; done; echo "$v"; } # 000 = pas de réponse : on redemande ; tout autre code compte
defendu(){ local b=$1 c h; shift
  for h in "127.0.0.1:$PORT" "localhost" "127.0.0.1"; do for x in $PAGES; do
    c=$(code "$@" -H "Host: $h" $b$x); [ "$c" = 403 ] || { DIT="$x, hôte $h : $c"; return 1; }; done; done
  c=$(code "$@" -H "Host: 127.0.0.1:$PORT" -H 'Content-Type: application/json' -X POST -d '{}' $b/api/reglages); [ "$c" = 403 ] || { DIT="commande : $c"; return 1; }; }
defendu http://$MOI:$PORT || rouge "2 le cockpit n'est pas refusé par l'adresse publique ($DIT)"
ok "2 phare sain ; cockpit refusé par l'adresse publique, même avec un faux nom d'hôte"
[ "$(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo)" -ge 300 ] && [ "$(df -Pm /var | awk 'NR==2{print $4}')" -ge 1000 ] && ok "3 assez de mémoire et de disque" || rouge "3 pas assez de mémoire ou de disque"

# --- Tor, du dépôt Ubuntu du serveur (signé par Ubuntu)
if command -v tor >/dev/null && [ ! -f $A/pose_par_nous ] && grep -Eq '^[[:space:]]*[A-Za-z%+/]' $RC 2>/dev/null; then rouge "4 un Tor déjà réglé existe : à regarder à la main"; fi
export DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1 NEEDRESTART_MODE=l
POSE=oui   # dès maintenant : une installation coupée en route peut avoir laissé un Tor en marche
(timeout 120 apt-get -o DPkg::Lock::Timeout=60 -q update && timeout 240 apt-get -o DPkg::Lock::Timeout=120 -o Dpkg::Options::=--force-confold -y -q install tor) >$A/apt.log 2>&1 || rouge "4 installation de Tor : $(tail -1 $A/apt.log | cut -c1-200)"
touch $A/pose_par_nous
VT=$(tor --version | grep -om1 '[0-9]*\.[0-9]*\.[0-9]*\.[0-9]*'); [ "$(printf '0.4.8.0\n%s\n' "$VT" | sort -V | head -1)" = 0.4.8.0 ] && tor --list-modules | grep -q '^pow: yes' && ok "4 Tor $VT, preuve de travail présente" || rouge "4 Tor $VT ne convient pas"
[ -f $A/torrc.avant ] || cp -p $RC $A/torrc.avant || rouge "5 copie du réglage"
cat > $RC.neuf <<RCEOF
# Phare GodGift. Ni relais, ni sortie. Vers l'adresse publique, JAMAIS 127.0.0.1 (le cockpit y serait livré).
SocksPort 127.0.0.1:9050 OnionTrafficOnly
ORPort 0
ExitRelay 0
ExitPolicy reject *:*
HiddenServiceDir $HS/
HiddenServiceVersion 3
HiddenServicePort 80 $MOI:$PORT
HiddenServiceMaxStreams 32
HiddenServiceMaxStreamsCloseCircuit 1
HiddenServiceEnableIntroDoSDefense 1
HiddenServicePoWDefensesEnabled 1
MaxMemInQueues 256 MB
RCEOF
chmod 644 $RC.neuf; tor --defaults-torrc /usr/share/tor/tor-service-defaults-torrc --verify-config -f $RC.neuf >$A/verif.log 2>&1 || rouge "5 réglage refusé par Tor : $(grep -m1 -E 'warn|err' $A/verif.log | cut -c1-200)"
# En cas de manque de mémoire, c'est Tor qui s'arrête, jamais le phare
install -d -m 755 $U/tor@default.service.d; printf '[Service]\nMemoryMax=400M\nOOMScoreAdjust=800\n' > $U/tor@default.service.d/aede.conf; systemctl daemon-reload
mv $RC.neuf $RC; systemctl enable tor >/dev/null 2>&1; systemctl restart tor@default || rouge "5 Tor ne démarre pas"
for i in $(seq 1 60); do [ -s $HS/hostname ] && break; sleep 1; done
O=$(cat $HS/hostname 2>/dev/null); [[ "$O" =~ ^[a-z2-7]{56}\.onion$ ]] || rouge "5 pas d'adresse .onion"
[[ "$(stat -c '%U %a' $HS)" =~ ^debian-tor\ 2?700$ ]] && [ "$(stat -c '%U %a' $HS/hs_ed25519_secret_key)" = "debian-tor 600" ] || rouge "5 dossier de la clé mal protégé"
ss -ltnpH | grep '"tor"' | awk '{print $4}' | grep -v '^127\.0\.0\.1:9050$' | grep -q . && rouge "5 Tor écoute ailleurs que sur ce serveur"
ok "5 adresse ${O:0:8}….onion ; Tor n'écoute que sur ce serveur"

# --- Par Tor : le tour complet, de mon phare à mon phare
T="--socks5-hostname 127.0.0.1:9050"
par_tor(){ local r; while [ "$(reste)" -gt "$2" ]; do r=$(carte 40 $T http://$1/gg/carte) && [ -n "$r" ] && { echo "$r"; return 0; }; sleep 5; done; return 1; }
[ "$(par_tor $O 110)" = "$ICI" ] && ok "6 ma carte signée arrive par Tor, même identité" || rouge "6 mon phare ne répond pas par Tor"
defendu http://$O $T || rouge "7 PAR TOR le cockpit n'est pas refusé ($DIT)"
ok "7 par Tor : 21 lectures du cockpit et une commande, toutes refusées"
[ "$(systemctl show -p NRestarts --value $S)/$(systemctl show -p MainPID --value $S)" = "$DEP" ] && [ "$(carte 10 http://$MOI:$PORT/gg/carte)" = "$ICI" ] && ok "8 le phare n'a pas bougé : même programme, jamais relancé, joignable en direct" || rouge "8 le phare a changé pendant la pose"

# --- 48 h d'observation : une lecture par heure, sans IA, puis arrêt tout seul
install -d -m 755 $L; cat > $L/essai.sh <<'ES'
#!/bin/bash
# Une fois par heure pendant 48 h : lire ce phare par Tor, noter réussite et durée. Usage : essai.sh ADRESSE IDENTITE FIN
set -u; F=/var/lib/aede-tor/essais.csv
if [ "$(date +%s)" -gt "$3" ]; then sed -i 's/^SocksPort .*/SocksPort 0/' /etc/tor/torrc; systemctl reload tor@default; systemctl disable --now aede-tor-essai.timer; exit 0; fi
a=$(date +%s%3N); r=$(curl -fs --max-time 60 --socks5-hostname 127.0.0.1:9050 "http://$1/gg/carte" | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["citadelle"])' 2>/dev/null)
[ "$r" = "$2" ] && v=VERT || v=ROUGE
echo "$(TZ=Europe/Paris date '+%Y-%m-%d %H:%M:%S');$v;$(( $(date +%s%3N) - a ))" >> $F
ES
  chmod 755 $L/essai.sh
  cat > $U/aede-tor-essai.service <<SE
[Unit]
Description=Lire ce phare par Tor
[Service]
Type=oneshot
ExecStart=$L/essai.sh $O ${ICI%% *} $(( $(date +%s) + 172800 ))
SE
  cat > $U/aede-tor-essai.timer <<'TI'
[Unit]
Description=Essai Tor de ce phare, chaque heure, 48 h
[Timer]
OnActiveSec=60
OnUnitActiveSec=3600
RandomizedDelaySec=300
[Install]
WantedBy=timers.target
TI
  systemctl daemon-reload; systemctl enable --now aede-tor-essai.timer >/dev/null 2>&1; systemctl is-active --quiet aede-tor-essai.timer && ok "9 un essai par heure pendant 48 h" || rouge "9 minuterie absente"
dire "mémoire libre : $(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo) Mo"
dire "== FIN VERTE $(date '+%H:%M:%S')"; rendre 0
