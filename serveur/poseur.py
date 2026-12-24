#!/usr/bin/python3 -I
# Poseur v1 : sur CE serveur, pose en root UN script, seulement si Arthur l'a approuvé depuis GitHub.
# L'approbation est un jeton signé par GitHub, lié à l'empreinte du script. Aucun secret ici, aucun port ouvert : le serveur va chercher.
import base64, fcntl, hashlib, http.client, json, os, re, shutil, signal, subprocess, sys, tempfile, time, urllib.error, urllib.request

ORDRE = "https://raw.githubusercontent.com/SpawnTNT/serveur/main/ordre_%s.json"
CLES = "https://token.actions.githubusercontent.com/.well-known/jwks"
ETAT = "/var/lib/aede-poseur"
ATTENDU = {"iss": "https://token.actions.githubusercontent.com", "repository": "SpawnTNT/serveur", "repository_owner_id": "130414769",
           "actor_id": "130414769", "event_name": "workflow_dispatch", "ref": "refs/heads/main", "run_attempt": "1",
           "workflow_ref": "SpawnTNT/serveur/.github/workflows/poser.yml@refs/heads/main"}
AGE_MAX, DUREE_MAX = 7200, 900
PREFIXE = bytes.fromhex("3031300d060960864801650304020105000420")  # DigestInfo SHA-256 (RFC 8017)


class Refus(Exception):
    pass


PANNE = (OSError, http.client.HTTPException, ValueError, KeyError, TypeError, Refus)  # panne passagère : rien n'est consommé


def lire(url, maxi):
    with urllib.request.urlopen(urllib.request.Request(url, headers={"Cache-Control": "no-cache"}), timeout=20) as r:
        b = r.read(maxi + 1)
    if len(b) > maxi:
        raise Refus("réponse trop grande")
    return b


def b64(s):
    if not isinstance(s, str) or not re.fullmatch(r"[A-Za-z0-9_-]+", s):
        raise Refus("jeton mal formé")
    return base64.urlsafe_b64decode(s + "=" * (-len(s) % 4))


def verifier_jeton(jeton, cles, empreinte, attendu, maintenant, serveur="aede-ia"):
    p = jeton.split(".") if isinstance(jeton, str) and len(jeton) < 10000 else []
    if len(p) != 3:
        raise Refus("jeton mal formé")
    tete, corps, sig = json.loads(b64(p[0])), json.loads(b64(p[1])), b64(p[2])
    if not isinstance(tete, dict) or not isinstance(corps, dict) or tete.get("alg") != "RS256":
        raise Refus("algorithme refusé")
    k = [c for c in cles["keys"] if c.get("kid") == tete.get("kid") and c.get("kty") == "RSA"]
    if len(k) != 1:
        raise Refus("clé GitHub inconnue")
    n, e = int.from_bytes(b64(k[0]["n"]), "big"), int.from_bytes(b64(k[0]["e"]), "big")
    t = (n.bit_length() + 7) // 8
    if t < 256 or len(sig) != t:
        raise Refus("signature de mauvaise taille")
    suite = PREFIXE + hashlib.sha256((p[0] + "." + p[1]).encode()).digest()
    if pow(int.from_bytes(sig, "big"), e, n).to_bytes(t, "big") != b"\0\1" + b"\xff" * (t - 3 - len(suite)) + b"\0" + suite:
        raise Refus("signature GitHub fausse")
    for c, v in dict(attendu, aud=serveur + ":poser:" + empreinte).items():
        if corps.get(c) != v:
            raise Refus(f"champ {c} inattendu : {str(corps.get(c))[:80]}")
    if not isinstance(corps.get("iat"), int) or not -300 <= maintenant - corps["iat"] <= AGE_MAX:
        raise Refus("approbation trop ancienne ou datée du futur")
    if not re.fullmatch(r"[0-9]{1,18}", str(corps.get("run_id"))):
        raise Refus("numéro d'approbation absent")
    return int(corps["run_id"])


def deposer(nom, texte):
    """Compte rendu dans le dossier d'échange, par l'accès Drive déjà présent du compte claude."""
    with open(os.path.join(ETAT, nom), "w", encoding="utf-8") as f:
        f.write(texte)
    try:
        r = open(os.path.join(ETAT, "remote"), encoding="utf-8").read().split()
        subprocess.run(["sudo", "-u", "claude", "-H", "rclone", "rcat", r[0] + nom, "--drive-root-folder-id", r[1]],
                       input=texte.encode(), timeout=60, check=True, capture_output=True)
    except Exception as x:
        print("compte rendu non monté au Drive :", type(x).__name__, (getattr(x, "stderr", None) or b"")[:200].decode("utf-8", "replace"))


