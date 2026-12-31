"""Banc de l'accueil : un vrai phare, trois partenaires et des joueurs, vraies signatures, rien ne sort de l'ordinateur.
Usage : banc_accueil.py <dossier du programme> [dossier d'un programme d'avant la 0.2.38, pour le contrôle des versions mêlées]"""
import importlib.util, json, os, re, shutil, subprocess, sys, tempfile, threading, time
D, ICI = os.path.abspath(sys.argv[1]), os.path.dirname(os.path.abspath(__file__)); T = tempfile.mkdtemp(prefix="bac_"); P0 = 18990; res = []; URL = f"http://127.0.0.1:{P0}"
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
code = re.search(r"<<'PYACC'\n(.*?)\nPYACC\n", open(ICI + "/../ACCUEILLIR.sh", encoding="utf-8").read(), re.S)[1]; open(T + "/accueil.py", "w").write(code)
X = {}
for n in ("p0", "p1", "p2"):
    X[n] = charge(n, annoncer=True, phares=[URL]); shutil.copytree(D, f"{T}/{n}/GodGift_Core_v0.2.33"); os.makedirs(f"{T}/{n}/u"); os.makedirs(f"{T}/{n}/etat")
    open(f"{T}/{n}/u/godgift.service", "w").write(f"[Service]\nExecStart=/usr/bin/python3 {T}/{n}/GodGift_Core_v0.2.33/godgift.py start\n")
IDS = [X[n].cid for n in ("p0", "p1", "p2")]
GRAND = PH.QUOTA_JOUR["proposition"] >= 50; PJ, PJA, BV = (3, 4, 3) if GRAND else (2, 4, 1)  # v5 : les places suivent ce que le programme admet (50 envois par jour avec la v0.2.38, 6 avant)
def passe(n, tour=0, pause=0, pause_refus=None, **plus):  # tour=None : le délai du script lui-même (75 s)
    env("phare"); PH._relais_get_ip.clear(); PH._relais_ip.clear(); getattr(PH, "_lecture_get_ip", {}).clear()  # le banc enchaîne les passages : le budget de lecture par adresse est mesuré à part (contrôle 36)
    e = dict(os.environ, STATE_DIRECTORY=f"{T}/{n}/etat", ACCUEIL_UNITES_ESSAI=f"{T}/{n}/u", ACCUEIL_ESSAI=json.dumps({"partenaires": IDS, "pause": pause, **({} if tour is None else {"tour": tour}), **({} if pause_refus is None else {"pause_refus": pause_refus})}), **plus)
    r = subprocess.run([sys.executable, "-B", T + "/accueil.py", f"{T}/{n}", "godgift"], capture_output=True, text=True, env=e, timeout=120); env("phare"); return r.returncode, r.stdout + r.stderr
def ecrit(g, n, sujet="Bonjour", **k):
    env(n); g.vider_carte(); PH_env = g.deposer("proposition", {"role": "batisseuse", "sujet": sujet, "texte": "Bonjour à tous, ma citadelle rejoint la partie", **k}); env("phare"); return PH_env
def accueils():
    env("phare"); import contextlib
    with contextlib.closing(PH._base_relais()) as db: L = [json.loads(x[0]) for x in db.execute("SELECT json FROM m ORDER BY seq")]
    e = {PH.empreinte_message(m): m["de"]["citadelle"] for m in L}
    return [(m["de"]["citadelle"], e.get(m["corps"].get("reponse_a"))) for m in L if m["corps"].get("sujet") == "Bienvenue dans la partie"]
