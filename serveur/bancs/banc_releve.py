"""Relevé du réseau : lecture de la suite seulement, frein du phare respecté, coupure reprise, fil équitable. Usage : python3 banc_releve.py [ancien relever.py]
Le vrai reseau/relever.py tourne contre un faux phare qui a le vrai frein : 60 lectures par dix minutes, pages de 200."""
import http.server, json, os, subprocess, sys, tempfile, threading, time
ICI = os.path.dirname(os.path.abspath(__file__)); R = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(ICI, "../../reseau/relever.py"))
iso = lambda d=0: time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(time.time() - d))
M, E = [], {"lectures": 0, "max": 60, "stock": "a1", "coupe": 0}
def msg(cid, t, sujet="Un sujet", typ="proposition", **c):
    n = len(M) + 1; M.append({"seq": n, "e": "%064x" % n, "m": {"type": typ, "t": t, "de": {"citadelle": cid, "version": "x"}, "corps": {"sujet": sujet, "texte": "t", **c}}}); return M[-1]["e"]
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self):
        code, r = 200, {}
        if "/gg/relais" in self.path:
            E["lectures"] += 1; q = dict(x.split("=") for x in self.path.split("?")[1].split("&")); d = int(q["depuis"])
            if E["lectures"] > E["max"] or (E["coupe"] and E["lectures"] > E["coupe"]): code, r = 429, {"erreur": "trop"}
            else:
                if q.get("stock") and q["stock"] != E["stock"]: d = 0
                p = [x for x in M if x["seq"] > d][:200]; r = {"messages": p, "curseur": p[-1]["seq"] if p else d, "stock": E["stock"]}
        elif "carte" in self.path: r = {"citadelle": "da10807900000000", "version": "x"}
        else: r = []
        b = json.dumps(r).encode(); self.send_response(code); self.send_header("content-length", str(len(b))); self.end_headers(); self.wfile.write(b)
S = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H); threading.Thread(target=S.serve_forever, daemon=True).start()
D = tempfile.mkdtemp(); OUT = os.path.join(D, "reseau.json"); mal = 0; n = 0
def ok(t, v, x=""):
    global mal, n; n += 1; mal += not v; print(("VERT   " if v else "ROUGE  ") + t, "" if v else str(x)[:300])
def tour():
    subprocess.run([sys.executable, R, "http://127.0.0.1:%d" % S.server_port, OUT], stdout=subprocess.DEVNULL, check=True, env={**os.environ, "https_proxy": "http://127.0.0.1:9", "HTTPS_PROXY": "http://127.0.0.1:9", "no_proxy": "127.0.0.1"}, timeout=100)
    return json.load(open(OUT, encoding="utf-8"))
