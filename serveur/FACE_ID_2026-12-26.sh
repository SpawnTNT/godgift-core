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
#!/usr/bin/python3 -I
# Serrure Face ID v1.1 : sur CE serveur, exécute UN geste signé par l'iPhone d'Arthur (clé d'accès, Face ID ou code du téléphone).
# À côté du poseur v1, qui reste intact : l'approbation par GitHub est la porte de secours. Aucun secret ici, aucun port ouvert : le serveur va chercher.
# La boîte à gestes (www.angedeleau.com/api/gestes) n'est PAS de confiance : seule compte la signature, vérifiée ici avec la clé publique posée en root.
# Trois gestes, et rien d'autre : poser (un script précis, par son SHA-256), dialogue (MARCHE ou ARRET), reponse (une phrase, déposée pour Claude).
# Arrêt de cette seule serrure : touch /var/lib/aede-poseur/FACE_STOP      Arrêt des deux : touch /var/lib/aede-poseur/STOP
import base64, fcntl, hashlib, http.client, json, os, re, shutil, signal, subprocess, sys, tempfile, time, urllib.request

ETAT = "/var/lib/aede-poseur"
CLE = "/etc/aede-face/cle.pem"
GESTES = "https://www.angedeleau.com/api/gestes"
ANNONCES = GESTES + "?annonce"
SCRIPTS = "https://raw.githubusercontent.com/SpawnTNT/godgift-core/main/serveur/"
ORIGINE, DOMAINE, VERSION = "https://spawntnt.github.io", "spawntnt.github.io", "aede-face-1"
REGLAGE = "https://raw.githubusercontent.com/SpawnTNT/godgift-core/main/serveur/DIALOGUE.txt"
SERVEURS = {"aede-ia", "citadelle-2", "citadelle-chatgpt", "citadelle-gemini"}
AGE_MAX, AVANCE_MAX, DUREE_MAX, GARDE = 7200, 300, 900, 7 * 86400
CHAMPS = {"poser": {"id", "nom", "sha"}, "dialogue": {"etat"}, "reponse": {"id", "choix", "phrase"}}


class Refus(Exception):
    pass


class Panne(Exception):
    pass


def lire(url, maxi, coupe=False):
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers={"Cache-Control": "no-cache", "User-Agent": "aede-face/1"}), timeout=20) as r:
            b = r.read(maxi + 1)
    except (OSError, http.client.HTTPException, ValueError) as x:
        raise Panne(type(x).__name__)
    if len(b) > maxi and not coupe:
        raise Panne("réponse trop grande")
    return b


def b64(s, maxi=4096):
    if not isinstance(s, str) or len(s) > maxi or not re.fullmatch(r"[A-Za-z0-9_-]+", s):
        raise Refus("texte mal formé")
    return base64.urlsafe_b64decode(s + "=" * (-len(s) % 4))


def strict(b):
    """JSON sans clé en double : ce qui est vérifié est exactement ce qui est utilisé."""
    def paires(p):
        d = dict(p)
        if len(d) != len(p):
            raise Refus("clé en double")
        return d
    d = json.loads(b.decode("utf-8"), object_pairs_hook=paires)
    if not isinstance(d, dict):
        raise Refus("objet attendu")
    return d


def signature_bonne(donnees, sig, cle=None):
    with tempfile.TemporaryDirectory(prefix="face_", dir=ETAT) as d:
        for n, v in (("d", donnees), ("s", sig)):
            with open(os.path.join(d, n), "wb") as f:
                f.write(v)
        r = subprocess.run(["openssl", "dgst", "-sha256", "-verify", cle or CLE, "-signature", d + "/s", d + "/d"], capture_output=True, timeout=20)
    return r.returncode == 0 and r.stdout.strip() == b"Verified OK"