r = passe("p0"); ok("1 personne : aucun message", r[0] == 0 and "0 joueur" in r[1] and not accueils(), r)
J = charge("j1", annoncer=True, phares=[URL]); ecrit(J, "j1")
r = passe("p0", ACCUEIL_A_BLANC="1"); ok("2 à blanc : texte accepté par le réseau, rien d'envoyé", "True" in r[1] and not accueils(), r)
R = [passe(n, tour=3600) for n in ("p0", "p1", "p2")]; a = accueils(); ok("3 un joueur écrit : un seul des trois répond, tout de suite", len(a) == 1 and a[0][1] == J.cid, (a, R))
R = [passe(n) for n in ("p0", "p1", "p2")] + [passe(n) for n in ("p0", "p1", "p2")]; ok("4 passages suivants : jamais de deuxième accueil", len(accueils()) == 1, (accueils(), R))
ecrit(J, "j1", "Encore moi"); [passe(n) for n in ("p0", "p1", "p2")]; ok("5 le même joueur écrit encore : pas de deuxième accueil", len(accueils()) == 1, accueils())
env("j1"); J.relire_relais(force=True); ok("6 le joueur reçoit l'accueil et sa signature est valide chez lui", any(v["m"]["corps"].get("sujet") == "Bienvenue dans la partie" and v["m"]["de"]["citadelle"] in IDS for v in J._messages().values()))
K = charge("j2", annoncer=True, phares=[URL]); ecrit(K, "j2"); rangs = {n: (IDS.index(X[n].cid) - int(K.cid, 16)) % 3 for n in X}; muet = next(n for n in X if rangs[n] == 0); suiv = next(n for n in X if rangs[n] == 1)
passe(suiv, tour=3600); av = len(accueils()); passe(suiv, tour=0); ok("7 le serveur désigné est muet : le suivant attend son tour, puis répond", av == 1 and len(accueils()) == 2 and accueils()[-1] == (X[suiv].cid, K.cid), (av, accueils()))
ecrit(X["p1"], "p1", "Un mot entre nous"); [passe(n) for n in X]; ok("8 nos serveurs ne s'accueillent pas entre eux", len(accueils()) == 2, accueils())
env("p0"); json.dump({chr(97 + i) * 16: time.time() for i in range(PJ)}, open(f"{T}/p0/etat/etat.json", "w")); L = charge("j3", annoncer=True, phares=[URL]); ecrit(L, "j3")
r = passe("p0"); ok(f"9 plafond de {PJ} par jour respecté (programme à {PH.QUOTA_JOUR['proposition']} envois par jour)", "plafond" in r[1] and len(accueils()) == 2, r)
open(f"{T}/p1/etat/etat.json", "w").write("{abime"); r = passe("p1"); ok("10 mémoire abîmée : il s'arrête au lieu de répondre deux fois", r[0] != 0 and len(accueils()) == 2, r)
# ---- défauts trouvés par la relecture neuve du 27/12/2026
e2 = {n: (json.load(open(f"{T}/{n}/etat/etat.json")) if n != "p1" else {}) for n in X}; json.dump({}, open(f"{T}/p1/etat/etat.json", "w")); r = passe("p1", tour=3600); e = json.load(open(f"{T}/p1/etat/etat.json"))
ok("12 un serveur retient les joueurs accueillis par les autres, même quand leurs messages seront effacés", e.get(J.cid) is not None and e.get(K.cid) is not None, (r, e))
json.dump({}, open(f"{T}/p2/etat/etat.json", "w")); os.rename(f"{T}/p2/citadelle/cles", f"{T}/p2/citadelle/cles_"); r = passe("p2"); os.rename(f"{T}/p2/citadelle/cles_", f"{T}/p2/citadelle/cles"); e = json.load(open(f"{T}/p2/etat/etat.json"))
ok("13 clé illisible : le joueur n'est pas noté comme accueilli", not e.get(L.cid), (r, e))
ok("13a v5 : un refus, et seulement un refus, met le serveur en pause", ("refusé" in r[1]) == os.path.exists(f"{T}/p2/etat/refus.json"), r); os.path.exists(f"{T}/p2/etat/refus.json") and os.remove(f"{T}/p2/etat/refus.json")
# ---- bienvenue aux arrivées (version 2)
court = lambda c: c[:4] + '-' + c[4:8]
def saluts():
    env("phare"); import contextlib
    with contextlib.closing(PH._base_relais()) as db: L = [json.loads(x[0]) for x in db.execute("SELECT json FROM m ORDER BY seq")]
    return [(m["de"]["citadelle"], m["corps"]["texte"]) for m in L if m["corps"].get("sujet") == "Bienvenue sur le réseau GodGift"]
def vide():
    for n in X: json.dump({}, open(f"{T}/{n}/etat/etat.json", "w")); [os.remove(f"{T}/{n}/etat/{f}") for f in ("arrivees.json", "refus.json") if os.path.exists(f"{T}/{n}/etat/{f}")]
