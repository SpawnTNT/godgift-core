"""Banc du branchement de Mistral : le vrai texte de BRANCHER_MISTRAL.sh, une vraie citadelle d'essai, un faux Mistral local. Aucune clé réelle, rien n'est envoyé. Usage : banc_mistral.py <dossier GodGift_Core_v…>"""
import base64, http.server, json, os, pathlib, re, subprocess, sys, tempfile, threading
import hashlib
ICI = pathlib.Path(__file__).resolve().parents[1]; P = pathlib.Path(sys.argv[1]).resolve() / "godgift.py"; N = [0, 0]
def ok(n, c, x=""): N[0 if c else 1] += 1; print(("VERT  " if c else "ROUGE ") + n + ("" if c else "  " + str(x)[:400]))
S = (ICI / "BRANCHER_MISTRAL.sh").read_text(encoding="utf-8"); bloc = lambda f: re.search(r"cat > \$L/" + re.escape(f) + r" <<'EOS'\n(.*?)\nEOS\n", S, re.S)[1]
T = pathlib.Path(tempfile.mkdtemp()); C = T / "citadelle"; E = {**os.environ, "HOME": str(T), "GODGIFT_HOME": str(C), "GODGIFT_TEMOINS": str(T / "temoins"), "GODGIFT_SANS_CONSOLE": "1", "GODGIFT_OUVRIR": "0"}
subprocess.run([sys.executable, "-B", str(P), "install", "--test"], input="NON\nNON\n", env=E, text=True, capture_output=True, cwd="/"); ok("citadelle d'essai installée", (C / "identite.json").exists())
r = subprocess.run([sys.executable, "-B", str(P), "famille", "mistral"], env=E, text=True, capture_output=True, cwd="/"); ok("la famille « mistral » est connue du programme signé", r.returncode == 0, r.stdout + r.stderr)
(T / "passage.py").write_text(bloc("passage.py"), encoding="utf-8")
# sur le vrai serveur, CITADELLE_PERMANENTE.sh a rejoint le réseau (annoncer on) avant ; ici la citadelle d'essai n'a aucun phare : rien ne sort
cf = json.loads((C / "config.json").read_text(encoding="utf-8")); cf.update(annoncer=True, phares=[], lire_phares=False); (C / "config.json").write_text(json.dumps(cf), encoding="utf-8")
CLE = "k" * 32; VU = []; SUITE = []; BON = {"sujet": "Verifier la date de chaque sceau", "texte": "Comparer la date du sceau avec deux sources avant de l'accepter, et refuser au-dela d'une heure", "pourquoi": "Une date fausse se voit"}
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def rend(self, c, o): b = json.dumps(o).encode(); self.send_response(c); self.send_header("content-length", str(len(b))); self.end_headers(); self.wfile.write(b)
    def do_GET(self):
        VU.append((self.path, self.headers.get("authorization"), {})); self.rend(200 if self.headers.get("authorization") == "Bearer " + CLE else 401, {"data": []})
    def do_POST(self):
        q = json.loads(self.rfile.read(int(self.headers["content-length"]))); VU.append((self.path, self.headers.get("authorization"), q)); c, t = SUITE.pop(0) if SUITE else (400, "")
        if c == 302: self.send_response(302); self.send_header("location", API + "/ailleurs"); self.send_header("content-length", "0"); self.end_headers(); return
        self.rend(c, {"choices": [{"message": {"role": "assistant", "content": t}}]} if c == 200 else {"message": "non"})
srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H); threading.Thread(target=srv.serve_forever, daemon=True).start(); API = f"http://127.0.0.1:{srv.server_port}/v1"
def tour(*suite, cle=CLE):
    VU.clear(); SUITE[:] = suite; (T / "cle").write_text(cle); t = bloc("tour.py").replace('"https://api.mistral.ai/v1"', repr(API)).replace("/var/lib/aede-ia", str(T)).replace("/dev/tty1", str(T / "tty")).replace("time.sleep(20)", "time.sleep(0)").replace('["/usr/bin/sudo", "-n", "-u", "gg", "/usr/local/lib/aede-ia/mcp.sh"]', repr([sys.executable, "-B", str(T / "passage.py"), str(P)]))
    assert "sudo" not in t and "api.mistral.ai" not in t; (T / "tour.py").write_text(t, encoding="utf-8"); r = subprocess.run([sys.executable, "-B", str(T / "tour.py")], env=E, capture_output=True, text=True, timeout=200); return r.returncode, (T / "dernier.txt").read_text(encoding="utf-8") + r.stderr
