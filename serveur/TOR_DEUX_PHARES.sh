#!/bin/bash
# Une adresse Tor (.onion) pour les phares de ChatGPT et de Gemini, qui se testent ensuite l'un l'autre. Demande d'Arthur : 29/12/2026, 19 h 29 et 19 h 32.
# Même script pour trois serveurs : citadelle-chatgpt et citadelle-gemini reçoivent Tor ; aede-ia ne change RIEN, il lit leurs deux comptes rendus pour le Drive.
# Le programme GodGift, ses réglages et ses clés ne sont pas touchés. Tor mène à l'adresse PUBLIQUE du phare, jamais à 127.0.0.1 : un visiteur de Tor
# est donc un visiteur extérieur, et le cockpit lui est refusé (montage retenu par le laboratoire le 29/12 à 17 h 49).
# Ni relais ni sortie : ces serveurs ne transportent le trafic de personne. La clé de l'adresse .onion ne quitte pas le serveur.
# Un contrôle rouge avant la fin de l'étape 7 : Tor est arrêté, rien d'autre n'a changé. Retour à la main : systemctl disable --now tor; systemctl stop tor@default; systemctl disable --now aede-tor-essai.timer
set -u; umask 022; export LC_ALL=C.UTF-8 TZ=Europe/Paris
CHATGPT=2.31.6.125; GEMINI=2.31.9.179; AEDE=2.31.204.41; PORT=8777; BOITE=8779; FIN=$(( $(date +%s) + 780 ))
N=$(cat /var/lib/aede-poseur/nom 2>/dev/null)
reste(){ echo $(( FIN - $(date +%s) )); }
[ "$(id -u)" = 0 ] || { echo "ROUGE 0 il faut root"; exit 1; }

if [ "$N" = aede-ia ]; then   # lecture seule
  echo "== Tor sur deux phares, comptes rendus lus par aede-ia - $(date '+%d/%m/%Y %H:%M:%S') Paris"; FIN=$((FIN + 60)); mal=0
  C=; G=   # les deux en alternance : l'un, muet, ne cache pas l'autre
  while [ "$(reste)" -gt 0 ] && { [ -z "$C" ] || [ -z "$G" ]; }; do
    [ -n "$C" ] || C=$(curl -fs --max-time 8 "http://$CHATGPT:$BOITE/rapport" | head -c 6000); [ -n "$G" ] || G=$(curl -fs --max-time 8 "http://$GEMINI:$BOITE/rapport" | head -c 6000); sleep 3; done
  for x in ChatGPT Gemini; do [ $x = ChatGPT ] && r=$C || r=$G
    echo; echo "--- $x"; echo "${r:-ROUGE compte rendu non reçu}"; grep -q '^== FIN VERTE' <<<"$r" || mal=1; done
  exit $mal
fi
case "$N" in citadelle-chatgpt) MOI=$CHATGPT; SOEUR=$GEMINI; QUI=Gemini;; citadelle-gemini) MOI=$GEMINI; SOEUR=$CHATGPT; QUI=ChatGPT;; *) echo "ROUGE 0 serveur inattendu : rien touché"; exit 1;; esac

A=/var/lib/aede-tor; RC=/etc/tor/torrc; HS=/var/lib/tor/godgift_phare; S=godgift; U=/etc/systemd/system; L=/usr/local/lib/aede-tor
install -d -m 700 $A; D=$(mktemp -d $A/boite.XXXXXX); J=$D/journal; : > $J
dire(){ echo "$*" | tee -a $J; }; ok(){ dire "VERT $*"; }
SRV=
ranger(){ [ -n "$SRV" ] && kill "$SRV" 2>/dev/null; for q in $SOEUR $AEDE; do ufw delete allow from $q to any port $BOITE proto tcp >/dev/null 2>&1; done; rm -rf "$D"; }
rendre(){ # le compte rendu reste lisible par aede-ia, au plus jusqu'à la fin du délai
  cp $J $D/rapport.neuf && mv $D/rapport.neuf $D/rapport; [ -n "$SRV" ] && while [ "$(reste)" -gt -60 ] && { [ ! -e $D/lu ] || { [ -e $D/adresse ] && [ ! -e $D/pris ]; }; }; do sleep 2; done; ranger; exit "$1"; }
