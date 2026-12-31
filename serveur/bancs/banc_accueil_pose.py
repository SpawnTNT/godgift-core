"""Banc de la POSE de l'accueil (la partie bash de ACCUEILLIR.sh, mot pour mot) sur un faux serveur : cette machine d'essai, en root.
systemctl, journalctl et hostname sont des doublures qui notent chaque ordre. Le programme lui-même est éprouvé par banc_accueil.py.
Usage : python3 serveur/bancs/banc_accueil_pose.py"""
import os, re, shutil, subprocess, sys, tempfile
ICI = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); SCRIPT = os.path.join(ICI, "ACCUEILLIR.sh"); SH = open(SCRIPT, encoding="utf-8").read()
assert os.geteuid() == 0, "ce banc écrit dans /opt, /etc et /usr/local/lib : machine d'essai, en root"
B, U, M = "/opt/godgift", "/etc/systemd/system", "/usr/local/lib/aede-accueil"
NOS = [B, M, U + "/godgift.service", U + "/aede-accueil.timer", U + "/aede-accueil.service", U + "/aede-accueil.service.d"]
assert not any(os.path.exists(p) for p in NOS), "un vrai accueil existe ici : ce banc ne tourne que sur une machine d'essai"
res = []
def ok(n, c, d=""): res.append(bool(c)); print(("VERT " if c else "ROUGE") + "  " + n + ("  · " + str(d)[:700] if d != "" and not c else ""), flush=True)
T = tempfile.mkdtemp(prefix="bpose_"); STUB = T + "/bin"; os.makedirs(STUB)
def doublure(nom, corps): open(f"{STUB}/{nom}", "w").write("#!/bin/bash\n" + corps); os.chmod(f"{STUB}/{nom}", 0o755)
doublure("systemctl", f'''echo "$*" >> {T}/ctl.log
case "$*" in
  "is-active --quiet godgift") n=$(cat {T}/vues 2>/dev/null || echo 0); echo $((n+1)) > {T}/vues; [ -f {T}/godgift_actif ] && {{ [ $n = 0 ] || [ ! -f {T}/godgift_tombe ]; }};;
  "is-active aede-accueil.service") echo inactive;;
  "stop aede-accueil.timer") rm -f {T}/minuterie_active;;
  "start aede-accueil.timer") touch {T}/minuterie_active;;
  "is-active --quiet aede-accueil.timer") [ -f {T}/minuterie_active ];;
  "start aede-accueil.service") cat {U}/aede-accueil.service.d/essai.conf > {T}/essai_vu 2>/dev/null; exit $(cat {T}/code_essai);;
  "enable aede-accueil.timer") ;;
  "restart aede-accueil.timer"|"enable --now aede-accueil.timer") if [ -f {T}/minuterie_cassee ]; then rm -f {T}/minuterie_active; else touch {T}/minuterie_active; fi;;
  "disable --now aede-accueil.timer") rm -f {T}/minuterie_active;;
esac
''')
doublure("journalctl", 'echo "0 joueur(s) à accueillir"\n')
doublure("hostname", f"cat {T}/nom\n")
ANCIEN, VIEILLE = "#!/usr/bin/python3 -B\nprint('version 4')\n", "[Unit]\nDescription=Accueil des joueurs, toutes les 10 minutes\n[Timer]\nOnUnitInactiveSec=600\nRandomizedDelaySec=60\n[Install]\nWantedBy=timers.target\n"
NEUF = re.search(r"<<'PYACC'\n(.*?\n)PYACC\n", SH, re.S)[1]
def poser(nom="citadelle-2", avant=False, essai=0, godgift=True, minuterie_cassee=False, tombe=False):
    for p in NOS: shutil.rmtree(p, ignore_errors=True) if os.path.isdir(p) else (os.path.exists(p) and os.remove(p))
    os.makedirs(B + "/citadelle"); os.makedirs(U, exist_ok=True); open(B + "/citadelle/identite.json", "w").write("{}"); open(U + "/godgift.service", "w").write("[Service]\n")
    os.path.exists(T + "/vues") and os.remove(T + "/vues")
    for f, v in (("godgift_actif", godgift), ("minuterie_active", avant), ("minuterie_cassee", minuterie_cassee), ("godgift_tombe", tombe)):
        open(f"{T}/{f}", "w").close() if v else (os.path.exists(f"{T}/{f}") and os.remove(f"{T}/{f}"))
    open(T + "/nom", "w").write(nom + "\n"); open(T + "/code_essai", "w").write(str(essai)); open(T + "/ctl.log", "w").close(); os.path.exists(T + "/essai_vu") and os.remove(T + "/essai_vu")
    if avant: os.makedirs(M); open(M + "/accueil.py", "w").write(ANCIEN); open(U + "/aede-accueil.timer", "w").write(VIEILLE); open(U + "/aede-accueil.service", "w").write("[Service]\nExecStart=/bin/true\n")
    r = subprocess.run(["/bin/bash", SCRIPT], capture_output=True, text=True, timeout=120, stdin=subprocess.DEVNULL, env={"PATH": STUB + ":/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin", "HOME": "/root", "LANG": "C.UTF-8"})
    return r, r.stdout + r.stderr, open(T + "/ctl.log").read().splitlines()