tot = lambda d: sum(d["messages"].values())
for i in range(1500): msg("%016x" % (i % 50 + 1), iso(5000 - i))
d = tour(); ok("1 500 messages lus d'un coup", tot(d) == 1500, tot(d))
for k in range(9): msg("%016x" % 7, iso(60 - k)); d = tour()
ok("dix relevés de suite : les neuf nouveaux sont là, sans dépasser le frein du phare", tot(d) == 1509 and "relais_erreur" not in d and E["lectures"] <= 60, (tot(d), d.get("relais_erreur"), E["lectures"]))
E["max"] = 0; d = tour(); ok("phare muet : ce qui est déjà lu reste compté, et la panne est dite", tot(d) == 1509 and "relais_erreur" in d, (tot(d), d.get("relais_erreur")))
E["max"] = 10**6; E["stock"] = "b2"; msg("%016x" % 8, iso(1)); d = tour(); ok("relais recréé chez le phare : tout est relu, sans doublon", tot(d) == 1510, tot(d))
for f in os.listdir(D): os.remove(os.path.join(D, f))
E["coupe"] = E["lectures"] + 3; d = tour(); a = tot(d); E["coupe"] = 0; d = tour(); ok("lecture coupée à la troisième page : reprise à la minute suivante", a == 600 and tot(d) == 1510, (a, tot(d)))
open(OUT + ".lus", "w").write("{abîmé"); d = tour(); ok("mémoire abîmée : tout est relu", tot(d) == 1510, tot(d))
M.clear(); [os.remove(os.path.join(D, f)) for f in os.listdir(D)]
c = msg("f9f452bcb36e40c4", iso(80000), typ="rejeu", verdict="VERT", version="x", banc="b"); msg("cf20dc1364181811", iso(79000), "contrôle croisé", reponse_a=c); vieux = msg("0f10a3f4527606a1", iso(200000), typ="rejeu", verdict="VERT")
for i in range(20): msg("1111222233334444", iso(70000 - i))
for i in range(150): msg("7b8f693000000000", iso(3000 - i))
msg("2222333344445555", iso(8 * 86400)); d = tour(); F = d["fil"]; par = lambda q: sum(x["de"] == q for x in F)
ok("un joueur écrit 150 fois : le contrôle du jour et sa confirmation restent visibles", {c} <= {x["e"] for x in F} and any(x["vers"] == c for x in F), len(F))
ok("les douze derniers de chaque autre citadelle restent, les 80 derniers aussi", par("1111·2222") == 12 and par("7b8f·6930") == 80, (par("1111·2222"), par("7b8f·6930")))
ok("le fil reste du plus récent au plus ancien, et borné", [x["t"] for x in F] == sorted((x["t"] for x in F), reverse=True) and len(F) <= 240, len(F))
ok("un message de plus de sept jours n'est plus compté", par("2222·3333") == 0 and tot(d) == 173, tot(d))
p0 = msg("aaaabbbbccccdddd", iso(5 * 86400), typ="rejeu", verdict="VERT"); msg("bbbbccccddddeeee", iso(50), "Contrôle croisé entre citadelles", reponse_a=p0); [msg("aaaabbbbccccdddd", iso(4 * 86400 - i)) for i in range(20)]
ok("une réponse affichée garde le message auquel elle répond, même vieux de cinq jours", p0 in {x["e"] for x in tour()["fil"]})
for j in range(25): [msg("%04x555566667777" % (j + 1), iso(900 - i)) for i in range(12)]
F = tour()["fil"]; ok("vingt-cinq joueurs actifs : le contrôle du jour et sa confirmation restent, 240 au plus", c in {x["e"] for x in F} and any(x["vers"] == c for x in F) and len(F) <= 240, len(F))
# un message passé par un phare de secours : l'heure retenue est celle de ce phare
import http.server as hs
ms = lambda d: int((time.time() - d) * 1000)
class S2(H):
    def do_GET(self):
        b = json.dumps({"messages": AU, "curseur": 1}).encode(); self.send_response(200); self.send_header("content-length", str(len(b))); self.end_headers(); self.wfile.write(b)
Z = hs.ThreadingHTTPServer(("127.0.0.1", 0), S2); threading.Thread(target=Z.serve_forever, daemon=True).start(); os.environ["RELEVE_AUTRES_ESSAI"] = "http://127.0.0.1:%d" % Z.server_port
def seqs(): return {x["e"]: x["seq"] for x in json.load(open(OUT + ".lus"))["l"]}
e1, e2, e3 = msg("aaaa000000000000", iso(900)), msg("aaaa000000000000", iso(905)), msg("aaaa000000000000", iso(5)); [M[k].update(seq=ms(k0)) for k, k0 in ((-3, 30), (-2, 29), (-1, 4))]
AU = [{"seq": ms(899), "e": e1}, {"seq": ms(9999), "e": e2}]; tour(); q = seqs()
ok("secours : l'arrivée retenue est celle du phare qui l'a reçu", q[e1] == AU[0]["seq"], q[e1]); ok("une heure impossible (avant l'écriture) est ignorée", q[e2] == M[-2]["seq"]); ok("un message direct garde son heure", q[e3] == M[-1]["seq"])
# phare muet puis revenu, phare lent, message antidaté
E["lent"] = 0; do0 = S2.do_GET
def lent(self): time.sleep(E["lent"]); do0(self)
S2.do_GET = lent
e4 = msg("aaaa000000000000", iso(300)); M[-1]["seq"] = ms(3); os.environ["RELEVE_AUTRES_ESSAI"] = "http://127.0.0.1:9"; tour(); ok("phare de secours muet : l'heure du principal, pour l'instant", seqs()[e4] == M[-1]["seq"])
AU = [{"seq": ms(299), "e": e4}]; os.environ["RELEVE_AUTRES_ESSAI"] = "http://127.0.0.1:%d" % Z.server_port; tour(); ok("il revient : la bonne heure est retrouvée à la minute suivante", seqs()[e4] == AU[0]["seq"], seqs()[e4])
e5 = msg("aaaa000000000000", iso(300)); M[-1]["seq"] = ms(2); AU = []; E["lent"] = 6; os.environ["RELEVE_AUTRES_ESSAI"] = ",".join(["http://127.0.0.1:%d" % Z.server_port] * 3); t0 = time.time(); d = tour(); dt = time.time() - t0; ok("trois phares lents : le relevé finit et garde tout", dt < 45 and e5 in seqs() and "relais_erreur" not in d, dt)
print(f"BANC RELEVE : {n - mal}/{n} {'ROUGE' if mal else 'VERT'}"); sys.exit(bool(mal))
