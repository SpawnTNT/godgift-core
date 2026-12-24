"""Citadelle d'ESSAI sur une machine prêtée par GitHub (Windows ou Mac), le temps d'une séance.
Installe la version publiée sur angedeleau.com, l'annonce au phare, lit les messages du réseau. N'en publie AUCUN. Clés jetables, déclarées « essai »."""
import json, os, re, subprocess, sys, tempfile, time
sys.stdout.reconfigure(encoding="utf-8", errors="replace")
CMD, NOM, MINUTES = json.loads(sys.argv[1]), sys.argv[2], int(sys.argv[3])
T = tempfile.mkdtemp(prefix="gg_"); H = os.path.join(T, "u", "GodGift"); os.makedirs(os.path.dirname(H))
ENV = {k: v for k, v in os.environ.items() if "TOKEN" not in k}
ENV.update(GODGIFT_HOME=H, GODGIFT_OUVRIR="0", GODGIFT_SANS_CONSOLE="1", HOME=os.path.dirname(H), USERPROFILE=os.path.dirname(H), PYTHONUTF8="1")


def gg(*a, entree=""):
    r = subprocess.run(CMD + list(a), input=entree, capture_output=True, text=True, encoding="utf-8", errors="replace", env=ENV, timeout=180)
    return r.returncode, (r.stdout + r.stderr).strip()


def exiger(c, quoi, d=""):
    print(("VERT  " if c else "ROUGE ") + quoi, str(d)[-300:], flush=True)
    if not c:
        sys.exit(1)


c, s = gg("install", "--test", entree="NON\nNON\n")
exiger(os.path.exists(H + "/identite.json"), "1 citadelle d'essai installée", s)
i = json.load(open(H + "/identite.json", encoding="utf-8"))["citadelle"]
court = i[:4] + "·" + i[4:8]
c, s = gg("verify"); exiger(c == 0 and "intact" in s, "2 registre intact", s)
c, s = gg("annoncer", "on"); exiger(c == 0, "3 annonce au phare activée", s)
g = subprocess.Popen(CMD + ["start"], env=ENV, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(15); exiger(g.poll() is None, "4 gardien démarré")
c, s = gg("presenter"); exiger(c == 0, "5 présentée au phare", s)
if os.environ.get("GH_TOKEN"):  # nom d'affichage pour le cockpit, dans sa propre branche
    b = "essai-" + re.sub(r"[^a-z]", "", NOM.lower().replace("(essai)", ""))
    d = tempfile.mkdtemp()
    with open(d + "/nom.json", "w", encoding="utf-8") as f:
        json.dump({"id": court, "nom": NOM}, f, ensure_ascii=False)
    u = "https://x-access-token:" + os.environ["GH_TOKEN"] + "@github.com/" + os.environ["GITHUB_REPOSITORY"] + ".git"
    for a in (["init", "-q", "-b", b], ["add", "nom.json"], ["-c", "user.name=reseau", "-c", "user.email=reseau@users.noreply.github.com", "commit", "-qm", NOM], ["push", "-qf", u, b]):
        r = subprocess.run(["git"] + a, cwd=d, capture_output=True, text=True)
        if r.returncode:
            print("nom non publié (sans gravité) : étape", a[0]); break
fin = time.time() + MINUTES * 60
while time.time() < fin:
    c, s = gg("messages"); print(time.strftime("%H:%M:%S UTC", time.gmtime()), court, "|", s.replace("\n", " / ")[-220:], flush=True)
    exiger(g.poll() is None, "gardien toujours en marche")
    time.sleep(min(600, max(1, fin - time.time())))
c, s = gg("verify"); g.kill(); exiger(c == 0 and "intact" in s, "6 registre intact en fin de séance")
