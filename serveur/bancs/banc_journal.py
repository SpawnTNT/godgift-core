"""Banc du journal des empreintes : un vrai phare, de vrais messages signés, relever.py puis journal.py, mot pour mot. Rien ne sort de l'ordinateur.
Usage : banc_journal.py <dossier du programme>"""
import contextlib, hashlib, importlib.util, json, os, re, shutil, subprocess, sys, tempfile, threading, time
D, ICI = os.path.abspath(sys.argv[1]), os.path.dirname(os.path.abspath(__file__)); R = os.path.join(ICI, "..", "..", "reseau"); T = tempfile.mkdtemp(prefix="bjo_"); P0 = 18760; res = []; URL = f"http://127.0.0.1:{P0}"
os.environ.update(GODGIFT_ESSAI_LOCAL="1", GODGIFT_HORS_LIGNE="1", GODGIFT_OUVRIR="0", GODGIFT_SANS_CONSOLE="1", PYTHONUTF8="1")
def ok(n, c, d=""): res.append(bool(c)); print(("VERT  " if c else "ROUGE ") + n + ("" if c else "  · " + str(d)[:600]), flush=True)
def env(n): os.environ.update(GODGIFT_HOME=f"{T}/{n}/citadelle", GODGIFT_TEMOINS=f"{T}/{n}/temoins", HOME=f"{T}/{n}")
def charge(n, **k):
    os.makedirs(f"{T}/{n}", exist_ok=True); env(n)
    subprocess.run([sys.executable, D + "/godgift.py", "install", "--test", "--oui"], input="NON\n", text=True, capture_output=True, env=dict(os.environ))
    s = importlib.util.spec_from_file_location("g_" + n, D + "/godgift.py"); m = importlib.util.module_from_spec(s); s.loader.exec_module(m)
    with m.modifier("config.json") as c: c.update(**k)
    m.cid = m.identity()["citadelle"]; return m
PH = charge("phare", public=True, phare=True, annoncer=False, phares=[])
S = PH.Serveur(("127.0.0.1", P0), PH.Handler); S.handle_error = lambda *a: None; threading.Thread(target=S.serve_forever, daemon=True).start()
SECRET = "Texte que le journal ne doit jamais garder"
def ecrit(g, n, sujet): env(n); g.vider_carte(); q = g.deposer("proposition", {"role": "batisseuse", "sujet": sujet, "texte": SECRET}); env("phare"); return q
O = T + "/d"; os.makedirs(O); RJ, J, E = O + "/reseau.json", O + "/journal.jsonl", O + "/reseau.json.empreintes"
def relever():
    env("phare"); [t.clear() for t in (PH._relais_get_ip, getattr(PH, "_lecture_get_ip", {}))]; a = time.time()
    r = subprocess.run([sys.executable, os.path.join(R, "relever.py"), URL, RJ], capture_output=True, text=True, timeout=120); return r.returncode, time.time() - a, r.stderr[-300:]
