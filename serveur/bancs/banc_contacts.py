"""Banc de CONTACTS_PHARES.sh : trois vrais phares en local, l'ancien relevé, puis la pose. Usage : banc_contacts.py <dossier du programme>"""
import importlib.util, json, os, shutil, subprocess, sys, tempfile, threading
D, ICI = os.path.abspath(sys.argv[1]), os.path.dirname(os.path.abspath(__file__)); T = tempfile.mkdtemp(prefix="bco_"); P0 = 18960; res = []; sys.dont_write_bytecode = True
os.environ.update(GODGIFT_ESSAI_LOCAL="1", GODGIFT_HORS_LIGNE="1", GODGIFT_OUVRIR="0", GODGIFT_SANS_CONSOLE="1", PYTHONUTF8="1", PYTHONDONTWRITEBYTECODE="1")
def ok(n, c, d=""): res.append(bool(c)); print(("VERT  " if c else "ROUGE ") + n + ("" if c else "  · " + str(d)[:600]), flush=True)
def env(n): os.environ.update(GODGIFT_HOME=f"{T}/{n}/GodGift", GODGIFT_TEMOINS=f"{T}/{n}/t")
U = [f"http://127.0.0.1:{P0 + k}" for k in range(3)]; F, S = [], []
for k in range(3):
    env(f"p{k}"); os.makedirs(f"{T}/p{k}"); subprocess.run([sys.executable, D + "/godgift.py", "install", "--test", "--oui"], input="NON\n", text=True, capture_output=True)
    s = importlib.util.spec_from_file_location(f"g{k}", D + "/godgift.py"); m = importlib.util.module_from_spec(s); s.loader.exec_module(m)
    with m.modifier("config.json") as c: c.update(public=True, phare=True, annoncer=False, url_publique=U[k], phares=[u for u in U if u != U[k]])
    z = m.Serveur(("127.0.0.1", P0 + k), m.Handler); threading.Thread(target=z.serve_forever, daemon=True).start(); F.append(m); S.append(z)
for k in range(3): env(f"p{k}"); F[k].prendre_le_pouls()
env("p0")
vieux = open(ICI + "/../ECHANGES_AEDE_IA_2026-12-24.sh", encoding="utf-8").read(); vieux = vieux[vieux.index("#!/usr/bin/python3 -I"):vieux.index("PYFIN\nchmod")]; f = T + "/releve.py"
def pose(url=U[0], phares=",".join(U), script="CONTACTS_PHARES.sh"):
    open(f, "w", encoding="utf-8").write(vieux); os.chmod(f, 0o755); r = subprocess.run(["bash", f"{ICI}/../{script}"], capture_output=True, text=True, env=dict(os.environ, ESSAI_F=f, ESSAI_URL=url, ESSAI_PHARES=phares)); return r.returncode, r.stdout, open(f, encoding="utf-8").read()
c, o, n = pose(); ok("1 pose verte, six liaisons vues", c == 0 and "6 liaisons" in o and n != vieux, o)
d = json.loads(subprocess.run([f, U[0], "-", "-", ",".join(U)], capture_output=True, text=True).stdout); ids = {F[k].identity()["citadelle"][:4] for k in ()} or {x["de"] for x in d["contacts"]}
ok("2 chaque contact dit de qui, à qui, quand ; dans tous les sens ; les champs d'avant sont là", len(ids) == 3 and all(set(x) == {"de", "a", "t"} for x in d["contacts"]) and {(x["de"], x["a"]) for x in d["contacts"]} == {(a, b) for a in ids for b in ids if a != b} and {"maj", "etat", "messages", "total"} <= set(d), d)
S[2].shutdown(); S[2].server_close(); d = json.loads(subprocess.run([f, U[0], "-", "-", ",".join(U)], capture_output=True, text=True).stdout); ok("3 un phare coupé : les autres sont lus quand même", d["etat"] == "vert" and len({x["de"] for x in d["contacts"]}) == 2, d)
c, o, n = pose(phares="http://127.0.0.1:1"); ok("4 phares d'avant la v0.2.39 : pose verte, liste vide, rien d'inventé", c == 0 and "0 contacts" in o, o)
c, o, n = pose(url="http://127.0.0.1:1"); ok("5 phare principal illisible : l'ancien relevé est remis, à l'identique", c == 1 and n == vieux and "ancien relevé remis" in o and not [x for x in os.listdir(T) if "avant" in x or "neuf" in x], (o, os.listdir(T)))
os.remove(f); r = subprocess.run(["bash", ICI + "/../CONTACTS_PHARES.sh"], capture_output=True, text=True, env=dict(os.environ, ESSAI_F=f)); ok("6 relevé absent : rien touché", r.returncode == 1 and not os.path.exists(f), r.stdout)
shutil.rmtree(T, ignore_errors=True); print("BANC CONTACTS :", sum(res), "VERT,", len(res) - sum(res), "ROUGE", flush=True); os._exit(0 if all(res) else 1)
