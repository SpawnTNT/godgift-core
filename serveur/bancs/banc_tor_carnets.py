"""Banc de TOR_CARNETS.sh : le script MOT POUR MOT, sur un faux serveur (cette machine d'essai, en root). Il doit LIRE et ne rien changer.
Usage : python3 serveur/bancs/banc_tor_carnets.py"""
import hashlib, http.server, json, os, shutil, socket, subprocess, sys, tempfile, threading, time
os.environ["TZ"] = "Europe/Paris"; time.tzset()
ICI = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); SCRIPT = os.path.join(ICI, "TOR_CARNETS.sh")
assert os.geteuid() == 0, "ce banc écrit dans /var/lib : machine d'essai, en root"
res = []
def ok(n, c, d=""): res.append(bool(c)); print(("VERT " if c else "ROUGE") + "  " + n + ("  · " + str(d)[:500] if d != "" and not c else ""), flush=True)
POSEUR, TOR, HS, LIB = "/var/lib/aede-poseur", "/var/lib/aede-tor", "/var/lib/tor/godgift_phare", "/usr/local/lib/aede-tor"
UNITE = "/etc/systemd/system/aede-tor-essai.service"; assert not os.path.exists(UNITE), "une vraie unité aede-tor-essai existe ici : ce banc ne tourne que sur une machine d'essai"
ONION = "abcdefgh" + "2" * 48 + ".onion"; REP = "ab" * 16; CLE = b"== ed25519v1-secret: type0 ==\x00\x00\x00" + bytes(range(64))
T = tempfile.mkdtemp(prefix="bcarnets_"); RECUS = []; ENTETES = []; MODE = {"site": "bon"}
class Site(http.server.BaseHTTPRequestHandler):  # la boîte du site, mêmes règles que gestes.js ; peut aussi se taire ou demander d'attendre
    def log_message(s, *a): pass
    def do_POST(s):
        ENTETES.append(s.path + " " + json.dumps(dict(s.headers)))
        if MODE["site"] == "muet": time.sleep(200); return
        if MODE["site"] == "attendre": s.send_response(503); s.send_header("Retry-After", "3600"); s.send_header("Content-Length", "0"); s.end_headers(); return
        x = json.loads(s.rfile.read(int(s.headers["Content-Length"]))); bon = s.path.endswith("?rapport") and x.get("h") == REP and 0 < len(x.get("r", "")) <= 3500
        if bon: RECUS.append(x)
        s.send_response(200 if bon else 403); s.send_header("Content-Length", "2"); s.end_headers(); s.wfile.write(b"{}")
srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Site); srv.daemon_threads = True; threading.Thread(target=srv.serve_forever, daemon=True).start(); SITE = "http://127.0.0.1:%d/api/gestes" % srv.server_address[1]
STUB = os.path.join(T, "bin"); os.makedirs(STUB)
open(os.path.join(STUB, "systemctl"), "w").write('#!/bin/bash\necho "$*" >> %s/ctl.log\ncase "$*" in\n "is-active --quiet tor@default") [ -e %s/tor_marche ];;\n "is-active --quiet aede-tor-essai.timer") [ -e %s/essai_marche ];;\n *) echo "ORDRE INATTENDU $*" >> %s/ctl.log; exit 0;;\nesac\n' % (T, T, T, T)); os.chmod(os.path.join(STUB, "systemctl"), 0o755)
def poser(nom="citadelle-2", carnet=None, onion=ONION, tor=True, essai=True, face=True, fin=24):  # fin : l'observation finit dans « fin » heures (négatif : finie) ; None : unité absente
    for d in (POSEUR, TOR, "/var/lib/tor", LIB): shutil.rmtree(d, ignore_errors=True)
    os.makedirs(POSEUR); os.makedirs(TOR); os.makedirs(HS); os.makedirs(LIB); open(POSEUR + "/nom", "w").write(nom + "\n"); open(LIB + "/essai.sh", "w").write("#!/bin/bash\n")
    if face: json.dump({"vus": {"00" * 16 + "ff": 5, REP + "cd": 9}}, open(POSEUR + "/face.json", "w"))
    if onion == "tube": os.mkfifo(HS + "/hostname")
    elif onion is not None: open(HS + "/hostname", "w").write(onion + "\n")
    open(HS + "/hs_ed25519_secret_key", "wb").write(CLE)
    os.makedirs(os.path.dirname(UNITE), exist_ok=True); os.path.exists(UNITE) and os.remove(UNITE)
    if fin is not None: open(UNITE, "w").write("[Unit]\nDescription=Lire ce phare par Tor\n[Service]\nType=oneshot\nExecStart=%s/essai.sh %s 1a2b3c4d·5e6f7a8b %s\n" % (LIB, ONION, fin if isinstance(fin, str) else int(time.time() + fin * 3600)))
    if carnet == "tube": os.mkfifo(TOR + "/essais.csv")
    elif carnet is not None: open(TOR + "/essais.csv", "w").write(carnet)
    for f, v in (("tor_marche", tor), ("essai_marche", essai)):
        p = os.path.join(T, f); (open(p, "w").close() if v else (os.path.exists(p) and os.remove(p)))
    open(os.path.join(T, "ctl.log"), "w").close(); RECUS.clear(); ENTETES.clear(); MODE["site"] = "bon"