def verifier(texte, maintenant, cle=None):
    """Rend (geste, repère) si et seulement si la clé d'Arthur a signé CE geste, avec vérification de la personne (Face ID ou code)."""
    try:
        m = strict(texte.encode("utf-8"))
        if set(m) != {"c", "a", "s"}:
            raise Refus("enveloppe inattendue")
        client, auth, sig = b64(m["c"]), b64(m["a"]), b64(m["s"])
        c = strict(client)
        if c.get("type") != "webauthn.get" or c.get("origin") != ORIGINE or c.get("crossOrigin", False) is not False or "topOrigin" in c:
            raise Refus("page d'origine inattendue")
        if len(auth) < 37 or auth[:32] != hashlib.sha256(DOMAINE.encode()).digest():
            raise Refus("domaine inattendu")
        if auth[32] & 5 != 5:  # présence (1) et vérification de la personne (4)
            raise Refus("personne non vérifiée")
        defi = b64(c.get("challenge"))
        g = strict(defi)
        acte = g.get("acte")
        if g.get("v") != VERSION or acte not in CHAMPS or set(g) != {"v", "acte", "serveurs", "t", "alea"} | CHAMPS[acte]:
            raise Refus("geste inconnu")
        if type(g["t"]) is not int or not 0 < g["t"] < 10**14 or not -AVANCE_MAX <= maintenant - g["t"] / 1000 <= AGE_MAX:
            raise Refus("geste trop ancien ou daté du futur")
        s = g["serveurs"]
        if not isinstance(s, list) or not s or not all(isinstance(x, str) and x in SERVEURS for x in s) or len(set(s)) != len(s):
            raise Refus("serveurs inattendus")
        T = lambda k, r: isinstance(g[k], str) and re.fullmatch(r, g[k])
        if not T("alea", r"[0-9a-f]{32}"):
            raise Refus("aléa absent")
        if "id" in g and not T("id", r"[a-z0-9._-]{1,60}"):
            raise Refus("numéro de demande mal formé")
        if acte == "poser" and not (T("nom", r"[A-Za-z0-9_][A-Za-z0-9_.-]{0,76}\.sh") and T("sha", r"[0-9a-f]{64}")):
            raise Refus("script mal nommé")
        if acte == "dialogue" and g["etat"] not in ("MARCHE", "ARRET"):
            raise Refus("état inconnu")
        if acte == "reponse" and not (g["choix"] in ("oui", "non") and T("phrase", r"(Oui|Non)\b[^\x00-\x1f]{0,400}")
                                      and g["phrase"][:3].lower() == g["choix"]):
            raise Refus("réponse mal formée")
    except Refus:
        raise
    except (ValueError, KeyError, TypeError, AttributeError, RecursionError, ArithmeticError) as x:
        raise Refus("illisible : " + type(x).__name__)
    if not signature_bonne(auth + hashlib.sha256(client).digest(), sig, cle):
        raise Refus("signature fausse")
    return g, hashlib.sha256(defi).hexdigest()  # le repère vient du geste, pas de la signature : une signature retouchée ne le change pas


def ecrire(f, texte):
    with open(f + ".neuf", "w", encoding="utf-8") as g:
        g.write(texte)
        g.flush()
        os.fsync(g.fileno())
    os.replace(f + ".neuf", f)
    d = os.open(os.path.dirname(f), os.O_RDONLY)
    try:
        os.fsync(d)
    finally:
        os.close(d)


def memoire():
    """vus : {repère: heure}. poses : {demande:empreinte: résultat}. reponses : {demande: heure signée}. dialogue : heure du dernier réglage.
    pont : minuterie coupée ici en attendant que DIALOGUE.txt dise ARRET. haut : plus grande heure vue. Illisible = on s'arrête."""
    f = os.path.join(ETAT, "face.json")
    if not os.path.exists(f):
        return {"vus": {}, "poses": {}, "reponses": {}, "dialogue": 0, "pont": False, "haut": 0}
    with open(f, encoding="utf-8") as g:
        m = json.load(g)
    if set(m) != {"vus", "poses", "reponses", "dialogue", "pont", "haut"}:
        raise ValueError("mémoire inattendue")
    return m


def heure(t=None):
    return subprocess.run(["date", "-d", "@%d" % (time.time() if t is None else t), "+%Y-%m-%d_%H%M%S"], env={"TZ": "Europe/Paris", "PATH": "/usr/bin:/bin"}, capture_output=True, text=True).stdout.strip()


def deposer(nom, texte):
    """Compte rendu gardé ici et, là où l'accès Drive existe (aede-ia), monté dans le dossier d'échange."""
    ecrire(os.path.join(ETAT, nom), texte)
    r = os.path.join(ETAT, "remote")
    if not os.path.exists(r):
        return True
    try:
        a = open(r, encoding="utf-8").read().split()
        subprocess.run(["sudo", "-u", "claude", "-H", "rclone", "rcat", a[0] + nom, "--drive-root-folder-id", a[1]],
                       input=texte.encode(), timeout=60, check=True, capture_output=True)
        return True
    except Exception as x:
        print("compte rendu non monté au Drive :", type(x).__name__)
        return False


def annoncer(serveur, repere, etat):
    """Pour l'affichage du cockpit seulement : cette annonce n'est pas signée et ne prouve rien."""
    corps = json.dumps({"s": serveur, "h": repere[:32], "e": etat}).encode()
    for essai in range(3):  # la boîte accepte une écriture par seconde : une annonce trop rapprochée est refaite
        try:
            return urllib.request.urlopen(urllib.request.Request(ANNONCES, data=corps, headers={"User-Agent": "aede-face/1"}), timeout=15).close()
        except (OSError, http.client.HTTPException) as x:
            print("annonce non partie :", type(x).__name__)
            if essai < 2:
                time.sleep(2)


