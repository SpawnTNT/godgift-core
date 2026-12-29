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
print(N); sys.exit(1 if N[1] else 0)
