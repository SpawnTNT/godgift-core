"""Scelle la page à la mise en ligne : seul le script écrit dans index.html peut s'exécuter (empreinte dans la politique de sécurité de la page).
Usage : sceau.py index.html   (lancé par reseau_en_direct.yml ; le fichier du dépôt garde le mot SCEAU)"""
import base64, hashlib, re, sys
s = open(sys.argv[1], encoding="utf-8", newline="").read()
import pathlib
R = pathlib.Path(__file__).resolve().parent  # la carte et le style communs : une seule source, posée ici dans la page
s = s.replace("/*CARTE*/", "const creerCarte=(()=>{" + (R / "carte.js").read_text(encoding="utf-8").replace("export function", "function") + "\nreturn creerCarte})();").replace("/*THEME*/", (R / "theme.css").read_text(encoding="utf-8"))
assert "/*CARTE*/" not in s and "/*THEME*/" not in s
b = re.findall(r"<script>(.*?)</script>", s, re.S)
assert len(b) == 1 and s.count("<script") == 1 and s.count("sha256-SCEAU") == 1, "la page doit avoir un seul script et un seul sceau"
assert not re.search(r"<[^>]*\son[a-z]+\s*=", s.split("<script>")[0]), "attribut onclick et consorts interdits"
open(sys.argv[1], "w", encoding="utf-8", newline="").write(s.replace("sha256-SCEAU", "sha256-" + base64.b64encode(hashlib.sha256(b[0].encode()).digest()).decode()))
print("page scellée")