def empreintes():
    h = {}
    for r in (POSEUR, TOR, "/var/lib/tor", "/etc", LIB):
        for d, ds, fs in os.walk(r):
            for f in fs + ds:
                p = os.path.join(d, f); st = os.lstat(p); h[p] = (hashlib.sha256(open(p, "rb").read()).hexdigest() if os.path.isfile(p) and not os.path.islink(p) else "", st.st_mtime_ns, oct(st.st_mode))
    return h
def lancer(env=None, cmd=None, entree=None):
    avant = empreintes(); tmp_avant = set(os.listdir("/tmp")); a = time.time()
    r = subprocess.run(cmd or ["/bin/bash", SCRIPT], capture_output=True, text=True, timeout=200, stdin=entree or subprocess.DEVNULL, env={"PATH": STUB + ":/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin", "HOME": "/root", "LANG": "C.UTF-8", "SITE_ESSAI": SITE, **(env or {})})
    r.duree = time.time() - a
    return r, avant == empreintes(), {x for x in set(os.listdir("/tmp")) - tmp_avant if x.startswith("carnets.")}, open(os.path.join(T, "ctl.log")).read()
quand = lambda h: time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(time.time() - h * 3600))
def carnet(etats, fin=0.5, ms=lambda i: 4000 + 137 * i):  # un essai par heure, le dernier il y a « fin » heures
    n = len(etats); return "".join("%s;%s;%d\n" % (quand(fin + n - 1 - i), e, ms(i)) for i, e in enumerate(etats))
