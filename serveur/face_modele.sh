#!/bin/bash
# Pose la serrure Face ID à côté du poseur (même script pour les 4 serveurs). Aucun secret : la clé ci-dessous est la moitié PUBLIQUE de la clé d'accès d'Arthur.
# Ensuite, ce serveur exécute les gestes signés par son iPhone. L'approbation par GitHub reste en place, inchangée : c'est la porte de secours.
# Retour arrière : systemctl disable --now aede-face.timer      Pause : touch /var/lib/aede-poseur/FACE_STOP
set -u; umask 022
ok(){ echo "VERT $*"; }; ko(){ echo "ROUGE $*"; }
E=/var/lib/aede-poseur; L=/usr/local/lib/aede-face; K=/etc/aede-face; U=/etc/systemd/system
[ "$(id -u)" = 0 ] && [ -f $E/nom ] && [ -f /usr/local/lib/aede-poseur/poseur.py ] || { ko "0 le poseur n'est pas ici : rien touché"; exit 1; }
N=$(cat $E/nom); case "$N" in aede-ia|citadelle-2|citadelle-chatgpt|citadelle-gemini) ;; *) ko "0 serveur inconnu : rien touché"; exit 1;; esac
echo "== Face ID sur $N - $(TZ=Europe/Paris date '+%d/%m/%Y %H:%M:%S') Paris"
for c in python3 openssl systemctl; do command -v $c >/dev/null || { ko "1 $c absent : rien touché"; exit 1; }; done
AVANT=$(sha256sum /usr/local/lib/aede-poseur/poseur.py)
T=$(mktemp -d /root/face.XXXXXX); trap 'rm -rf "$T"' EXIT
cat > $T/face.py <<'PYFACE'
@@PROGRAMME@@
PYFACE
cat > $T/cle.pem <<'PEM'
@@CLE@@
PEM
[ "$(sha256sum $T/face.py | cut -d' ' -f1)" = @@SHA@@ ] && ok "1 programme conforme" || { ko "1 programme altéré : rien touché"; exit 1; }
[ "$(openssl pkey -pubin -in $T/cle.pem -outform DER 2>/dev/null | sha256sum | cut -d' ' -f1)" = @@SHACLE@@ ] && ok "2 clé d'Arthur conforme (@@COURT@@)" || { ko "2 clé altérée : rien touché"; exit 1; }
# Épreuve avec une clé d'essai, tirée ici et jetée : un geste bon passe, quatre gestes faux sont refusés.
cat > $T/epreuve.py <<'PYEP'
import base64, hashlib, importlib.util, json, os, subprocess, sys, time
T = sys.argv[1]
s = importlib.util.spec_from_file_location("face", T + "/face.py"); F = importlib.util.module_from_spec(s); s.loader.exec_module(F)
F.ETAT = T
o = lambda *a: subprocess.run(["openssl", *a], check=True, capture_output=True)
o("ecparam", "-name", "prime256v1", "-genkey", "-noout", "-out", T + "/k"); o("pkey", "-in", T + "/k", "-pubout", "-out", T + "/p")
b = lambda x: base64.urlsafe_b64encode(x).decode().rstrip("=")
def geste(uv=5, origine=F.ORIGINE, age=0, **k):
    g = {"v": F.VERSION, "acte": "dialogue", "serveurs": ["citadelle-2"], "t": int((time.time() - age) * 1000), "alea": os.urandom(16).hex(), "etat": "ARRET", **k}
    c = json.dumps({"type": "webauthn.get", "challenge": b(json.dumps(g).encode()), "origin": origine, "crossOrigin": False}).encode()
    a = hashlib.sha256(F.DOMAINE.encode()).digest() + bytes([uv]) + bytes(4)
    open(T + "/m", "wb").write(a + hashlib.sha256(c).digest()); o("dgst", "-sha256", "-sign", T + "/k", "-out", T + "/g", T + "/m")
    return json.dumps({"c": b(c), "a": b(a), "s": b(open(T + "/g", "rb").read())})
def passe(t, cle=T + "/p"):
    try:
        return bool(F.verifier(t, time.time(), cle))
    except F.Refus:
        return False
r = [passe(geste()), passe(geste(), T + "/cle.pem"), passe(geste(uv=1)), passe(geste(origine="https://faux.example")), passe(geste(age=8000))]
sys.exit(0 if r == [True, False, False, False, False] else "épreuve : " + str(r))
PYEP
python3 -I $T/epreuve.py $T && ok "3 épreuve : le bon geste passe, les faux sont refusés" || { ko "3 épreuve : rien touché"; exit 1; }
install -d -m 755 $L $K; install -m 644 $T/cle.pem $K/cle.pem.neuf && mv $K/cle.pem.neuf $K/cle.pem; install -m 755 $T/face.py $L/face.py.neuf && mv $L/face.py.neuf $L/face.py
printf '[Unit]\nDescription=Serrure Face ID %s\nAfter=network-online.target\nWants=network-online.target\n[Service]\nType=oneshot\nExecStart=%s/face.py\nTimeoutStartSec=1200\nKillMode=process\n' "$N" $L > $U/aede-face.service
printf '[Unit]\nDescription=Serrure Face ID, toutes les minutes\n[Timer]\nOnActiveSec=60\nOnBootSec=90\nOnUnitInactiveSec=60\nAccuracySec=5\n[Install]\nWantedBy=timers.target\n' > $U/aede-face.timer
systemctl daemon-reload; systemctl enable aede-face.timer >/dev/null 2>&1; systemctl restart aede-face.timer
systemctl is-active --quiet aede-face.timer && ok "4 serrure en route, un passage par minute" || { systemctl disable --now aede-face.timer 2>/dev/null; ko "4 minuterie : serrure arrêtée"; exit 1; }
[ "$AVANT" = "$(sha256sum /usr/local/lib/aede-poseur/poseur.py)" ] && ok "5 secours GitHub inchangé" || ko "5 poseur modifié"
python3 -I - $L/face.py <<'PYREL' && ok "6 boîte à gestes joignable" || ko "6 boîte à gestes injoignable pour l'instant : la serrure réessaie chaque minute"
import importlib.util, sys
s = importlib.util.spec_from_file_location("face", sys.argv[1]); F = importlib.util.module_from_spec(s); s.loader.exec_module(F)
try:
    F.recus(); F.annoncer(open(F.ETAT + "/nom").read().strip(), "0" * 64, "pret2")
except F.Panne as x:
    sys.exit(str(x))
PYREL
echo "== FIN"