def arrive(g, n):
    getattr(PH, "_presence_ip", {}).clear()  # le banc fait arriver des dizaines de citadelles depuis la même adresse
    env(n); g.vider_carte(); q = g.se_presenter(force=True) if "force" in g.se_presenter.__code__.co_varnames else g.se_presenter(); env("phare"); return q
base = len(saluts()); vide(); N1 = charge("n1", annoncer=True, phares=[URL]); q = arrive(N1, "n1"); env("phare"); vue = [p["carte"]["citadelle"] for p in PH.presences()]
ok("14 l'arrivante est bien dans les présences du phare", N1.cid in vue, (q, vue))
r = passe("p0", ACCUEIL_A_BLANC="1"); ok("15 à blanc : texte de bienvenue accepté par le réseau, rien d'envoyé", "rien n'est envoyé : True" in r[1] and len(saluts()) == base, r)
R = [passe(n) for n in X] + [passe(n) for n in X]; b = [x for x in saluts() if court(N1.cid) in x[1]]; ok("16 une arrivante qui n'a rien écrit est saluée une seule fois, par un seul serveur", len(b) == 1 and b[0][0] in IDS, (saluts(), R))
ok("17 nos serveurs et nos machines ne sont jamais salués", not any(court(c) in x[1] for c in IDS for x in saluts()), saluts())
env("n1"); N1.relire_relais(force=True); ok("18 l'arrivante reçoit la bienvenue, signature valide chez elle", any(v["m"]["corps"].get("sujet") == "Bienvenue sur le réseau GodGift" for v in N1._messages().values()))
av = len(saluts()); M7 = [charge(f"m{k}", annoncer=True, phares=[URL]) for k in range(7)]; [arrive(g, f"m{k}") for k, g in enumerate(M7)]; r = passe("p1"); s1 = saluts()[av:]
ok("19 sept arrivées d'un coup : un message, les sept noms, dans la limite du réseau", len(s1) == 1 and sum(court(g.cid) in s1[0][1] for g in M7) == 7 and len(s1[0][1]) <= 600, (r, s1))
json.dump({chr(97 + i) * 16: time.time() - 5 - i for i in range(BV)}, open(f"{T}/p2/etat/arrivees.json", "w")); E1 = charge("e1", annoncer=True, phares=[URL]); arrive(E1, "e1"); av = len(saluts()); r = passe("p2"); ok(f"20 plafond de {BV} message(s) de bienvenue par jour", "plafond du jour atteint pour les bienvenues" in r[1] and len(saluts()) == av, r)
open(f"{T}/p0/etat/arrivees.json", "w").write("{abime"); av = len(saluts()); r = passe("p0"); ok("21 mémoire des arrivées abîmée : arrêt, rien d'envoyé", r[0] != 0 and len(saluts()) == av, r); os.remove(f"{T}/p0/etat/arrivees.json")
vide(); W = charge("w1", annoncer=True, phares=[URL]); arrive(W, "w1"); ecrit(W, "w1"); av = len(accueils()); R = [passe(n) for n in X] + [passe(n) for n in X]
ok("22 une arrivante qui a écrit reçoit sa réponse de niveau 2, pas en plus la bienvenue", len(accueils()) == av + 1 and not any(court(W.cid) in x[1] for x in saluts()), (saluts(), R))
vide(); Z = charge("z1", annoncer=True, phares=[URL]); arrive(Z, "z1")
for n in X:  # le dialogue des IA prend ses 4 places, puis la bienvenue part, puis un joueur écrit
    env("phare"); import contextlib
    with contextlib.closing(PH._base_relais()) as db: deja = sum(1 for x in db.execute("SELECT json FROM m") if json.loads(x[0])["de"]["citadelle"] == X[n].cid)
    for k in range(max(0, 4 - deja)): ecrit(X[n], n, f"Dialogue {k}")