V, R = "VERT", "ROUGE"
E40 = [R if i in (7, 30) else V for i in range(40)]; BON = carnet(E40)
try:
    # 1. cas normal : 40 essais, 2 rouges, le dernier vert il y a une demi-heure, l'essai tourne encore
    poser(carnet=BON); r, pareil, reste, ctl = lancer(); s = r.stdout
    ok("1 normal : fin verte, code 0", r.returncode == 0 and "== FIN VERTE" in s, s + r.stderr)
    ok("1a Tor, adresse (8 caractères), carnet compté : 40 essais vers lui-même, 38 verts, 2 rouges", "VERT 1 Tor tourne" in s and "VERT 2 adresse abcdefgh….onion présente" in s and "VERT 3 40 essais vers lui-même par Tor" in s and "38 verts, 2 rouges" in s, s)
    ok("1b les heures des essais rouges et le dernier essai sont donnés", "rouges : %s, %s" % (quand(0.5 + 32)[5:16], quand(0.5 + 9)[5:16]) in s and "dernier essai : VERT, il y a 30 min" in s, s)
    ok("1c durée au milieu et au plus", "durée d'un essai vert :" in s and "9.3 s au plus" in s, s)
    ok("1d l'essai par heure tourne encore, jusqu'à sa date de fin : c'est dit", "4 l'essai par heure tourne encore, jusqu'au " + time.strftime("%d/%m à %H:%M", time.localtime(time.time() + 24 * 3600))[:8] in s, s)
    ok("1e RIEN n'a changé sur le serveur (contenu, date, droits de chaque fichier et dossier, /etc compris)", pareil)
    ok("1f aucun dossier du script laissé dans /tmp", not reste, reste)
    ok("1g systemctl : deux questions, aucun ordre", ctl.splitlines() == ["is-active --quiet tor@default", "is-active --quiet aede-tor-essai.timer"], ctl)
    ok("1h le compte rendu arrive au site, au bon repère, au nom du serveur", len(RECUS) == 1 and RECUS[0]["s"] == "citadelle-2" and RECUS[0]["h"] == REP and "== FIN VERTE" in RECUS[0]["r"], RECUS)
    tout = s + r.stderr + json.dumps(RECUS) + " ".join(ENTETES)
    ok("1i l'adresse .onion entière et la clé ne sortent nulle part (sortie, compte rendu, en-têtes de l'envoi)", ONION not in tout and ONION[:20] not in tout and "ed25519v1-secret" not in tout and len(ENTETES) == 1, tout)
    # 2. le seuil : 9 essais verts sur 10, et le dernier vert
    poser(nom="aede-ia", carnet=carnet([V if i % 2 else R for i in range(10)])); r, pareil, reste, ctl = lancer(); s = r.stdout
    ok("2 la moitié des essais rouges : fin rouge, code 1, rien changé", r.returncode == 1 and "ROUGE 3 10 essais" in s and "5 verts, 5 rouges" in s and "== FIN ROUGE" in s and pareil and RECUS and RECUS[0]["s"] == "aede-ia", s)
    poser(carnet=carnet([R] + [V] * 9)); r, pareil, reste, ctl = lancer(); ok("2a 9 verts sur 10, le dernier vert : vert", r.returncode == 0 and "VERT 3 10 essais" in r.stdout, r.stdout)
    poser(carnet=carnet([R, R] + [V] * 8)); r, pareil, reste, ctl = lancer(); ok("2b 8 verts sur 10 : rouge", r.returncode == 1 and "ROUGE 3 10 essais" in r.stdout, r.stdout)
    poser(carnet=carnet([V] * 40 + [R] * 4)); r, pareil, reste, ctl = lancer(); s = r.stdout
    ok("2c 40 verts puis les 4 derniers rouges : une panne en cours n'est jamais verte", r.returncode == 1 and "ROUGE 3 44 essais" in s and "dernier essai : ROUGE" in s and "== FIN ROUGE" in s, s)
    # 3. Tor arrêté ; l'observation
    poser(nom="citadelle-chatgpt", carnet=BON, tor=False); r, pareil, reste, ctl = lancer(); s = r.stdout
    ok("3 Tor arrêté : dit, fin rouge, aucun ordre pour le relancer", r.returncode == 1 and "ROUGE 1 Tor ne tourne pas" in s and "ORDRE INATTENDU" not in ctl and pareil, s + ctl)
    ok("3-1 chez ChatGPT, le carnet mesure le phare de Gemini : c'est dit", "40 essais vers le phare de Gemini par Tor" in s, s)
    poser(nom="citadelle-gemini", carnet=BON); r, pareil, reste, ctl = lancer(); ok("3-2 chez Gemini, il mesure le phare de ChatGPT", r.returncode == 0 and "40 essais vers le phare de ChatGPT par Tor" in r.stdout, r.stdout)
    poser(carnet=carnet([V] * 20, fin=5)); r, pareil, reste, ctl = lancer(); s = r.stdout
    ok("3a l'essai est censé tourner mais le dernier date de 5 h : rouge", r.returncode == 1 and "ROUGE 4 l'essai par heure est censé tourner, mais le dernier essai a plus de 2 h" in s, s)
    poser(carnet=carnet([V] * 45, fin=3.4), essai=False, fin=-3); r, pareil, reste, ctl = lancer(); s = r.stdout
    ok("3b essai arrêté après la date de fin, 45 essais jusqu'au bout : « les 48 h sont finies », fin verte", r.returncode == 0 and "4 l'essai par heure s'est arrêté seul : les 48 h sont finies depuis le " in s and "(45 essais)" in s and "== FIN VERTE" in s and pareil, s)
    poser(carnet=carnet([V] * 5, fin=3), essai=False, fin=20); r, pareil, reste, ctl = lancer(); s = r.stdout
    ok("3c essai arrêté avant sa date de fin : pas de « 48 h finies », rouge", r.returncode == 1 and "ROUGE 4 l'essai par heure est arrêté avant la fin des 48 h (5 essais, fin prévue le " in s and "finies" not in s, s)
    poser(carnet=carnet([V] * 30, fin=12), essai=False, fin=-3); r, pareil, reste, ctl = lancer(); s = r.stdout
    ok("3d date de fin passée, mais les essais se sont tus 9 h avant : rouge", r.returncode == 1 and "ROUGE 4 les 48 h sont finies depuis le " in s and "arrêtés plus de 2 h avant" in s, s)
    poser(carnet=BON, essai=False, fin=None); r, pareil, reste, ctl = lancer(); s = r.stdout
    ok("3e essai arrêté et unité absente (jamais posée) : aucune « fin des 48 h » affirmée, rouge", r.returncode == 1 and "ROUGE 4 l'essai par heure est arrêté et sa date de fin est illisible" in s and "finies" not in s, s)
    poser(carnet=BON, essai=False, fin="$(touch${IFS}/tmp/pirate2)"); r, pareil, reste, ctl = lancer(); s = r.stdout
    ok("3f date de fin faussée dans l'unité : refusée, rien exécuté ni recopié", r.returncode == 1 and "date de fin est illisible" in s and "pirate2" not in s and not os.path.exists("/tmp/pirate2") and ONION not in s, s)
    # 4. pas d'adresse
    poser(nom="citadelle-gemini", carnet=BON, onion=None); r, pareil, reste, ctl = lancer(); s = r.stdout
    ok("4 pas d'adresse .onion : dit, fin rouge", r.returncode == 1 and "ROUGE 2 pas d'adresse .onion" in s and pareil, s)
    poser(carnet=BON, onion="pas une adresse; rm -rf / $(id)"); r, pareil, reste, ctl = lancer(); s = r.stdout
    ok("4a adresse faussée : refusée, jamais recopiée", r.returncode == 1 and "ROUGE 2 pas d'adresse .onion" in s and "rm -rf" not in s and pareil, s)
    poser(carnet=BON, onion="tube"); r, pareil, reste, ctl = lancer()
    ok("4b adresse remplacée par un tube : le script ne reste pas bloqué", r.returncode == 1 and "ROUGE 2 pas d'adresse .onion" in r.stdout and r.duree < 20, (r.duree, r.stdout))
    # 5. pas de carnet, carnet vide, carnet hostile
    poser(carnet=None); r, pareil, reste, ctl = lancer(); ok("5 pas de carnet : dit, fin rouge", r.returncode == 1 and "ROUGE 3 pas de carnet" in r.stdout and pareil, r.stdout)
    poser(carnet=""); r, pareil, reste, ctl = lancer(); ok("5a carnet vide : dit, fin rouge", r.returncode == 1 and "ROUGE 3 carnet vide ou illisible" in r.stdout and pareil, r.stdout)
    sale = "2026-12-31 05:00:00;VERT;12;$(touch /tmp/pirate)\n`id`;VERT;1\n" + "x" * 5000 + "\n== FIN VERTE 00:00:00\nROUGE 9 faux\n" + BON
    poser(carnet=sale); r, pareil, reste, ctl = lancer(); s = r.stdout
    ok("5b lignes étrangères du carnet : ignorées, jamais recopiées ni exécutées", r.returncode == 0 and "VERT 3 40 essais" in s and "pirate" not in s and "ROUGE 9 faux" not in s and s.count("== FIN") == 1 and not os.path.exists("/tmp/pirate") and pareil, s)
    poser(carnet=carnet([V] * 9000, ms=lambda i: 1000 + i % 500)); r, pareil, reste, ctl = lancer(); s = r.stdout
    ok("5c carnet très long : la FIN du fichier, 400 lignes, compte rendu sous 3 500 caractères", r.returncode == 0 and "VERT 3 400 essais" in s and "dernier essai : VERT, il y a 30 min" in s and RECUS and len(RECUS[0]["r"]) <= 3500, s[:400])
    poser(carnet="tube"); r, pareil, reste, ctl = lancer(); ok("5d carnet remplacé par un tube : refusé, pas de blocage", r.returncode == 1 and "ROUGE 3 pas de carnet" in r.stdout and r.duree < 20, (r.duree, r.stdout))
    # 6. serveur inattendu, pas root
    poser(nom="ailleurs", carnet=BON); r, pareil, reste, ctl = lancer()
    ok("6 serveur inattendu : rien lu, rien envoyé", r.returncode == 1 and r.stdout.strip() == "ROUGE 0 serveur inattendu : rien lu" and not RECUS and ctl == "" and pareil, r.stdout)
    poser(carnet=BON); r, pareil, reste, ctl = lancer(cmd=["setpriv", "--reuid", "65534", "--regid", "65534", "--clear-groups", "/bin/bash", "-s"], entree=open(SCRIPT))
    ok("6a sans root : refus, rien lu", r.returncode == 1 and "ROUGE 0 il faut root" in r.stdout and not RECUS and pareil, r.stdout + r.stderr)
    # 7. repère du geste illisible : le compte rendu reste dans la sortie, rien ne part
    poser(carnet=BON, face=False); r, pareil, reste, ctl = lancer(); s = r.stdout
    ok("7 repère illisible : rien ne part au site, c'est dit, le compte rendu reste dans la sortie", r.returncode == 0 and not RECUS and not ENTETES and "compte rendu non parti vers le site" in s and "== FIN VERTE" in s and pareil, s)
    # 8. le site : injoignable, muet, ou qui demande d'attendre une heure : le script finit toujours, dans un temps borné
    poser(carnet=BON); r, pareil, reste, ctl = lancer(env={"SITE_ESSAI": "http://127.0.0.1:9/api/gestes"}); s = r.stdout
    ok("8 site injoignable : dit, le script finit, rien changé", r.returncode == 0 and "compte rendu non parti vers le site" in s and pareil and not reste, s)
    poser(carnet=BON); MODE["site"] = "attendre"; r, pareil, reste, ctl = lancer(); s = r.stdout
    ok("8a le site demande d'attendre une heure : le script ne l'écoute pas, fini en moins de 110 s", r.returncode == 0 and "compte rendu non parti vers le site" in s and r.duree < 110 and not reste, (r.duree, s[-200:]))
    poser(carnet=BON); MODE["site"] = "muet"; r, pareil, reste, ctl = lancer(); s = r.stdout
    ok("8b le site accepte puis se tait : fini en moins de 110 s, rien laissé", r.returncode == 0 and "compte rendu non parti vers le site" in s and r.duree < 110 and not reste and pareil, (r.duree, s[-200:]))
    ok("9 le script reste en lecture seule dans le dépôt (droits 644)", oct(os.stat(SCRIPT).st_mode & 0o777) == "0o644", oct(os.stat(SCRIPT).st_mode))
finally:
    for d in (POSEUR, TOR, "/var/lib/tor", LIB, T): shutil.rmtree(d, ignore_errors=True)
    os.path.exists(UNITE) and os.remove(UNITE)
print("BANC_TOR_CARNETS : %d VERT, %d ROUGE" % (sum(res), len(res) - sum(res))); sys.exit(0 if all(res) else 1)
