"""Banc de l'ancrage : aucun réseau, aucun dépôt. Usage : banc_ancrer.py (depuis la racine ; pip install opentimestamps)"""
import copy, hashlib, os, sys, tempfile
from datetime import datetime, timezone
sys.path.insert(0, "reseau"); import ancrer as A
N = [0, 0]
def ok(n, c, x=""): N[0 if c else 1] += 1; print(("VERT  " if c else "ROUGE ") + n + ("" if c else f"  {x}"))
def casse(f):
    try: f()
    except (AssertionError, ValueError, FileExistsError): return True
    return False
t = datetime(2026, 12, 29, 15, tzinfo=timezone.utc); D = tempfile.mkdtemp()
d = {"partie": {"joueurs": {"4a21·467c": "2026-12-29T11:04:06Z"}, "niveau2": {}, "resolues": {"33cf·a273": {"e": {"2": 5, "3": 6}}}}}
ok("premier feuillet", A.ecrire(d, D, t) == "00001.txt"); ok("rien de neuf : pas de feuillet", A.ecrire(d, D, t) is None)
ok("trois faits, trois empreintes", len(A.lire(D, "00001.txt")[2]) == 3)
b1 = open(f"{D}/00001.txt", "rb").read(); ok("aucun identifiant en clair", b"4a21" not in b1 and b"33cf" not in b1)
d2 = copy.deepcopy(d); d2["partie"]["resolues"]["33cf·a273"]["e"]["4"] = 7
ok("une preuve de plus : un feuillet, une ligne", A.ecrire(d2, D, t) == "00002.txt" and len(A.lire(D, "00002.txt")[2]) == 1)
ok("il porte l'empreinte du précédent", A.lire(D, "00002.txt")[1] == hashlib.sha256(b1).hexdigest()); ok("l'ancien n'a pas bougé", open(f"{D}/00001.txt", "rb").read() == b1)
v = A.chaine(D)[1]; ok("chaque fait se retrouve", all(A.h(x) in v for x in A.lignes(d2)))
d3 = copy.deepcopy(d2); d3["partie"]["resolues"]["33cf·a273"]["e"]["2"] = 4; ok("une heure changée après coup ne se retrouve pas", any(A.h(x) not in v for x in A.lignes(d3)))
open(f"{D}/00001.txt", "wb").write(b1.replace(b"15:00:00", b"14:00:00")); ok("un feuillet ancien modifié rompt la chaîne", casse(lambda: A.chaine(D))); open(f"{D}/00001.txt", "wb").write(b1)
os.rename(f"{D}/00001.txt", f"{D}/x"); ok("un feuillet manquant rompt la chaîne", casse(lambda: A.chaine(D))); os.rename(f"{D}/x", f"{D}/00001.txt")
ok("registre vide : rien, pas de panne", A.ecrire({}, tempfile.mkdtemp(), t) is None)
from opentimestamps.core.notary import BitcoinBlockHeaderAttestation as B, PendingAttestation as P
from opentimestamps.core.op import OpSHA256, OpAppend
from opentimestamps.core.serialize import StreamSerializationContext as S
from opentimestamps.core.timestamp import DetachedTimestampFile as F, Timestamp as T
def faux(att):
    x = T(hashlib.sha256(b1).digest()); y = x.ops.add(OpAppend(b"z")).ops.add(OpSHA256()); y.attestations.add(att)
    with open(f"{D}/00001.txt.ots", "wb") as s: F(OpSHA256(), x).serialize(S(s))
    return y.msg[::-1].hex()