[passe(n) for n in X]; V = charge("v1", annoncer=True, phares=[URL]); ecrit(V, "v1"); av = len(accueils()); R = [passe(n) for n in X] + [passe(n) for n in X]
ok("23 dialogue au maximum et bienvenue partie : le joueur qui écrit reçoit quand même sa réponse", len(accueils()) == av + 1 and accueils()[-1][1] == V.cid, (accueils(), R))
# ---- mode afflux (version 4) : phare vidé, dix joueurs d'un coup
env("phare"); import contextlib
with contextlib.closing(PH._base_relais()) as db: db.execute("DELETE FROM m"); db.commit()
for n in X: [os.remove(f"{T}/{n}/citadelle/{f}") for f in os.listdir(f"{T}/{n}/citadelle") if f.startswith("messages.db")]
vide(); F10 = [charge(f"f{k}", annoncer=True, phares=[URL]) for k in range(10)]; [ecrit(g, f"f{k}") for k, g in enumerate(F10)]
R = [passe(n) for n in X] + [passe(n) for n in X]; vus = [x[1] for x in accueils()]
ok("24 dix joueurs le même jour : tous servis, une seule fois chacun", sorted(vus) == sorted(g.cid for g in F10), (len(vus), R))
ok("25 quatre accueils au plus par serveur", max(sum(x[0] == c for x in accueils()) for c in IDS) <= 4 and "mode afflux" in R[0][1], (accueils(), R[0]))
A = f"{T}/p0/etat/afflux.json"; d = json.load(open(A)); passe("p0"); ok("26 l'afflux dure 24 h après le dernier pic", json.load(open(A))["debut"] == d["debut"] > 0, (d, open(A).read()))
env("phare")
with contextlib.closing(PH._base_relais()) as db: db.execute("DELETE FROM m"); db.commit()  # la foule est passée
[os.remove(f"{T}/p0/citadelle/{f}") for f in os.listdir(f"{T}/p0/citadelle") if f.startswith("messages.db")]
json.dump({"debut": 1, "haut": time.time() - 90000}, open(A, "w")); r = passe("p0"); ok("27 puis il s'arrête seul", json.load(open(A))["debut"] == 0 and "mode afflux" not in r[1], r)
open(A, "w").write("{abime"); r = passe("p0"); ok("28 fichier abîmé : régime normal, l'accueil continue", r[0] == 0 and "mode afflux" not in r[1], r)
# ---- version 5 (31/12/2026) : vite, et jamais deux fois
SH = open(ICI + "/../ACCUEILLIR.sh", encoding="utf-8").read(); import threading as _th
def propre():  # état net : réseau vidé, plus rien à saluer, toutes les places libres
    env("phare")
    with contextlib.closing(PH._base_relais()) as db: db.execute("DELETE FROM m"); db.commit()
    la = {p["carte"]["citadelle"]: 0 for p in PH.presences()}
    for n in X:
        [os.remove(f"{T}/{n}/citadelle/{f}") for f in os.listdir(f"{T}/{n}/citadelle") if f.startswith("messages.db")]
        json.dump({}, open(f"{T}/{n}/etat/etat.json", "w")); json.dump(la, open(f"{T}/{n}/etat/arrivees.json", "w"))
        [os.remove(f"{T}/{n}/etat/{f}") for f in ("afflux.json", "refus.json") if os.path.exists(f"{T}/{n}/etat/{f}")]