lire = lambda p: open(p, encoding="utf-8").read() if os.path.exists(p) else None
try:
    # 1. première pose, sur un serveur sans accueil
    r, s, ctl = poser()
    ok("1 première pose : quatre contrôles verts, fin, code 0", r.returncode == 0 and all(f"VERT {k} " in s for k in "1234") and "ROUGE" not in s and s.rstrip().endswith("== FIN"), s)
    ok("1a le programme posé est celui du script, exécutable", lire(M + "/accueil.py") == NEUF and os.access(M + "/accueil.py", os.X_OK))
    mn = lire(U + "/aede-accueil.timer") or ""
    ok("1b minuterie : un passage 25 s après la fin du précédent, 5 s de hasard, tenue à la seconde", "OnUnitInactiveSec=25\n" in mn and "RandomizedDelaySec=5\n" in mn and "AccuracySec=1s\n" in mn and "600" not in mn, mn)
    ok("1c la minuterie est relancée pour prendre le nouveau rythme tout de suite", "restart aede-accueil.timer" in ctl and ctl.index("restart aede-accueil.timer") > ctl.index("start aede-accueil.service"), ctl)
    ok("1g aucun passage pendant la pose : la minuterie est arrêtée avant que le programme change, et un passage en cours est attendu", ctl.index("stop aede-accueil.timer") < ctl.index("is-active aede-accueil.service") < ctl.index("start aede-accueil.service"), ctl)
    ok("1d le premier passage se fait à blanc, puis le réglage d'essai est retiré", "ACCUEIL_A_BLANC=1" in (lire(T + "/essai_vu") or "") and not os.path.exists(U + "/aede-accueil.service.d"), lire(T + "/essai_vu"))
    ok("1e aucune sauvegarde quand rien n'existait avant", not os.path.exists(M + "/accueil.py.avant") and not os.path.exists(M + "/minuterie.avant"), os.listdir(M))
    sv = lire(U + "/aede-accueil.service") or ""
    ok("1f le service tourne sans root, système en lecture seule", all(x in sv for x in ("User=gg\n", "NoNewPrivileges=yes\n", "ProtectSystem=strict\n", "ReadWritePaths=/opt/godgift/citadelle /opt/godgift/temoins\n")), sv)
    # 2. pose par-dessus la version 4 en marche
    r, s, ctl = poser(avant=True)
    ok("2 pose par-dessus la version en marche : verte, programme et minuterie neufs", r.returncode == 0 and "== FIN" in s and lire(M + "/accueil.py") == NEUF and "OnUnitInactiveSec=25\n" in lire(U + "/aede-accueil.timer"), s)
    ok("2a la version d'avant et sa minuterie sont gardées pour le retour arrière", lire(M + "/accueil.py.avant") == ANCIEN and lire(M + "/minuterie.avant") == VIEILLE, os.listdir(M))
    # 3. le passage à blanc échoue par-dessus la version 4 : tout revient, programme ET minuterie
    r, s, ctl = poser(avant=True, essai=1)
    ok("3 passage à blanc rouge : code 1, la version d'avant est remise", r.returncode == 1 and "ROUGE 2 " in s and "RETOUR FAIT : version précédente de l'accueil remise en marche" in s and lire(M + "/accueil.py") == ANCIEN, s)
    ok("3a sa minuterie de 10 minutes aussi, et elle est relancée", lire(U + "/aede-accueil.timer") == VIEILLE and ctl[-3:] == ["enable aede-accueil.timer", "restart aede-accueil.timer", "is-active --quiet aede-accueil.timer"] and os.path.exists(T + "/minuterie_active"), (lire(U + "/aede-accueil.timer"), ctl[-4:]))
    ok("3b le réglage d'essai ne reste pas", not os.path.exists(U + "/aede-accueil.service.d"))
    # 4. le passage à blanc échoue à la première pose : l'accueil est retiré
    r, s, ctl = poser(essai=1)
    ok("4 première pose rouge : accueil retiré, citadelle inchangée", r.returncode == 1 and "RETOUR FAIT : accueil retiré, citadelle inchangée" in s and not os.path.exists(U + "/aede-accueil.timer") and not os.path.exists(U + "/aede-accueil.service") and "disable --now aede-accueil.timer" in ctl, (s, ctl))
    # 5. la minuterie ne démarre pas par-dessus la version 4 : retour aussi
    r, s, ctl = poser(avant=True, minuterie_cassee=True)
    ok("5 minuterie qui ne redémarre pas : rouge, la version d'avant et sa minuterie sont remises, et c'est dit si elle reste arrêtée", r.returncode == 1 and "ROUGE 3 minuterie" in s and "ROUGE version précédente remise, minuterie arrêtée" in s and lire(M + "/accueil.py") == ANCIEN and lire(U + "/aede-accueil.timer") == VIEILLE, s)
    # 5a. la citadelle s'arrête pendant la pose (contrôle 4) : retour aussi
    r, s, ctl = poser(avant=True, tombe=True)
    ok("5a citadelle arrêtée au dernier contrôle : rouge, la version d'avant et sa minuterie sont remises et relancées", r.returncode == 1 and "ROUGE 4 citadelle arrêtée" in s and "RETOUR FAIT : version précédente" in s and lire(M + "/accueil.py") == ANCIEN and lire(U + "/aede-accueil.timer") == VIEILLE and os.path.exists(T + "/minuterie_active"), (s, ctl[-4:]))
    r, s, ctl = poser(tombe=True)
    ok("5b pareil à la première pose : l'accueil est retiré", r.returncode == 1 and "ROUGE 4 citadelle arrêtée" in s and "RETOUR FAIT : accueil retiré" in s and not os.path.exists(U + "/aede-accueil.timer") and not os.path.exists(T + "/minuterie_active"), (s, ctl[-4:]))
    # 6. refus sans rien toucher
    r, s, ctl = poser(nom="ailleurs")
    ok("6 serveur inattendu : rien touché", r.returncode == 1 and "ROUGE 0 serveur inattendu : rien touché" in s and not os.path.exists(M) and ctl == [], (s, ctl))
    r, s, ctl = poser(godgift=False)
    ok("6a citadelle arrêtée : rien touché", r.returncode == 1 and "ROUGE 0 citadelle absente ou arrêtée : rien touché" in s and not os.path.exists(M), s)
finally:
    for p in NOS + [T]: shutil.rmtree(p, ignore_errors=True) if os.path.isdir(p) else (os.path.exists(p) and os.remove(p))
print("BANC_ACCUEIL_POSE : %d VERT, %d ROUGE" % (sum(res), len(res) - sum(res))); sys.exit(0 if all(res) else 1)
