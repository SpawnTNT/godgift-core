#!/bin/bash
# Tor sur les deux derniers phares : celui de Claude d'abord, puis le phare principal (aede-ia). Demande d'Arthur : 29/12/2026, 20 h 20 et 21 h 53.
# Même montage que TOR_DEUX_PHARES.sh, posé et vert le 29/12 à 20 h 45 sur ChatGPT et Gemini. aede-ia ne commence QUE si le phare de Claude a passé ses sept
# premiers contrôles. Le programme GodGift, ses réglages et ses clés ne sont pas touchés, le phare n'est jamais relancé.
# Tor mène à l'adresse PUBLIQUE du phare, jamais à 127.0.0.1 : un visiteur de Tor est un visiteur extérieur, le cockpit lui est refusé.
# Ni relais ni sortie. La clé de l'adresse .onion ne quitte pas le serveur. Un contrôle rouge jusqu'à l'étape 7 : Tor est arrêté, rien d'autre n'a changé.
# Retour à la main : systemctl disable --now tor; systemctl stop tor@default; systemctl disable --now aede-tor-essai.timer
set -u; umask 022; export LC_ALL=C.UTF-8 TZ=Europe/Paris
CLAUDE=5.222.107.198; AEDE=2.31.204.41; BOITE=8779; FIN=$(( $(date +%s) + 780 ))
N=$(cat /var/lib/aede-poseur/nom 2>/dev/null)
reste(){ echo $(( FIN - $(date +%s) )); }
[ "$(id -u)" = 0 ] || { echo "ROUGE 0 il faut root"; exit 1; }

case "$N" in
  citadelle-2) MOI=$CLAUDE; PORT=8777; S=godgift; SOEUR=$AEDE; PS=8790; QUI="le phare principal";;
  aede-ia) MOI=$AEDE; PORT=8790; S=godgift-phare; SOEUR=$CLAUDE; PS=8777; QUI="le phare de Claude";;
  *) echo "ROUGE 0 serveur inattendu : rien touché"; exit 1;; esac

A=/var/lib/aede-tor; RC=/etc/tor/torrc; HS=/var/lib/tor/godgift_phare; U=/etc/systemd/system; L=/usr/local/lib/aede-tor
install -d -m 700 $A; D=$(mktemp -d $A/boite.XXXXXX); J=$D/journal; : > $J
dire(){ echo "$*" | tee -a $J; }; ok(){ dire "VERT $*"; }
SRV=
ranger(){ [ -n "$SRV" ] && { kill "$SRV" 2>/dev/null; ufw delete allow from $AEDE to any port $BOITE proto tcp >/dev/null 2>&1; }; rm -rf "$D"; }
rendre(){ # Claude : le compte rendu reste lisible par aede-ia, au plus jusqu'à la fin du délai. aede-ia : il ajoute celui de Claude au sien
  if [ -n "$SRV" ]; then cp $J $D/rapport.neuf && mv $D/rapport.neuf $D/rapport; while [ "$(reste)" -gt -60 ] && [ ! -e $D/lu ]; do sleep 2; done
  elif [ $N = aede-ia ]; then local r=$(cat $D/recu 2>/dev/null); FIN=$((FIN + 50)); while [ "$(reste)" -gt 0 ] && [ -z "$r" ]; do r=$(curl -fs --max-time 8 http://$CLAUDE:$BOITE/rapport | head -c 6000); [ -n "$r" ] || sleep 3; done
    echo; echo "--- Phare de Claude"; echo "${r:-ROUGE compte rendu non reçu}"; grep -q '^== FIN VERTE' <<<"$r" || { ranger; exit 1; }; fi
  ranger; exit "$1"; }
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

# --- La boîte, sur le serveur de Claude, ouverte à aede-ia seulement, le temps de cette pose. aede-ia n'ouvre aucune porte.
if [ $N = citadelle-2 ]; then
command -v ufw >/dev/null && ufw status | grep -q '^Status: active' || rouge "1 pare-feu absent ou arrêté"
ss -ltnH "sport = :$BOITE" | grep -q . && rouge "1 porte $BOITE déjà prise"
python3 -I - $D $BOITE $AEDE <<'PY' &
import http.server, os, re, sys
d, port, aede = sys.argv[1], int(sys.argv[2]), sys.argv[3]
class B(http.server.BaseHTTPRequestHandler):
    timeout = 10
    def log_message(self, *a): pass
    def do_GET(self):
        m = re.fullmatch(r"/voici/([a-z2-7]{56}\.onion)", self.path)
        if m and self.client_address[0] == aede:
            open(os.path.join(d, "soeur.neuf"), "w").write(m.group(1)); os.replace(os.path.join(d, "soeur.neuf"), os.path.join(d, "soeur")); b = b"ok"
        else:
            n = {"/adresse": "adresse", "/rapport": "rapport"}.get(self.path)
            try: b = open(os.path.join(d, n), "rb").read()
            except (OSError, TypeError): self.send_response(404); self.end_headers(); return
        self.send_response(200); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b); self.wfile.flush()
        if self.path == "/rapport" and self.client_address[0] == aede: open(os.path.join(d, "lu"), "w").close()