def rangs_de(c): rg = {n: (IDS.index(X[n].cid) - int(c, 16)) % 3 for n in X}; return next(n for n in X if rg[n] == 0), next(n for n in X if rg[n] == 1)
nomme = lambda g: [x for x in saluts() if court(g.cid) in x[1]]
ok("29 v5 : le suivant prend le relais à 75 s ; un passage toutes les 30 s, tenu à la seconde", 'ESSAI.get("tour", 75)' in code and "OnUnitInactiveSec=25\nRandomizedDelaySec=5\nAccuracySec=1s\n" in SH and "OnUnitInactiveSec=600" not in SH)
propre(); A5 = charge("a5", annoncer=True, phares=[URL]); arrive(A5, "a5"); r0, r1 = rangs_de(A5.cid); t1 = time.time(); r = passe(r0, tour=75); b = nomme(A5)
ok("30 une arrivée : le serveur désigné la salue à son premier passage", len(b) == 1 and b[0][0] == X[r0].cid and time.time() - t1 < 30, (r, saluts()))
propre(); B5 = charge("b5", annoncer=True, phares=[URL]); arrive(B5, "b5"); t1 = time.time(); r0, r1 = rangs_de(B5.cid); r = passe(r1, tour=9); tot = len(nomme(B5)); time.sleep(max(0, t1 + 9.5 - time.time())); r2 = passe(r1, tour=9); b = nomme(B5)
ok("31 le serveur désigné se tait : le suivant attend son délai, puis salue seul", tot == 0 and len(b) == 1 and b[0][0] == X[r1].cid, (tot, r, r2, saluts()))
propre(); C5 = charge("c5", annoncer=True, phares=[URL]); arrive(C5, "c5"); r0, r1 = rangs_de(C5.cid); out = {}
th = _th.Thread(target=lambda: out.update(r=passe(r1, pause=5))); th.start(); time.sleep(2.5); ra = passe(r0); th.join(); b = nomme(C5)
ok("32 deux serveurs passent au même moment : le second relit le réseau juste avant d'envoyer, et se tait", len(b) == 1 and b[0][0] == X[r0].cid and "un autre serveur vient de saluer" in out["r"][1], (out, ra, saluts()))
propre(); D5 = charge("d5", annoncer=True, phares=[URL]); ecrit(D5, "d5"); r0, r1 = rangs_de(D5.cid); out = {}
th = _th.Thread(target=lambda: out.update(r=passe(r1, pause=5))); th.start(); time.sleep(2.5); ra = passe(r0); th.join(); a = [x for x in accueils() if x[1] == D5.cid]
ok("33 pareil pour un joueur qui écrit : une seule réponse de niveau 2", len(a) == 1 and a[0][0] == X[r0].cid and "un autre serveur vient de répondre" in out["r"][1], (out, ra, accueils()))
propre(); json.dump({chr(97 + i) * 16: time.time() for i in range(PJ - 1)}, open(f"{T}/p0/etat/etat.json", "w")); E5 = charge("e5", annoncer=True, phares=[URL]); ecrit(E5, "e5"); r = passe("p0")
ok(f"34 une place de moins que le plafond ({PJ - 1} sur {PJ}) : il répond encore", [x for x in accueils() if x[1] == E5.cid] == [(X["p0"].cid, E5.cid)], (r, accueils()))
propre(); la = json.load(open(f"{T}/p1/etat/arrivees.json")); la.update({chr(97 + i) * 16: time.time() - 5 - i for i in range(BV - 1)}); json.dump(la, open(f"{T}/p1/etat/arrivees.json", "w")); F5 = charge("f5", annoncer=True, phares=[URL]); arrive(F5, "f5"); r = passe("p1")
ok(f"35 bienvenues : {BV - 1} déjà parties sur {BV}, la suivante part encore", len(nomme(F5)) == 1, (r, saluts()))
propre(); r = passe("p0"); n = sum(len(v) for v in PH._relais_get_ip.values()) + sum(len(v) for v in getattr(PH, "_lecture_get_ip", {}).values())
ok("36 un passage sans rien à faire : au plus 2 lectures par phare (messages, présences), soit 20 sur les 60 admises par 10 minutes à un passage toutes les 30 s", r[0] == 0 and 1 <= n <= 2, (n, r))
# ---- relecture neuve du 31/12/2026 (4 h 25) : ses défauts, rejoués ici
propre(); I5 = charge("i5", annoncer=True, phares=[URL]); arrive(I5, "i5"); r0, r1 = rangs_de(I5.cid); r = passe(r1, tour=None)
ok("37 sans réglage d'essai, le suivant attend bien ses 75 s : rien juste après l'arrivée", not nomme(I5) and "0 arrivée(s) à saluer" in r[1], (r, saluts()))
out = {}; th = _th.Thread(target=lambda: out.update(r=passe(r1, pause=5))); th.start(); time.sleep(2.5); PH._relais_get_ip[PH._cle_ip("127.0.0.1")] = [time.monotonic()] * 200; th.join(); PH._relais_get_ip.clear()
ok("38 la relecture d'avant l'envoi échoue (phare qui refuse de répondre) : rien ne part, c'est dit", not nomme(I5) and "réseau non relu avant la bienvenue" in out["r"][1], (out, saluts()))
r = passe(r1); ok("38a au passage suivant, réseau revenu : la bienvenue part", len(nomme(I5)) == 1, (r, saluts()))
propre(); G5 = charge("g5", annoncer=True, phares=[URL]); ecrit(G5, "g5"); H5 = charge("h5", annoncer=True, phares=[URL]); arrive(H5, "h5"); r0, r1 = rangs_de(G5.cid); R0 = f"{T}/{r0}"
os.rename(R0 + "/citadelle/cles", R0 + "/citadelle/cles_"); r = passe(r0, pause_refus=6); t1 = time.time()
ok("39 envoi refusé : le serveur se met en pause, et ne tente pas non plus la bienvenue dans ce passage", "refusé" in r[1] and "arrivée(s) à saluer" not in r[1] and os.path.exists(R0 + "/etat/refus.json") and not [x for x in accueils() if x[1] == G5.cid], r)
os.rename(R0 + "/citadelle/cles_", R0 + "/citadelle/cles"); r = passe(r0, pause_refus=6); n = sum(len(v) for v in PH._relais_ip.values()) + sum(len(v) for v in PH._relais_get_ip.values())
ok("39a pendant la pause : aucun envoi, aucune lecture, plus rien ne frappe au phare", "pause de 10 minutes après un envoi refusé" in r[1] and n == 0 and not [x for x in accueils() if x[1] == G5.cid], (n, r))
time.sleep(max(0, t1 + 6.3 - time.time())); r = passe(r0, pause_refus=6)
ok("39b la pause finie, il répond", [x for x in accueils() if x[1] == G5.cid] == [(X[r0].cid, G5.cid)], (r, accueils()))
os.environ["STATE_DIRECTORY"] = T + "/pur"; os.makedirs(T + "/pur"); _av = sys.argv; sys.argv = ["accueil.py", T, "godgift"]; _s = importlib.util.spec_from_file_location("acc_pur", T + "/accueil.py"); acc = importlib.util.module_from_spec(_s); _s.loader.exec_module(acc); sys.argv = _av; del os.environ["STATE_DIRECTORY"]
ok("40 places : 2, 4, 1 à 6 envois ; 3, 4, 3 à 50 envois seulement si aucun des deux autres n'a parlé sous une version d'avant la 0.2.38", acc.places(6, []) == (2, 4, 1) and acc.places(6, ["0.2.38"]) == (2, 4, 1) and acc.places(50, []) == (3, 4, 3) and acc.places(50, ["0.2.38", "0.2.39-candidat"]) == (3, 4, 3) and acc.places(50, ["0.2.38", "0.2.37"]) == (2, 4, 1) and acc.places(50, [None]) == (2, 4, 1) and acc.places(50, ["n'importe quoi"]) == (2, 4, 1))
if GRAND and len(sys.argv) > 2:  # versions mêlées : un des deux autres parle encore sous un programme à 6 envois
    propre(); env("p2"); _s = importlib.util.spec_from_file_location("g_vieux", os.path.abspath(sys.argv[2]) + "/godgift.py"); VX = importlib.util.module_from_spec(_s); _s.loader.exec_module(VX)
    VX.vider_carte(); q = VX.deposer("proposition", {"role": "batisseuse", "sujet": "Un mot sous l'ancienne version", "texte": "Bonjour à tous, ma citadelle rejoint la partie"}); env("phare")
    json.dump({chr(97 + i) * 16: time.time() for i in range(2)}, open(f"{T}/p0/etat/etat.json", "w")); K5 = charge("k5", annoncer=True, phares=[URL]); ecrit(K5, "k5"); r = passe("p0")
    ok(f"41 versions mêlées (un autre serveur parle encore sous la {VX.VERSION}) : les plafonds restent à 2 et 1, la troisième réponse ne part pas", any(y.get("ok") for y in q) and "plafond du jour atteint" in r[1] and not [x for x in accueils() if x[1] == K5.cid], (q, r))
S.shutdown(); S.server_close(); json.dump({}, open(f"{T}/p2/etat/etat.json", "w")); r = passe("p2"); e = json.load(open(f"{T}/p2/etat/etat.json")); ok("11 phare éteint : rien n'est noté comme accueilli", L.cid not in e, (r, e))
shutil.rmtree(T, ignore_errors=True); print("RESULTAT", "VERT" if all(res) else "ROUGE", sum(res), "/", len(res)); sys.stdout.flush(); os._exit(0 if all(res) else 1)
