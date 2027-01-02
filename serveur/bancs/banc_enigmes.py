"""Banc des énigmes : même verdict en Python et en JavaScript, toute énigme a une solution, copier ne paie pas, le hasard non plus.
Usage : banc_enigmes.py <chemin de enigmes.js>"""
import json, os, random, subprocess, sys
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI + "/../../reseau")
import enigmes as G
R = []
def ok(n, v, d=""): R.append(bool(v)); print("VERT " if v else "ROUGE", n, "" if v else str(d)[:300])
random.seed(7); ident = lambda: "%04x·%04x" % (random.randrange(65536), random.randrange(65536))
def resoudre(i, n, m):
    k, mod, r, p = G.enigme(i, n, m); c = lambda a, b: [x for x in range(a, b + 1) if x % mod == r]
    if k == 0: return [c(p[0] + 1, 1439)[-1] if False else c(0, 1439)[-1], 1, c(0, 1439)[-1]]
    if k == 1: return next([t, z] for t in c(1000, 9000) for z in range(p[0] + 2, 51) if t % z > p[0])
    if k == 2: return [1, 0, c(0, 99)[0], 0, 99, 99] if p[0] < 99 else None
    if k == 3: return [p[0], c(0, 1439)[-1], p[0], 0]
    if k == 4: a = c(0, 99)[0]; return [a, 0, a, p[2]]
    if k == 5: return next([x] for x in c(0, 99999) if x != p[2] and (x * x + p[0] * x) % p[1] == (p[2] ** 2 + p[0] * p[2]) % p[1])
    if k == 6: a = c(0, 65535)[-1]; return [a, 65536 - a]
    return next([y] for y in c(1, 9999) if y % 100 == 0 and y % 400)
L = []; vus = set(); rate = []
for _ in range(4000):
    i, n, m = ident(), random.randrange(2, 200), random.choice("e1"); vus.add(G.enigme(i, n, m)[0])
    try: s = resoudre(i, n, m)
    except StopIteration: s = None
    if not s or not G.verifier(i, n, m, s): rate.append((i, n, m, G.enigme(i, n, m), s))
    else: L.append([i, n, m, s])
ok("les huit familles sortent", len(vus) == 8, vus); ok("4000 énigmes au hasard : toutes ont une solution", not rate, rate[:3])
Q = list(L)
for i, n, m, s in L[:3000]:
    b = G.F[G.enigme(i, n, m)[0]][1]; Q += [[i, n, m, [random.randint(*x) for x in b]], [ident(), n, m, s], [i, n, m, [x + 1 for x in s]], [i, n, m, s[:-1]]]
js = subprocess.run(["node", "--input-type=module", "-e", "import{verifier as v,enigme as e}from " + json.dumps("file://" + os.path.abspath(sys.argv[1])) + ";import fs from'fs';const q=JSON.parse(fs.readFileSync(0));console.log(JSON.stringify(q.map(([i,n,m,s])=>{const x=e(i,n,m);return [v(i,n,m,s),x.k,x.mod,x.reste,x.p]})))"], input=json.dumps(Q), capture_output=True, text=True)
J = json.loads(js.stdout) if js.returncode == 0 else []
P = [[G.verifier(*q), *[(lambda e: x)(0) for x in ()], G.enigme(*q[:3])[0], *G.enigme(*q[:3])[1:3], G.enigme(*q[:3])[3]] for q in Q]
ok(f"Python et JavaScript : même verdict sur {len(Q)} cas", J == P, js.stderr or next(((a, b, q) for a, b, q in zip(J, P, Q) if a != b), ""))
h = [G.verifier(*q) for q in Q[len(L)::4]]; c = [G.verifier(*q) for q in Q[len(L) + 1::4]]
ok("deviner au hasard échoue presque toujours", sum(h) / len(h) < .03, sum(h) / len(h)); ok("copier la réponse d'une autre citadelle échoue presque toujours", sum(c) / len(c) < .02, sum(c) / len(c)); print("       hasard :", round(100 * sum(h) / len(h), 2), "%  copie :", round(100 * sum(c) / len(c), 2), "%")
ok("entrées tordues : jamais de point", not any([G.verifier("aaaa·0001", 1, "e", [1]), G.verifier("aaaa·0001", 1000, "e", [1]), G.verifier("aaaa·0001", 2, "e", []), G.verifier("aaaa·0001", 2, "e", [-1] * 6)]))
def msg(cid, n, v, t, **k): return {"seq": int(t * 1000), "e": "x", "m": {"type": "proposition", "t": "", "de": {"citadelle": cid, **k}, "corps": {"sujet": f"Énigme {n} - x", "texte": "Preuve : " + ", ".join(map(str, v)) + " ; parce que"}}}
i, cid, T = "aaaa·0001", "aaaa000122223333", G.OUVERTURE + 3600
s = {n: resoudre(i, n, "1") for n in range(2, 8)}; lus = [msg(cid, n, s[n], T + n) for n in s] + [msg(cid, 2, s[2], T + 99), msg(cid, 9, [1], T), msg("bbbb000122223333", 2, s[2], T, test=True), {"m": None}, 3, msg(cid, 2, resoudre(i, 2, "e"), G.OUVERTURE - 60)]
r = G.relever(lus); ok("relève : chaque énigme une fois, la première heure compte", set(r) == {i} and set(r[i]["1"]) == set("234567") and r[i]["1"]["2"] == int(T + 2), r)
ok("l'entraînement est compté à part", list(r[i]["e"]) == ["2"])
ok("six énigmes le même jour comptent toutes", G.compter(r[i], int(T), "1")[:2] == (190, 6), G.compter(r[i], int(T), "1"))
q = {"1": {str(n): int(T) + n for n in range(2, 37)}}; ok("trente énigmes par jour au plus : 900 points, et 10 de bienvenue", G.compter(q, None, "1")[:2] == (910, 30), G.compter(q, None, "1"))
q["1"]["99"] = int(T + 86400); ok("le lendemain, ça repart", G.compter(q, None, "1")[:2] == (940, 31))
ok("clôture : après, plus de points pour la manche", G.manche(G.CLOTURE) == "e" and G.manche(G.CLOTURE - 1) == "1" and G.manche(G.OUVERTURE) == "1" and G.manche(G.OUVERTURE - 1) == "e")
print("BANC ENIGMES :", sum(R), "VERT,", len(R) - sum(R), "ROUGE"); sys.exit(not all(R))
