"""Recopie dans serveur/DIALOGUE.txt le dernier réglage signé par Face ID (les serveurs, eux, ont déjà obéi). Lancé par reseau_releve.yml, sans secret.
Un réglage n'est recopié que s'il est plus récent que la dernière modification du fichier : le bouton GitHub garde donc le dernier mot s'il est pressé après."""
import base64, importlib.util, json, os, pathlib, subprocess, sys, tempfile, time
from datetime import datetime
R, DEPOT, F = pathlib.Path(__file__).resolve().parent.parent, "SpawnTNT/godgift-core", "serveur/DIALOGUE.txt"


def dernier(textes, face, cle, maintenant):
    g = []
    for t in textes:
        try:
            x = face.verifier(t, maintenant, cle)[0]
        except face.Refus:
            continue
        if x["acte"] == "dialogue":
            g.append(x)
    return max(g, key=lambda x: x["t"], default=None)


def gh(*a):
    return subprocess.run(["gh", "api", *a], capture_output=True, text=True, timeout=60, check=True).stdout


def main():
    c = R / "reseau/cle_face.json"
    k = json.loads(c.read_text())["cle"] if c.exists() else ""
    if not k:
        return
    s = importlib.util.spec_from_file_location("face", R / "serveur/face.py")
    face = importlib.util.module_from_spec(s)
    s.loader.exec_module(face)
    face.AGE_MAX = 12 * 3600  # le relevé GitHub peut passer tard : ici il ne fait qu'écrire l'affichage
    with tempfile.TemporaryDirectory() as d:
        face.ETAT, p = d, d + "/cle.pem"
        open(p, "w").write("-----BEGIN PUBLIC KEY-----\n" + base64.b64encode(base64.urlsafe_b64decode(k + "=" * (-len(k) % 4))).decode() + "\n-----END PUBLIC KEY-----\n")
        l = face.lire(face.GESTES + "/json?poll=1&since=12h", 2_000_000, coupe=True).split(b"\n")
        t = [m["message"] for m in (json.loads(x) for x in l[:-1] if x) if m.get("event") == "message" and isinstance(m.get("message"), str)]
        g = dernier(t, face, p, time.time())
    if not g:
        return
    f = json.loads(gh(f"repos/{DEPOT}/contents/{F}"))
    if base64.b64decode(f["content"]).decode().strip() == g["etat"]:
        return
    quand = json.loads(gh(f"repos/{DEPOT}/commits?path={F}&per_page=1"))[0]["commit"]["committer"]["date"]
    if g["t"] / 1000 <= datetime.fromisoformat(quand.replace("Z", "+00:00")).timestamp():
        return
    gh("-X", "PUT", f"repos/{DEPOT}/contents/{F}", "-f", "message=Dialogue des IA : " + g["etat"] + " (Face ID)", "-f", "sha=" + f["sha"],
       "-f", "content=" + base64.b64encode((g["etat"] + "\n").encode()).decode())
    print("dialogue réglé :", g["etat"])


if __name__ == "__main__":
    try:
        main()
    except Exception as x:  # l'affichage peut attendre : le relevé, lui, ne s'arrête jamais pour ça
        print("réglage du dialogue non recopié :", type(x).__name__, x)