def journal(): r = subprocess.run([sys.executable, os.path.join(R, "journal.py"), RJ, J], capture_output=True, text=True, timeout=60); return r.returncode, r.stdout + r.stderr
lignes = lambda: open(J, encoding="utf-8").read().splitlines() if os.path.exists(J) else []
A, B = charge("a", annoncer=True, phares=[URL]), charge("b", annoncer=True, phares=[URL]); ecrit(A, "a", "Première idée"); ecrit(A, "a", "Deuxième idée"); ecrit(B, "b", "Une réponse")
c, duree, err = relever(); e = json.load(open(E)) if os.path.exists(E) else None; rj = json.load(open(RJ)) if os.path.exists(RJ) else {}
ok("1 le relevé écrit, à côté de lui, les empreintes des 3 messages du phare", c == 0 and isinstance(e, list) and len(e) == 3 and all(len(x) == 3 and x[1] == "proposition" for x in e), (c, duree, err, e))
ok("1a le relevé public lui-même ne grossit pas : pas de liste d'empreintes dedans", "empreintes" not in rj and len(rj.get("fil", [])) == 3, list(rj))
c, s = journal(); L = lignes(); brut = open(J, encoding="utf-8").read() if L else ""
ok("2 le journal garde 3 lignes : date, genre, empreinte", c == 0 and len(L) == 3 and all(re.fullmatch(r'\["\d{4}-\d\d-\d\dT[\d:.]+Z","proposition","[0-9a-f]{16,64}"\]', l) for l in L), (c, s, L))
ok("2a ni texte, ni auteur, ni sujet dans le journal", SECRET not in brut and "idée" not in brut and all(x not in brut for x in (A.cid, B.cid, A.cid[:8], B.cid[:8])), brut[:300])
with contextlib.closing(PH._base_relais()) as db: vraies = {PH.empreinte_message(json.loads(x[0])) for x in db.execute("SELECT json FROM m")}
ok("2b chaque empreinte est bien celle d'un message signé du phare", {json.loads(l)[2] for l in L} <= {v[:64] for v in vraies} and len(vraies) == 3, (L, vraies))
h1 = hashlib.sha256(brut.encode()).hexdigest(); relever(); c, s = journal()
ok("3 second passage sans rien de neuf : journal identique à l'octet près", c == 0 and "0 ajoutée" in s and hashlib.sha256(open(J, "rb").read()).hexdigest() == h1, s)
ecrit(B, "b", "Encore une idée"); relever(); c, s = journal(); L2 = lignes()
ok("4 un message de plus : une ligne ajoutée à la fin, les anciennes inchangées", c == 0 and len(L2) == 4 and L2[:3] == L and "1 ajoutée" in s, (s, L2))
env("phare")
with contextlib.closing(PH._base_relais()) as db: db.execute("DELETE FROM m"); db.commit()  # le phare efface (7 jours passés)
[os.remove(x) for x in [E.replace(".empreintes", ".lus")] if os.path.exists(x)]  # le relevé oublie lui aussi ce qui a sept jours (banc_releve.py)
relever(); c, s = journal(); ok("5 le phare a effacé ses messages : le journal garde ses 4 lignes", c == 0 and lignes() == L2 and json.load(open(E)) == [], (s, lignes()))
json.dump([["2026-12-31T04:00:00Z", "proposition", "ab" * 20], ["2026-12-31T04:00:01Z", "proposition", "cd" * 20, "en trop"], ["hier", "proposition", "ef" * 20], ["2026-12-31T04:00:02Z", "Un Texte Libre", "01" * 20],
           ["2026-12-31T04:00:03Z", "proposition", "pas une empreinte ; rm -rf /"], {"t": 1}, "x", None, ["2026-12-31T04:00:04Z", "proposition", "ab" * 20]], open(E, "w"))
c, s = journal(); L3 = lignes()
ok("6 lignes étrangères ou en double dans les empreintes : seule la ligne bien formée entre, une fois", c == 0 and len(L3) == 5 and L3[:4] == L2 and L3[4] == '["2026-12-31T04:00:00Z","proposition","' + "ab" * 20 + '"]', (s, L3))
bon = open(J, "rb").read(); open(J, "ab").write(b'{"abime": 1}\n'); mauvais = open(J, "rb").read(); json.dump([["2026-12-31T05:00:00Z", "proposition", "99" * 20]], open(E, "w")); c, s = journal()
ok("7 journal abîmé : arrêt, rien n'est récrit", c != 0 and "illisible" in s and open(J, "rb").read() == mauvais and not os.path.exists(J + ".neuf"), (c, s))
open(J, "wb").write(bon); os.remove(E); c, s = journal(); ok("8 pas d'empreintes à lire : arrêt, journal inchangé", c != 0 and open(J, "rb").read() == bon, (c, s))
open(E, "w").write("{pas du json"); c, s = journal(); ok("8a empreintes illisibles : pareil", c != 0 and open(J, "rb").read() == bon, (c, s))
W = open(os.path.join(ICI, "..", "..", ".github", "workflows", "reseau_releve.yml"), encoding="utf-8").read()
ok("9 le relevé reprend le journal distant en entier ou s'arrête ; il l'ajoute à chaque tour ; une panne du journal n'arrête pas le relevé",
   'if git cat-file -e FETCH_HEAD:journal.jsonl 2>/dev/null; then git show FETCH_HEAD:journal.jsonl > journal.jsonl && [ -s journal.jsonl ] || exit 1; fi' in W
   and 'python3 ../reseau/journal.py reseau.json journal.jsonl || echo "journal en panne, le relevé continue"' in W and "[ ! -f journal.jsonl ] || git add journal.jsonl" in W and "reseau/journal.py" in W.split("paths:")[1].split("\n")[0])
S.shutdown(); S.server_close(); shutil.rmtree(T, ignore_errors=True)
print("BANC_JOURNAL :", sum(res), "VERT,", len(res) - sum(res), "ROUGE"); sys.stdout.flush(); os._exit(0 if all(res) else 1)