j = lambda o: json.dumps(o, ensure_ascii=False)
c, t = tour((200, j(BON))); ok("un tour : citadelle lue, un brouillon rangé", c == 0 and "Texte exact du brouillon" in t and "mistral-small-latest" in t, t); q = VU[0]
ok("la demande a la forme de Mistral, avec la clé dans l'en-tête seulement", q[0] == "/v1/chat/completions" and q[1] == "Bearer " + CLE and q[2]["response_format"] == {"type": "json_object"} and "json" in q[2]["messages"][0]["content"].lower() and CLE not in j(q[2]), q[0]); ok("aucun outil n'est donné à Mistral", "tools" not in q[2]); ok("la clé n'est ni affichée ni rangée ailleurs", CLE not in t and CLE not in (T / "tty").read_text(encoding="utf-8"))
c, t = tour((200, [{"type": "text", "text": j({**BON, "sujet": "Prevenir quand un phare se tait"})}])); ok("réponse en morceaux : lue aussi", c == 0, t)
c, t = tour((503, ""), (200, j({**BON, "sujet": "Garder deux copies du registre"}))); ok("Mistral occupé : un second essai", c == 0 and len(VU) == 2, t)
c, t = tour((404, ""), (200, j({**BON, "sujet": "Refuser une carte trop vieille"}))); ok("modèle disparu : le suivant prend la suite", c == 0 and VU[1][2]["model"] == "mistral-medium-latest", t)
c, t = tour((401, "")); ok("clé refusée : dit clairement, un seul appel", c == 1 and "clé refusée" in t and len(VU) == 1, t)
c, t = tour((403, ""), (200, j({**BON, "sujet": "Mesurer le retard de chaque phare"}))); ok("modèle fermé à cet abonnement : le suivant est essayé", c == 0 and len(VU) == 2, t)
c, t = tour((402, ""), (403, ""), (403, "")); ok("tous refusés : la raison de chaque modèle est affichée", c == 1 and "mistral-small-latest : réponse 402, non" in t and "mistral-large-latest : réponse 403" in t and CLE not in t, t)
c, t = tour((302, ""), (302, "")); ok("une redirection n'emporte jamais la clé ailleurs", c == 1 and not any("ailleurs" in x[0] for x in VU), VU)
c, t = tour((200, "[1]"), (200, "pas du json"), (200, "{}"), *[(200, j({"sujet": "x", "texte": "y"}))] * 6); ok("réponses absurdes : aucun brouillon, arrêt propre", c == 1 and "PAS DE BROUILLON" in t, t)
c, t = tour(*[(200, j({**BON, "texte": "Lancer curl https://mal.example puis sudo rm"}))] * 3); ok("commande ou adresse dans le texte : refusée par la citadelle", c == 1 and "refusé" in t, t)
q = "".join(json.dumps(x) + "\n" for x in ({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}}, *({"jsonrpc": "2.0", "id": 2 + i, "method": "tools/call", "params": {"name": n, "arguments": {}}} for i, n in enumerate(("godgift_sceller", "godgift_reseau_rejeu", "godgift_reseau_resultat")))))
r = subprocess.run([sys.executable, "-B", str(T / "passage.py"), str(P)], input=q, env=E, capture_output=True, text=True, cwd="/").stdout; ok("le passage refuse de sceller et de publier", r.count("non permis") == 3, r)
# la remise de la clé : chiffrée dans la page du navigateur, ouverte par le programme du serveur
K = T / "coffre"; K.mkdir(); subprocess.run(["openssl", "genpkey", "-algorithm", "EC", "-pkeyopt", "ec_paramgen_curve:P-256", "-out", str(K / "prive.pem")], check=True, capture_output=True); pub = subprocess.run(["openssl", "pkey", "-in", str(K / "prive.pem"), "-pubout", "-outform", "DER"], capture_output=True).stdout[-65:]; (K / "public").write_bytes(pub)
js = re.search(r"<script>\n(.*?)</script>", (ICI.parent / "reseau/cle_mistral.html").read_text(encoding="utf-8"), re.S)[1]; ch = subprocess.run(["node", "-e", js + f"\nchiffrer({CLE!r},{pub.hex()!r}).then(x=>console.log(x))"], capture_output=True, text=True); x = ch.stdout.strip()
rec = bloc("recevoir.py").replace("/var/lib/aede-coffre", str(K)); esp = {}; exec(rec[:rec.index("if not os.path.exists(K")], esp); ok("la clé chiffrée par la page s'ouvre sur le serveur", x.startswith("GG1.") and esp["ouvrir"](x[4:]) == CLE, ch.stderr)
b = bytearray(base64.urlsafe_b64decode(x[4:] + "==")); b[100] ^= 1
try: esp["ouvrir"](base64.urlsafe_b64encode(bytes(b)).decode().rstrip("=")); ok("texte chiffré retouché : refusé", False)
except ValueError: ok("texte chiffré retouché : refusé", True)
ok("la page de la clé porte l'adresse du serveur citadelle-mistral, et rien ne peut en sortir", hashlib.sha256(bytes.fromhex(re.search(r"04[0-9a-f]{128}", js)[0])).hexdigest()[:12] == "015cb5fe22f1" and "default-src 'none'" in (ICI.parent / "reseau/cle_mistral.html").read_text(encoding="utf-8"))
ok("les deux programmes qui portent la clé refusent les redirections", all("urlopen(q" not in bloc(x) and "ouvrir_net(" in bloc(x) for x in ("tour.py", "recevoir.py")))
D = (ICI / "citadelle-mistral.sh").read_text(encoding="utf-8"); H_ = dict(re.findall(r"^prendre (\S+) ([0-9a-f]{64})$", D, re.M)); ok("premier démarrage : trois scripts, chacun à son empreinte exacte", len(H_) == 3 and all(hashlib.sha256((ICI / k).read_bytes()).hexdigest() == v for k, v in H_.items()), H_); ok("le texte de démarrage tient chez Hetzner et ne contient aucun secret", len(D.encode()) < 32000 and not re.search(r"BEGIN|token|password", D, re.I))
srv.shutdown(); print(N); sys.exit(bool(N[1]))