r = faux(B(982000)); ok("bonne racine du vrai bloc : gravé", A.bloc(D, "00001.txt", lambda n: r if n == 982000 else None) == 982000)
ok("racine différente du vrai bloc : pas gravé", A.bloc(D, "00001.txt", lambda n: "00" * 32) is None); ok("explorateur muet : pas gravé", A.bloc(D, "00001.txt", lambda n: None) is None)
faux(P("https://alice.btc.calendar.opentimestamps.org")); ok("seulement déposé : pas gravé", A.bloc(D, "00001.txt", lambda n: r) is None)
os.rename(f"{D}/00001.txt.ots", f"{D}/00002.txt.ots"); ok("le .ots d'un autre feuillet est refusé", casse(lambda: A.bloc(D, "00002.txt", lambda n: r)))
# Les points (30/12/2026)
import json, partie, subprocess
J, Z = "4a21·467c", "33cf·a273"
def reg(res, n2=None): 
    x = {"partie": {"joueurs": {J: "2026-12-29T11:04:06Z"}, "niveau2": {J: n2} if n2 else {}, "resolues": res, "essais_niveau2": {Z: "2026-12-29T12:07:53Z"}}}
    partie.points(x, frozenset({Z})); return x
m = datetime(2026, 12, 30, 15, tzinfo=timezone.utc); u = 1798552551
p1 = reg({J: {"e": {"2": u}}, Z: {"e": {"2": u}}}, "2026-12-29T12:00:00Z"); l, faux_ = A.totaux(p1, m)
ok("un total par citadelle, joueur et essai", sorted(x.split("|")[2:5] for x in l) == [[Z, "40", "1"], [J, "40", "1"]] and not faux_, (l, faux_))
ok("les points de la manche attendent l'ouverture", all(x.startswith("points|e|") for x in l))
ok("après l'ouverture, ils sont écrits", any(x.startswith("points|1|") for x in A.totaux(p1, datetime(2027, 1, 4, tzinfo=timezone.utc))[0]))
E = tempfile.mkdtemp(); A.ecrire(p1, E, m); v = A.chaine(E)[1]; ok("les totaux sont dans le feuillet", all(A.h(x) in v for x in l))
p2 = copy.deepcopy(p1); p2["partie"]["classement"]["e"][0][1] = 9999; l2, f2 = A.totaux(p2, m)
ok("un total gonflé est refusé et signalé", len(f2) == 1 and not any(J in x for x in l2))
p2 = copy.deepcopy(p1); p2["partie"]["classement"]["e"] = []; ok("un total effacé est signalé", len(A.totaux(p2, m)[1]) == 1)
p3 = reg({J: {"e": {"2": u, "3": u + 9}}, Z: {"e": {"2": u}}}, "2026-12-29T12:00:00Z")
A.ecrire(p3, E, m); ok("nouveau total : une preuve et un total de plus, l'ancien total reste", len(A.lire(E, "00002.txt")[2]) == 2 and all(A.h(x) in A.chaine(E)[1] for x in l))
G = tempfile.mkdtemp(); R = G + "/r.json"; H = tempfile.mkdtemp()
with open(H + "/ots", "w") as s: s.write("#!/bin/sh\n[ $1 = stamp ] && cp \"$MODELE\" \"$2.ots\"; exit 0\n")
os.chmod(H + "/ots", 0o755); os.mkdir(G + "/A")
def tour(x):
    json.dump(x, open(R, "w")); return subprocess.run([sys.executable, "reseau/ancrer.py", "feuillet", R, G + "/A"], capture_output=True, text=True, env={**os.environ, "PATH": H + ":" + os.environ["PATH"], "MODELE": MOD})
# Un vrai .ots par feuillet n'est pas possible sans réseau : ots absent = « pas déposé » (sortie 1), jamais une erreur de points (sortie 2)
MOD = "/nexiste/pas"
c = [tour(p3).returncode, tour(p3).returncode]; ok("dépôt raté : sortie 1, pas 2", c == [1, 1], c)
q = tour(p1); ok("une preuve disparue : ROUGE, sortie 2", q.returncode == 2 and "1 preuve(s)" in q.stdout, q.stdout + q.stderr)
ok("l'alerte ne s'éteint pas au tour suivant", tour(p1).returncode == 2); ok("la preuve revenue : l'alerte s'éteint", tour(p3).returncode == 1)
ok("un total gonflé : sortie 2", tour(p2).returncode == 2)
ok("aucun identifiant en clair dans l'état", "4a21" not in open(G + "/A/etat.json").read())
print(N); sys.exit(1 if N[1] else 0)