def recus():
    """Les gestes gardés par la boîte du site (12 h). Elle a déjà vérifié la signature, mais on ne la croit pas : verifier() refait tout ici."""
    try:
        l = json.loads(lire(GESTES + "?t=%d" % time.time(), 400_000).decode("utf-8"))["gestes"]
    except (ValueError, KeyError, TypeError, RecursionError) as x:
        raise Panne("boîte illisible : " + type(x).__name__)
    if not isinstance(l, list):
        raise Panne("boîte illisible")
    return list(dict.fromkeys(t for t in l if isinstance(t, str) and len(t) <= 4096))


def lancer(g, script):
    d = tempfile.mkdtemp(prefix="pose_", dir=ETAT)
    f = os.path.join(d, g["nom"])
    with open(f, "wb") as h:
        h.write(script)
    try:
        with open(os.path.join(ETAT, "sortie_face"), "w+b") as so:  # un fichier : un service laissé en marche ne bloque pas la fin
            pr = subprocess.Popen(["/bin/bash", f], stdin=subprocess.DEVNULL, stdout=so, stderr=subprocess.STDOUT, cwd=d, start_new_session=True,
                                  env={"PATH": "/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin", "HOME": "/root", "LANG": "C.UTF-8"})
            try:
                code = pr.wait(DUREE_MAX)
            except subprocess.TimeoutExpired:
                os.killpg(pr.pid, signal.SIGKILL)
                pr.wait()
                code = "arrêté, trop long"
            so.seek(max(0, so.seek(0, 2) - 20000))
            return code, so.read().decode("utf-8", "replace")
    finally:
        shutil.rmtree(d, ignore_errors=True)


def executer(serveur, g, repere, m):
    """La mémoire est écrite sur le disque AVANT d'agir : une coupure ne fait jamais rejouer."""
    def noter():
        m["vus"][repere], m["haut"] = g["t"], max(m["haut"], g["t"])
        ecrire(os.path.join(ETAT, "face.json"), json.dumps(m))
    debut, qui = heure(), f"signé par Face ID le {time.strftime('%d/%m/%Y %H:%M:%S', time.gmtime(g['t'] / 1000))} UTC, repère {repere[:16]}"
    if g["acte"] == "poser":
        k = g["id"] + ":" + g["sha"]
        if k in m["poses"]:  # jamais deux fois : on redit seulement ce que la première fois a donné
            noter()
            annoncer(serveur, repere, {"ok": "deja", "echec": "echec"}.get(m["poses"][k], "inconnu"))
            return print("demande déjà exécutée :", g["id"], m["poses"][k])
        script = lire(SCRIPTS + g["nom"] + "?t=%d" % time.time(), 1_000_000)  # une panne ici ne consomme rien
        if hashlib.sha256(script).hexdigest() != g["sha"]:
            raise Panne("le script servi n'est pas (encore) celui qui est signé")
        m["poses"][k] = "lance"
        noter()
        annoncer(serveur, repere, "recu")
        code, sortie = lancer(g, script)
        m["poses"][k] = "ok" if code == 0 else "echec"
        ecrire(os.path.join(ETAT, "face.json"), json.dumps(m))
        deposer(f"RAPPORT_FACE_{debut}_{'VERT' if code == 0 else 'ROUGE'}.md",
                f"# Face ID {serveur} : {g['nom']}\nDemande {g['id']}, {qui}. Début {debut}, fin {heure()} (Paris). SHA-256 {g['sha']}. Code : {code}\n\n```\n{sortie}\n```\n")
        annoncer(serveur, repere, "ok" if code == 0 else "echec")
        return print("lancé, code", code)
    if g["acte"] == "dialogue":
        if g["t"] <= m["dialogue"]:
            noter()
            return print("réglage plus ancien que le dernier : ignoré")
        marche = g["etat"] == "MARCHE"
        m["dialogue"], m["pont"] = g["t"], not marche
        noter()
        r = subprocess.run(["systemctl", "enable" if marche else "disable", "--now", "aede-ia-tour.timer"], capture_output=True, timeout=60).returncode
        if not marche:
            subprocess.run(["systemctl", "stop", "--no-block", "aede-ia-tour.service"], capture_output=True, timeout=60)
        annoncer(serveur, repere, "ok" if r == 0 else "echec")
        return print("dialogue", g["etat"], "code", r)
    if g["t"] <= m["reponses"].get(g["id"], 0):
        noter()
        annoncer(serveur, repere, "remplace")
        return print("réponse plus ancienne que la dernière : ignorée")
    bon = deposer(f"DECISION_{heure(g['t'] / 1000)}_{g['choix'].upper()}_{g['id']}.md",
                  f"# Décision d'Arthur : {g['choix'].upper()}\nDemande : {g['id']}\nPhrase signée : {g['phrase']}\nPreuve : {qui}, vérifié par {serveur} à {debut} (Paris).\n")
    if not bon:
        raise Panne("décision non déposée au Drive")  # rien n'est consommé : nouvel essai dans une minute
    m["reponses"][g["id"]] = g["t"]
    noter()
    annoncer(serveur, repere, "ok")
    print("décision déposée", g["choix"])