def heure():
    return subprocess.run(["date", "+%Y-%m-%d_%H%M%S"], env={"TZ": "Europe/Paris", "PATH": "/usr/bin:/bin"}, capture_output=True, text=True).stdout.strip()


def passage():
    if os.path.exists(os.path.join(ETAT, "STOP")):
        return print("en arrêt (fichier STOP)")
    try:
        serveur = open(os.path.join(ETAT, "nom")).read().strip()  # une approbation ne vaut que pour le serveur nommé
        o = json.loads(lire(ORDRE % serveur, 2_000_000))
    except urllib.error.HTTPError as x:
        return print("aucun ordre" if x.code == 404 else f"GitHub répond {x.code}")
    except PANNE as x:
        return print("ordre illisible, nouvel essai au prochain passage :", type(x).__name__)
    h = hashlib.sha256(json.dumps(o, sort_keys=True).encode()).hexdigest()
    vu = os.path.join(ETAT, "dernier_ordre")
    if os.path.exists(vu) and open(vu).read() == h:
        return print("rien de nouveau")
    c = os.path.join(ETAT, "compteur")
    try:
        cles = json.loads(lire(CLES, 200_000))
        cles["keys"][0]["kid"]
        dernier = int(open(c).read()) if os.path.exists(c) else 0
    except PANNE as x:
        return print("clés GitHub ou compteur illisibles, nouvel essai au prochain passage :", type(x).__name__)
    try:
        if not isinstance(o, dict) or not re.fullmatch(r"[A-Za-z0-9_.-]{1,80}\.sh", str(o.get("nom"))):
            raise Refus("ordre mal formé")
        script = base64.b64decode(o["script"], validate=True)
        empreinte = hashlib.sha256(script).hexdigest()
        run = verifier_jeton(o.get("jeton"), cles, empreinte, ATTENDU, time.time(), serveur)
        if run <= dernier:
            raise Refus("approbation déjà utilisée")
    except (Refus, ValueError, KeyError, TypeError, AttributeError) as x:
        ecrire(vu, h)
        deposer(f"RAPPORT_POSEUR_{heure()}_REFUS.md", f"# Poseur {serveur} : ordre REFUSÉ, rien lancé\nRaison : {str(x)[:200]}\n")
        return print("REFUS :", x)
    ecrire(c, str(run))  # noté sur le disque AVANT de lancer : une coupure ne fait jamais rejouer
    ecrire(vu, h)
    d = tempfile.mkdtemp(prefix="pose_", dir=ETAT)
    f = os.path.join(d, o["nom"])
    with open(f, "wb") as g:
        g.write(script)
    debut = heure()
    with open(os.path.join(ETAT, "sortie"), "w+b") as so:  # un fichier : un service laissé en marche ne bloque pas la fin
        pr = subprocess.Popen(["/bin/bash", f], stdin=subprocess.DEVNULL, stdout=so, stderr=subprocess.STDOUT, cwd=d, start_new_session=True,
                              env={"PATH": "/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin", "HOME": "/root", "LANG": "C.UTF-8"})
        try:
            code = pr.wait(DUREE_MAX)
        except subprocess.TimeoutExpired:
            os.killpg(pr.pid, signal.SIGKILL)
            pr.wait()
            code = "arrêté, trop long"
        so.seek(max(0, so.seek(0, 2) - 20000))
        sortie = so.read()
    shutil.rmtree(d, ignore_errors=True)
    deposer(f"RAPPORT_POSEUR_{debut}_{'VERT' if code == 0 else 'ROUGE'}.md",
            f"# Poseur {serveur} : {o['nom']}\nDébut {debut}, fin {heure()} (Paris). Approbation GitHub n° {run}. SHA-256 {empreinte}. Code : {code}\n\n```\n"
            + sortie.decode("utf-8", "replace") + "\n```\n")
    print("lancé, code", code)


def ecrire(f, texte):
    with open(f + ".neuf", "w") as g:
        g.write(texte)
        g.flush()
        os.fsync(g.fileno())
    os.replace(f + ".neuf", f)


if __name__ == "__main__":
    os.umask(0o077)
    verrou = open(os.path.join(ETAT, "verrou"), "w")
    try:
        fcntl.flock(verrou, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        sys.exit("un passage est déjà en cours")
    passage()