http.server.ThreadingHTTPServer(("0.0.0.0", port), B).serve_forever()
PY
SRV=$!; for i in $(seq 1 20); do ss -ltnH "sport = :$BOITE" | grep -q . && break; sleep .5; done; ss -ltnH "sport = :$BOITE" | grep -q . || rouge "1 la boîte d'échange ne s'ouvre pas"
ufw allow from $AEDE to any port $BOITE proto tcp >/dev/null || rouge "1 boîte non ouverte"
ok "1 boîte d'échange ouverte pour aede-ia seulement"
else   # le phare principal attend que celui de Claude soit sûr ; sans son adresse, il ne touche à rien
P=; while [ "$(reste)" -gt 330 ]; do P=$(curl -fs --max-time 8 http://$SOEUR:$BOITE/adresse); [[ "$P" =~ ^[a-z2-7]{56}\.onion$ ]] && break; P=; curl -fs --max-time 8 http://$SOEUR:$BOITE/rapport > $D/recu && [ -s $D/recu ] && break; sleep 4; done   # un compte rendu sans adresse : Claude s'est arrêté
[ -n "$P" ] || rouge "1 le phare de Claude n'est pas vert : le phare principal n'est pas touché"
ok "1 le phare de Claude a passé ses sept premiers contrôles"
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

# --- Par Tor : mon phare, puis l'autre
T="--socks5-hostname 127.0.0.1:9050"
par_tor(){ local r; while [ "$(reste)" -gt "$2" ]; do r=$(carte 40 $T http://$1/gg/carte) && [ -n "$r" ] && { echo "$r"; return 0; }; sleep 5; done; return 1; }
[ "$(par_tor $O 110)" = "$ICI" ] && ok "6 ma carte signée arrive par Tor, même identité" || rouge "6 mon phare ne répond pas par Tor"
defendu http://$O $T || rouge "7 PAR TOR le cockpit n'est pas refusé ($DIT)"
ok "7 par Tor : 21 lectures du cockpit et une commande, toutes refusées"
if [ $N = citadelle-2 ]; then echo "$O" > $D/adresse.neuf && mv $D/adresse.neuf $D/adresse; P=
  while [ "$(reste)" -gt 60 ]; do P=$(cat $D/soeur 2>/dev/null); [ -n "$P" ] && break; sleep 3; done
else curl -fs --max-time 8 --retry 3 http://$SOEUR:$BOITE/voici/$O >/dev/null; fi
CROISE=non
if [ -z "$P" ]; then dire "ROUGE 8 $QUI n'a pas donné son adresse à temps ; mon phare reste joignable par Tor"
else ELLE=$(carte 10 http://$SOEUR:$PS/gg/carte); R=$(par_tor $P 30)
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