def lever_pont(m):
    """L'arrêt par Face ID coupe la minuterie tout de suite. Dès que DIALOGUE.txt dit ARRET, ce fichier suffit : la minuterie est remise,
    pour que le bouton GitHub puisse relancer. Le fichier reste le seul réglage durable."""
    try:
        if lire(REGLAGE + "?t=%d" % time.time(), 100).decode("ascii", "replace").strip() != "ARRET":
            return
    except Panne:
        return
    if subprocess.run(["systemctl", "enable", "--now", "aede-ia-tour.timer"], capture_output=True, timeout=60).returncode == 0:
        m["pont"] = False
        ecrire(os.path.join(ETAT, "face.json"), json.dumps(m))
        print("arrêt repris par DIALOGUE.txt")


def passage():
    if any(os.path.exists(os.path.join(ETAT, x)) for x in ("STOP", "FACE_STOP")):
        return print("en arrêt")
    serveur = open(os.path.join(ETAT, "nom")).read().strip()
    m, bons = memoire(), []
    try:
        textes = recus()
    except Panne as x:
        return print("boîte illisible, nouvel essai dans une minute :", x)
    maintenant = time.time()
    if maintenant < m["haut"] / 1000 - AVANCE_MAX - 60:
        return print("l'horloge a reculé : rien n'est exécuté")
    for t in textes:
        try:
            g, r = verifier(t, maintenant)
        except Exception as x:  # un message piégé ne doit jamais empêcher de lire le suivant
            print("écarté :", type(x).__name__, str(x)[:120])
            continue
        if serveur in g["serveurs"] and r not in m["vus"] and r not in [b[1] for b in bons]:
            bons.append((g, r))
    m["vus"] = {k: v for k, v in m["vus"].items() if v / 1000 > maintenant - GARDE}
    for g, r in sorted(bons, key=lambda b: b[0]["t"]):
        try:
            executer(serveur, g, r, m)
        except Panne as x:
            print("panne passagère, nouvel essai dans une minute :", x)
        except Exception as x:
            print("geste en échec :", type(x).__name__, str(x)[:200])
    if m["pont"]:
        lever_pont(m)


if __name__ == "__main__":
    os.umask(0o077)
    if sys.argv[1:] == ["--verifier"]:  # utilisé par l'installateur et par GitHub : lit un geste, dit s'il est bon, ne fait rien
        try:
            print(json.dumps(verifier(sys.stdin.read().strip(), time.time())[0], ensure_ascii=False))
        except Refus as x:
            sys.exit("REFUS : " + str(x))
        sys.exit(0)
    verrou = open(os.path.join(ETAT, "verrou"), "w")  # le même que le poseur v1 : jamais deux poses en même temps
    try:
        fcntl.flock(verrou, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        sys.exit("un passage est déjà en cours")
    passage()
PYFACE
cat > $T/cle.pem <<'PEM'
-----BEGIN PUBLIC KEY-----
MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEpV1SDDAWbTGKnmAQGBSMpDHW2sXa
bTk9RQCvJ7+cITSrt0WsRxQFsqIJCw2SPObW0y5x7Pbr5ftwR00S4NtTuA==
-----END PUBLIC KEY-----
PEM
[ "$(sha256sum $T/face.py | cut -d' ' -f1)" = caba27f9155066687f8975bca41de54895bd0b877ca2d225b2d8ffe8ff6c3d93 ] && ok "1 programme conforme" || { ko "1 programme altéré : rien touché"; exit 1; }
[ "$(openssl pkey -pubin -in $T/cle.pem -outform DER 2>/dev/null | sha256sum | cut -d' ' -f1)" = 6cc3996af876e7d4b086d71b54845cfa8439a7dd06fcee36ede9c4ab98c685ee ] && ok "2 clé d'Arthur conforme (6cc3 996a)" || { ko "2 clé altérée : rien touché"; exit 1; }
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
