"""Banc du compteur du phare : vraie table nft dans un réseau isolé (unshare -n), vraies connexions. À lancer en root : unshare -n python3 banc_guet.py"""
import array, fcntl, importlib.util, json, os, re, socket, struct, subprocess, sys, tempfile, threading, time
ICI = os.path.dirname(os.path.abspath(__file__)); T = tempfile.mkdtemp(); os.environ["RUNTIME_DIRECTORY"] = T; R = []
def ok(n, v, d=""): R.append(bool(v)); print(("VERT  " if v else "ROUGE ") + n + ("" if v else "  · " + str(d)[:400]))
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); fcntl.ioctl(s, 0x8914, struct.pack("16sH", b"lo", 0x49))  # allume « lo »
open(T + "/g.py", "w").write(re.search(r"<<'PYGUET'\n(.*?)\nPYGUET\n", open(ICI + "/../COMPTER_LECTEURS.sh", encoding="utf-8").read(), re.S)[1])
sp = importlib.util.spec_from_file_location("g", T + "/g.py"); G = importlib.util.module_from_spec(sp); sp.loader.exec_module(G)
ok("1 première fois : la table est créée", G.lire() is None)
z = socket.create_server(("0.0.0.0", 8790), backlog=200); threading.Thread(target=lambda: [z.accept()[0].close() for _ in iter(int, 1)], daemon=True).start()
def va(ip, n=1):
    for _ in range(n): c = socket.create_connection(("127.0.0.1", 8790), source_address=(ip, 0), timeout=3); c.recv(1); c.close()
va("127.0.0.7", 5); va("127.0.0.8"); v = G.lire()
ok("2 connexions comptées par adresse, et elles passent", v == {"127.0.0.7": 5, "127.0.0.8": 1}, v)
ok("3 remise à zéro après chaque compte", G.lire() == {})
t = subprocess.run(["nft", "list", "table", "inet", "aede_guet"], capture_output=True, text=True).stdout; ok("4 la table ne bloque rien", "policy accept" in t and "drop" not in t and "reject" not in t, t)
e = {"sel": "s", "fenetres": []}; maison, fixe, robot = "82.64.1.2", "81.2.69.142", "20.55.1.9"
for k in range(4):
    vus = {maison: 7, robot: 80, "104.26.1.1": 9, "5.222.107.198": 6, "2.31.6.125": 6, "2.31.9.179": 6, "10.0.0.4": 3, "2.31.204.41": 20, f"45.9.{k}.1": 2}
    if k != 1: vus[fixe] = 4
    x = G.compter(e, vus, time.time()); ok(f"5.{k} prêt seulement après 4 fenêtres", x["pret"] == (k == 3))
ok("6 deux programmes, un très actif, quatre passants, trois serveurs", (x["programmes"], x["tres_actifs"], x["de_passage"], x["serveurs_vus"]) == (2, 1, 4, 3), x)
tout = json.dumps(e) + json.dumps(x); ok("7 aucune adresse dans la mémoire ni dans le dépôt", not re.search(r"\d+\.\d+\.\d+\.\d+", tout), tout)
for k in range(2): x = G.compter(e, {fixe: 4}, time.time())
ok("8 un programme éteint sort du compte", x["programmes"] == 1, x)
sys.argv = ["g", "-", "x"]; open(T + "/etat.json", "w").write("{abime"); G.main(); G.main(); d = json.load(open(T + "/etat.json")); ok("9 mémoire abîmée : on repart de zéro, et un passage trop rapproché ne compte pas", len(d["fenetres"]) == 0 and len(d["sel"]) == 32 and os.stat(T + "/etat.json").st_mode & 0o77 == 0)
d["t"] -= 9999; json.dump(d, open(T + "/etat.json", "w")); G.main(); d = json.load(open(T + "/etat.json")); ok("10 trou de plus d'une heure : les vieilles fenêtres ne comptent plus", d["fenetres"] == [])
d["t"] = time.time() - 1200; json.dump(d, open(T + "/etat.json", "w")); va("127.0.0.7"); G.main(); G.main(); d = json.load(open(T + "/etat.json")); ok("11 fenêtre de 20 minutes comptée une fois, le double passage est ignoré", len(d["fenetres"]) == 1, d)
e = {"sel": "s", "fenetres": []}
for k in range(4): x = G.compter(e, {f"45.{k}.{i // 250}.{i % 250 + 1}": 1 for i in range(8100)} if k == 2 else {maison: 4}, time.time())
ok("12 table pleine : le compte n'est pas déclaré fiable", x["table_pleine"] and not x["pret"], x)
try: G.deposer("faux:", "SECRETDOSSIER", {"fenetres": 0}); m = ""
except SystemExit as y: m = str(y)
ok("13 dépôt refusé : arrêt, sans montrer l'identifiant du dossier", "refusé" in m and "SECRET" not in m, m)
print("RESULTAT", "VERT" if all(R) else "ROUGE", sum(R), "/", len(R)); sys.stdout.flush(); os._exit(not all(R))
