"""Banc de RECONNECTER_CLAUDE.sh : vraie citadelle, vraie boîte, vrai connexion.py modifié, faux programme Claude. Rien ne sort. Usage : banc_reconnecter.py <dossier du programme> (root)"""
import http.server, importlib.util, json, os, re, shutil, subprocess, sys, tempfile, threading, urllib.parse
D, ICI = os.path.abspath(sys.argv[1]), os.path.dirname(os.path.abspath(__file__)); T = tempfile.mkdtemp(prefix="brc_"); os.chmod(T, 0o755); res = []; sys.dont_write_bytecode = True; PORT = 18932
def ok(n, c, d=""): res.append(bool(c)); print(("VERT  " if c else "ROUGE ") + n + ("" if c else "  · " + str(d)[:900]), flush=True)
for u in ("aede-ia", "gg"): subprocess.run(["useradd", "-r", u], capture_output=True)
B = {}
class S(http.server.BaseHTTPRequestHandler):
    def log_message(s, *a): pass
    def do_POST(s): b = s.rfile.read(int(s.headers["Content-Length"])); d = json.loads(b); assert len(b) <= 4096 and len(d["r"]) <= 3500; B.setdefault((d["h"], d["s"]), d["r"]); s.send_response(200); s.end_headers()
    def do_GET(s): h = urllib.parse.parse_qs(urllib.parse.urlparse(s.path).query)["rapport"][0]; b = json.dumps({"rapports": {k[1]: v for k, v in B.items() if k[0] == h}}).encode(); s.send_response(200); s.end_headers(); s.wfile.write(b)
threading.Thread(target=http.server.ThreadingHTTPServer(("127.0.0.1", PORT), S).serve_forever, daemon=True).start()
E0 = dict(os.environ, GODGIFT_ESSAI_LOCAL="1", GODGIFT_HORS_LIGNE="1", GODGIFT_OUVRIR="0", GODGIFT_SANS_CONSOLE="1", PYTHONDONTWRITEBYTECODE="1", GODGIFT_HOME=T + "/cit", GODGIFT_TEMOINS=T + "/tem")
subprocess.run([sys.executable, D + "/godgift.py", "install", "--test", "--oui"], input="NON\n", text=True, capture_output=True, env=E0); subprocess.run(["chown", "-R", "gg", T + "/cit", T + "/tem"])
src = open(ICI + "/../BRANCHER_CLAUDE.sh", encoding="utf-8").read(); conn = re.search(r"connexion\.py <<'EOS'\n(.*?)\nEOS\n", src, re.S)[1] + "\n"
JETON = "sk-ant-oat01-" + "SECRET" * 12; LIEN = "https://claude.ai/oauth/authorize?code=true&client_id=9d1c&code_challenge=" + "a" * 43 + "&state=" + "b" * 43; n = [0]
def monde(message="Failed to authenticate: OAuth token revoked.", lien=True, connexion=conn, erreur=True):
    n[0] += 1; R = f"{T}/r{n[0]}"
    for d in ("var/lib/aede-ia/travail", "var/lib/aede-poseur", "var/lib/aede-coffre", "usr/local/lib/aede-ia"): os.makedirs(f"{R}/{d}")
    w = lambda p, t: open(f"{R}/{p}", "w").write(t)
    w("var/lib/aede-ia/cle", JETON); w("var/lib/aede-ia/questions.json", "[[1,false]]"); w("usr/local/lib/aede-ia/connexion.py", connexion); w("var/lib/aede-poseur/face.json", json.dumps({"vus": {f"{n[0]:064x}": 5}}))
    w("x", "#!/bin/bash\necho '" + json.dumps({"type": "result", "is_error": erreur, "result": message}) + "'\n"); os.chmod(R + "/x", 0o755); subprocess.run(["chown", "-R", "aede-ia", R + "/var/lib/aede-ia"])
    # le service de connexion : la vraie fonction « ecran » du programme modifié, avec un lien d'essai
    w("sc", f"""#!/bin/bash
echo "$*" >> {R}/ordres
[ "$1" = restart ] && {'true' if lien else 'false'} && python3 - <<'PY'
import re
s = open("{R}/usr/local/lib/aede-ia/connexion.py").read(); K = "{R}/var/lib/aede-coffre"
code = "K = " + repr(K) + "\\nimport builtins\\nopen = lambda p, *a: builtins.open('/dev/null' if p == '/dev/tty1' else p, *a)\\n" + re.search(r"def ecran\\(t\\):\\n(?:    .*\\n)+", s)[0] + re.search(r"def lignes\\(h\\):\\n(?:    .*\\n)+", s)[0]
g = {{}}; exec(code, g); pub = builtins_open = __import__("builtins").open(K + "/public", "rb").read(); lien = {LIEN.encode()!r}
g["ecran"]("  Lien (public) :\\n" + g["lignes"](lien.hex()) + "\\n  Coffre (public) :\\n" + g["lignes"](pub[1:34].hex()) + "\\n  Controle : x")
PY
true
"""); os.chmod(R + "/sc", 0o755)
    env = dict(E0, ESSAI_R=R, SITE_ESSAI=f"http://127.0.0.1:{PORT}/g", ESSAI_X=R + "/x", ESSAI_SC=R + "/sc", ESSAI_ATTENTE="3", ESSAI_P=D + "/godgift.py", ESSAI_HOME=T + "/cit", ESSAI_TEM=T + "/tem", ESSAI_TOURS="2", ESSAI_PAUSE="1", ESSAI_ENV="GODGIFT_ESSAI_LOCAL=1 GODGIFT_HORS_LIGNE=1", no_proxy="127.0.0.1")
    go = lambda qui: subprocess.run(["bash", ICI + "/../RECONNECTER_CLAUDE.sh"], capture_output=True, text=True, env=dict(env, ESSAI_N=qui))
    return R, go
