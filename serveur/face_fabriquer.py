"""Fabrique FACE_ID_<date>.sh à partir de reseau/cle_face.json (clé PUBLIQUE d'Arthur), serveur/face.py et serveur/face_modele.sh.
Usage : python3 serveur/face_fabriquer.py 2026-12-25"""
import base64, hashlib, json, pathlib, sys
R = pathlib.Path(__file__).resolve().parent.parent
k = json.loads((R / "reseau/cle_face.json").read_text())["cle"]
der = base64.urlsafe_b64decode(k + "=" * (-len(k) % 4))
assert len(der) == 91 and der[:27] == bytes.fromhex("3059301306072a8648ce3d020106082a8648ce3d03010703420004"), "ce n'est pas une clé P-256"
pem = "-----BEGIN PUBLIC KEY-----\n" + "\n".join(base64.b64encode(der).decode()[i:i + 64] for i in range(0, 124, 64)) + "\n-----END PUBLIC KEY-----"
prog, h = (R / "serveur/face.py").read_text(), hashlib.sha256(der).hexdigest()
assert "\nPYFACE\n" not in prog and prog.endswith("\n") and "@@" not in prog
s = (R / "serveur/face_modele.sh").read_text()
for a, b in {"@@SHACLE@@": h, "@@SHA@@": hashlib.sha256(prog.encode()).hexdigest(), "@@COURT@@": h[:4] + " " + h[4:8], "@@CLE@@": pem, "@@PROGRAMME@@\n": prog}.items():
    assert s.count(a) == 1, a
    s = s.replace(a, b)
f = R / "serveur" / f"FACE_ID_{sys.argv[1]}.sh"
f.write_text(s)
print(f.name, hashlib.sha256(s.encode()).hexdigest(), "clé", h[:4], h[4:8])