POSE=non; DEP=
arreter_tor(){ # un ordre à la fois : une minuterie absente ferait échouer tout l'ordre groupé (vu par le relecteur sur un vrai systemd)
  systemctl disable --now tor >/dev/null 2>&1; systemctl stop tor@default >/dev/null 2>&1; systemctl disable --now aede-tor-essai.timer >/dev/null 2>&1
  systemctl is-active --quiet tor@default && { systemctl kill -s KILL tor@default >/dev/null 2>&1; sleep 2; systemctl stop tor@default >/dev/null 2>&1; }; }
rouge(){ dire "ROUGE $*"
  rm -f $D/adresse   # l'autre phare n'a plus rien à attendre de moi
  if [ $POSE = oui ]; then arreter_tor; [ -f $A/torrc.avant ] && cp -p $A/torrc.avant $RC
    systemctl is-active --quiet tor@default && dire "ATTENTION : Tor tourne encore" || dire "RETOUR FAIT : Tor arrêté"
  else dire "rien n'a été posé"; fi
  [ -z "$DEP" ] || systemctl is-active --quiet $S || { systemctl start $S; dire "phare relancé"; }
  dire "== FIN ROUGE"; rendre 1; }
trap 'ranger' EXIT
trap 'exit 1' TERM INT
dire "== Tor sur le phare $N - $(date '+%d/%m/%Y %H:%M:%S') Paris"

# --- La boîte : deux textes, lisibles par l'autre phare et par aede-ia seulement, le temps de cette pose
command -v ufw >/dev/null && ufw status | grep -q '^Status: active' || rouge "1 pare-feu absent ou arrêté"
ss -ltnH "sport = :$BOITE" | grep -q . && rouge "1 porte $BOITE déjà prise"
python3 -I - $D $BOITE $AEDE $SOEUR <<'PY' &
import http.server, os, sys
d, port, aede, soeur = sys.argv[1], int(sys.argv[2]), sys.argv[3], sys.argv[4]
class B(http.server.BaseHTTPRequestHandler):
    timeout = 10
    def log_message(self, *a): pass
    def do_GET(self):
        n = {"/adresse": "adresse", "/rapport": "rapport"}.get(self.path)
        try: b = open(os.path.join(d, n), "rb").read()
        except (OSError, TypeError): self.send_response(404); self.end_headers(); return
        self.send_response(200); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b); self.wfile.flush()
        if n == "rapport" and self.client_address[0] == aede: open(os.path.join(d, "lu"), "w").close()
        if n == "adresse" and self.client_address[0] == soeur: open(os.path.join(d, "pris"), "w").close()
http.server.ThreadingHTTPServer(("0.0.0.0", port), B).serve_forever()
PY
SRV=$!; for i in $(seq 1 20); do ss -ltnH "sport = :$BOITE" | grep -q . && break; sleep .5; done; ss -ltnH "sport = :$BOITE" | grep -q . || rouge "1 la boîte d'échange ne s'ouvre pas"
for q in $SOEUR $AEDE; do ufw allow from $q to any port $BOITE proto tcp >/dev/null || rouge "1 boîte non ouverte"; done
ok "1 boîte d'échange ouverte pour $QUI et aede-ia seulement"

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
echo "$O" > $D/adresse.neuf && mv $D/adresse.neuf $D/adresse