lire = lambda R, p: open(f"{R}/{p}").read() if os.path.exists(f"{R}/{p}") else None
R, go = monde(); r = go("citadelle-2"); a = go("aede-ia"); m = re.search(r"^SIGNE (.*)$", a.stdout, re.M); ok("1 jeton révoqué : lien neuf, signé, revenu par aede-ia", r.returncode == 0 and a.returncode == 0 and m, r.stdout + r.stderr + a.stdout)
if m:
    d = json.loads(m[1]); os.environ.update({k: v for k, v in E0.items() if k.startswith("GODGIFT")}); s = importlib.util.spec_from_file_location("g", D + "/godgift.py"); g = importlib.util.module_from_spec(s); s.loader.exec_module(g)
    bon = lambda d: g.check_carte(d["c"]) and g.verify_sig(d["c"]["temoin_pub"], g.canon(d["q"]), d["sig"])
    ok("2 la signature et la carte se vérifient ; un lien ou un coffre changé est refusé", bon(d) and d["q"]["lien"] == LIEN and not bon({**d, "q": {**d["q"], "lien": LIEN + "x"}}) and not bon({**d, "q": {**d["q"], "coffre": "04" + "0" * 128}}), d["q"])
    ok("3 le coffre annoncé est bien celui du serveur", d["q"]["coffre"] == open(R + "/var/lib/aede-coffre/public", "rb").read().hex() and len(d["q"]["coffre"]) == 130)
ok("4 aucun jeton nulle part dans les comptes rendus ; l'ancien est mis de côté, la pause effacée", "SECRET" not in r.stdout + r.stderr + a.stdout + json.dumps(list(B.values())) and lire(R, "var/lib/aede-ia/cle") is None and lire(R, "var/lib/aede-ia/cle.revoquee") == JETON and lire(R, "var/lib/aede-ia/questions.json") is None)
ok("5 la clé du coffre n'est lisible que par root", os.stat(R + "/var/lib/aede-coffre/prive.pem").st_mode & 0o77 == 0 and os.stat(R + "/var/lib/aede-coffre/ecran.txt").st_mode & 0o77 == 0)
R, go = monde("ok", erreur=False); r = go("citadelle-2"); ok("6 le jeton marche : rien touché", r.returncode == 0 and "rien touché" in r.stdout and lire(R, "var/lib/aede-ia/cle") == JETON and not os.path.exists(R + "/ordres"), r.stdout)
R, go = monde("API Error 529 overloaded"); r = go("citadelle-2"); ok("7 une autre panne : rien touché", r.returncode == 1 and lire(R, "var/lib/aede-ia/cle") == JETON and not os.path.exists(R + "/ordres"), r.stdout)
R, go = monde(lien=False); r = go("citadelle-2"); ok("8 pas de lien : tout est remis comme avant", r.returncode == 1 and lire(R, "var/lib/aede-ia/cle") == JETON and lire(R, "usr/local/lib/aede-ia/connexion.py") == conn and not os.path.exists(R + "/var/lib/aede-coffre/prive.pem"), r.stdout + r.stderr)
R, go = monde(connexion="print(1)\n"); r = go("citadelle-2"); ok("9 programme de connexion inattendu : remis comme avant", r.returncode == 1 and lire(R, "var/lib/aede-ia/cle") == JETON and lire(R, "usr/local/lib/aede-ia/connexion.py") == "print(1)\n", r.stdout)
r = go("citadelle-gemini"); ok("10 un autre serveur : refusé", r.returncode == 1 and "rien touché" in r.stdout)
shutil.rmtree(T, ignore_errors=True); print("BANC RECONNECTER :", sum(res), "VERT,", len(res) - sum(res), "ROUGE", flush=True); os._exit(0 if all(res) else 1)
