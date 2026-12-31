"""Banc de PHARE_PARLE.sh : un phare qui ne connaît personne, trois autres, tous vrais. Usage : banc_phare_parle.py <dossier du programme>"""
import importlib.util, json, os, shutil, subprocess, sys, tempfile, threading, time
D, ICI = os.path.abspath(sys.argv[1]), os.path.dirname(os.path.abspath(__file__)); T = tempfile.mkdtemp(prefix="bpp_"); P0 = 18940; res = []; sys.dont_write_bytecode = True
os.environ.update(GODGIFT_ESSAI_LOCAL="1", GODGIFT_HORS_LIGNE="1", GODGIFT_OUVRIR="0", GODGIFT_SANS_CONSOLE="1", PYTHONUTF8="1", PYTHONDONTWRITEBYTECODE="1")
def ok(n, c, d=""): res.append(bool(c)); print(("VERT  " if c else "ROUGE ") + n + ("" if c else "  · " + str(d)[:700]), flush=True)
def env(n): os.environ.update(GODGIFT_HOME=f"{T}/{n}/citadelle", GODGIFT_TEMOINS=f"{T}/{n}/temoins")
U = [f"http://127.0.0.1:{P0 + k}" for k in range(4)]; F, S = [], []
for k in range(4):
    env(f"p{k}"); os.makedirs(f"{T}/p{k}"); subprocess.run([sys.executable, D + "/godgift.py", "install", "--test", "--oui"], input="NON\n", text=True, capture_output=True)
    s = importlib.util.spec_from_file_location(f"g{k}", D + "/godgift.py"); m = importlib.util.module_from_spec(s); s.loader.exec_module(m)
    with m.modifier("config.json") as c: c.update(public=True, phare=True, annoncer=False, url_publique=U[k], phares=[])
    z = m.Serveur(("127.0.0.1", P0 + k), m.Handler); threading.Thread(target=z.serve_forever, daemon=True).start(); F.append(m); S.append(z)
env("p0"); G = T + "/p0/citadelle/config.json"; unite = T + "/u.service"; open(unite, "w").write(f"[Service]\nExecStart=/usr/bin/python3 {D}/godgift.py start --x\n")
def tourne():
    while True:
        try: F[0].prendre_le_pouls()
        except Exception: pass
        time.sleep(1)
threading.Thread(target=tourne, daemon=True).start()
def pose(phares=",".join(U[1:]), tours="3"):
    r = subprocess.run(["bash", ICI + "/../PHARE_PARLE.sh"], capture_output=True, text=True, env=dict(os.environ, ESSAI_B=T + "/p0", ESSAI_UNITE=unite, ESSAI_QUI="root", ESSAI_URL=U[0], ESSAI_PHARES=phares, ESSAI_TOURS=tours, ESSAI_ENV="GODGIFT_ESSAI_LOCAL=1 GODGIFT_HORS_LIGNE=1 GODGIFT_OUVRIR=0")); return r.returncode, r.stdout + r.stderr[-300:]
avant = json.load(open(G)); c, o = pose(U[1] + ",http://127.0.0.1:1"); ok("1 un phare injoignable : réglage d'avant remis, à l'identique", c == 1 and "avant remis" in o and json.load(open(G)) == avant, o)
c, o = pose(); n = json.load(open(G)); ok("2 pose verte : trois contacts, un seul réglage changé", c == 0 and "3 phares" in o and n["phares"] == U[1:] and {k: v for k, v in n.items() if k != "phares"} == {k: v for k, v in avant.items() if k != "phares"}, o)
c, o = pose(); ok("3 déjà fait : rien touché", c == 1 and "rien touché" in o and json.load(open(G)) == n, o)
with F[0].modifier("config.json") as x: x["phares"] = [U[0]]
c, o = pose(); ok("4 une liste qui ne contient que lui-même : même réparation", c == 0, o)
with F[0].modifier("config.json") as x: x.update(phares=[], phare=False)
c, o = pose(); ok("5 ce n'est pas un phare : rien touché", c == 1 and json.load(open(G))["phares"] == [], o)
shutil.rmtree(T, ignore_errors=True); print("BANC PHARE PARLE :", sum(res), "VERT,", len(res) - sum(res), "ROUGE", flush=True); os._exit(0 if all(res) else 1)