# --- Par Tor : mon phare, puis l'autre
T="--socks5-hostname 127.0.0.1:9050"
par_tor(){ local r; while [ "$(reste)" -gt "$2" ]; do r=$(carte 40 $T http://$1/gg/carte) && [ -n "$r" ] && { echo "$r"; return 0; }; sleep 5; done; return 1; }
[ "$(par_tor $O 260)" = "$ICI" ] && ok "6 ma carte signée arrive par Tor, même identité" || rouge "6 mon phare ne répond pas par Tor"
defendu http://$O $T || rouge "7 PAR TOR le cockpit n'est pas refusé ($DIT)"
ok "7 par Tor : 21 lectures du cockpit et une commande, toutes refusées"
P=; while [ "$(reste)" -gt 120 ]; do P=$(curl -fs --max-time 8 http://$SOEUR:$BOITE/adresse); [[ "$P" =~ ^[a-z2-7]{56}\.onion$ ]] && break; P=; sleep 4; done
CROISE=non
if [ -z "$P" ]; then dire "ROUGE 8 $QUI n'a pas donné son adresse à temps ; mon phare reste joignable par Tor"
else ELLE=$(carte 10 http://$SOEUR:$PORT/gg/carte); R=$(par_tor $P 60)
  if [ -n "$ELLE" ] && [ "$R" = "$ELLE" ] && [ "$R" != "$ICI" ]; then
    if defendu http://$P $T; then ok "8 $QUI lu par Tor, bonne identité ; son cockpit m'est refusé"; CROISE=oui; else dire "ROUGE 8 le cockpit de $QUI n'est pas refusé par Tor ($DIT)"; fi
  else dire "ROUGE 8 $QUI ne répond pas par Tor, ou sous une autre identité"; fi
fi
[ "$(systemctl show -p NRestarts --value $S)/$(systemctl show -p MainPID --value $S)" = "$DEP" ] && [ "$(carte 10 http://$MOI:$PORT/gg/carte)" = "$ICI" ] && ok "9 le phare n'a pas bougé : même programme, jamais relancé, joignable en direct" || rouge "9 le phare a changé pendant la pose"

# --- 48 h d'observation : une lecture par heure, sans IA, puis arrêt tout seul
if [ $CROISE = oui ]; then
  install -d -m 755 $L; cat > $L/essai.sh <<'ES'
#!/bin/bash
# Une fois par heure pendant 48 h : lire l'autre phare par Tor, noter réussite et durée. Usage : essai.sh ADRESSE IDENTITE FIN
set -u; F=/var/lib/aede-tor/essais.csv
if [ "$(date +%s)" -gt "$3" ]; then sed -i 's/^SocksPort .*/SocksPort 0/' /etc/tor/torrc; systemctl reload tor@default; systemctl disable --now aede-tor-essai.timer; exit 0; fi
a=$(date +%s%3N); r=$(curl -fs --max-time 60 --socks5-hostname 127.0.0.1:9050 "http://$1/gg/carte" | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["citadelle"])' 2>/dev/null)
[ "$r" = "$2" ] && v=VERT || v=ROUGE
echo "$(TZ=Europe/Paris date '+%Y-%m-%d %H:%M:%S');$v;$(( $(date +%s%3N) - a ))" >> $F
ES
  chmod 755 $L/essai.sh
  cat > $U/aede-tor-essai.service <<SE
[Unit]
Description=Lire l'autre phare par Tor ($QUI)
[Service]
Type=oneshot
ExecStart=$L/essai.sh $P ${R%% *} $(( $(date +%s) + 172800 ))
SE
  cat > $U/aede-tor-essai.timer <<'TI'
[Unit]
Description=Essai Tor entre deux phares, chaque heure, 48 h
[Timer]
OnActiveSec=60
OnUnitActiveSec=3600
RandomizedDelaySec=300
[Install]
WantedBy=timers.target
TI
  systemctl daemon-reload; systemctl enable --now aede-tor-essai.timer >/dev/null 2>&1; systemctl is-active --quiet aede-tor-essai.timer && ok "10 un essai croisé par heure pendant 48 h" || { dire "ROUGE 10 minuterie absente"; CROISE=non; }
fi
dire "mémoire libre : $(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo) Mo"
[ $CROISE = oui ] && { dire "== FIN VERTE $(date '+%H:%M:%S')"; rendre 0; }
dire "== FIN ORANGE $(date '+%H:%M:%S') : Tor posé et sûr, essai croisé à refaire"; rendre 1
