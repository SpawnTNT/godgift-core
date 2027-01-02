"""Énigmes GodGift : le même calcul que https://app.angedeleau.com/enigmes.js, en Python. Chacun peut le refaire : python3 enigmes.py <abcd·1234> <n> <e ou 1> <valeurs…>
Chaque citadelle a sa variante, tirée de son numéro public. Une preuve compte si l'entrée donnée montre vraiment le défaut du petit programme."""
import re, sys
from datetime import datetime, timezone
OUVERTURE, CLOTURE = datetime(2027, 1, 3, 8, 3, tzinfo=timezone.utc).timestamp(), datetime(2027, 1, 17, 20, 0, tzinfo=timezone.utc).timestamp()
SUJET, DEFAUT, PAR_JOUR, VERIFICATEUR = 10, 30, 30, 3
U = 0xFFFFFFFF


def manche(t):
    return "1" if OUVERTURE <= t < CLOTURE else "e"  # e = entraînement


def tirage(s):
    h = [2166136261]
    for o in s.encode():
        h[0] = ((h[0] ^ o) * 16777619) & U

    def r(a, b):
        h[0] = x = (h[0] + 0x6D2B79F5) & U
        t = ((x ^ (x >> 15)) * (x | 1)) & U
        t ^= (t + (((t ^ (t >> 7)) * (t | 61)) & U)) & U
        return a + ((t ^ (t >> 14)) & U) % (b - a + 1)
    return r


J = 1439


def _coffre(r, m):
    p, k = r(3, 60), r(1009, 3000)
    return [p, k + (k % m == 0), r(100, 9999)]


# (rang de la valeur contrainte, bornes, paramètres, ce qui casse)
F = [
    (0, [(0, J), (0, 3), (0, J)], lambda r, m: [r(60, 600)], lambda p, v: (v[1] > 0 or v[2] >= v[0]) and (v[2] - v[0] > p[0]) != (v[1] * 1440 + v[2] - v[0] > p[0])),
    (0, [(1, 1000000), (1, 50)], lambda r, m: [r(2, 6)], lambda p, v: v[0] % v[1] > p[0]),
    (2, [(0, 99)] * 6, lambda r, m: [[10, 20, 32, 50, 64][r(0, 4)]], lambda p, v: ((v[0] * p[0] + v[1]) * p[0] + v[2] > (v[3] * p[0] + v[4]) * p[0] + v[5]) != (v[:3] > v[3:])),
    (1, [(0, 60), (0, J), (0, 60), (0, J)], lambda r, m: [r(5, 20)], lambda p, v: v[0] <= p[0] and v[2] <= p[0] and v[3] < v[1] and v[0] + v[2] > p[0]),
    (0, [(0, 999)] * 4, lambda r, m: [r(3, 40), r(41, 97), r(101, 997)], lambda p, v: v[:2] != v[2:] and (v[0] * p[0] + v[1] * p[1]) % p[2] == (v[2] * p[0] + v[3] * p[1]) % p[2]),
    (0, [(0, 99999)], _coffre, lambda p, v: v[0] != p[2] and (v[0] * v[0] + p[0] * v[0]) % p[1] == (p[2] * p[2] + p[0] * p[2]) % p[1]),
    (0, [(0, 65535)] * 2, lambda r, m: [r(1000, 30000)], lambda p, v: (v[0] + v[1]) % 65536 <= p[0] < v[0] + v[1]),
    (0, [(1, 9999)], lambda r, m: [r(0, 1)], lambda p, v: v[0] % 100 == 0 and v[0] % 400 != 0),
]


def enigme(ident, n, m):
    r = tirage(f"godgift-enigme-1|{ident}|{m}|{n}")
    k = (r(0, 7) + n) % 8
    mod = [11, 13, 17, 19, 23][r(0, 4)]
    reste = r(0, mod - 1)
    return k, mod, reste, F[k][2](r, mod)


def verifier(ident, n, m, v):
    if not 2 <= n <= 999:
        return False
    k, mod, reste, p = enigme(ident, n, m)
    i, bornes, _, casse = F[k]
    return len(v) == len(bornes) and all(a <= x <= b for x, (a, b) in zip(v, bornes)) and v[i] % mod == reste and bool(casse(p, v))


def lire_preuve(sujet, texte):
    a, b = re.match(r"Énigme ([0-9]{1,3}) - ", str(sujet)), re.match(r"Preuve : ([0-9]{1,7}(?:, [0-9]{1,7}){0,5}) ?;", str(texte))
    return (int(a[1]), [int(x) for x in b[1].split(", ")]) if a and b else None


def relever(lus):
    """Messages du phare -> {numéro: {manche: {n: heure d'arrivée au phare}}}, preuves justes seulement. L'heure est celle du phare, pas celle du joueur."""
    out = {}
    for x in lus:
        try:
            m, t = x["m"], int(x["seq"]) // 1000
            c, cid = m["corps"], str(m["de"]["citadelle"])
            if m["type"] != "proposition" or m["de"].get("test") or not re.fullmatch(r"[0-9a-f]{16}", cid):
                continue
            q, ident, g = lire_preuve(c.get("sujet"), c.get("texte")), cid[:4] + "·" + cid[4:8], manche(t)
            if q and verifier(ident, q[0], g, q[1]):
                h = out.setdefault(ident, {}).setdefault(g, {})
                h[str(q[0])] = min(t, h.get(str(q[0]), t))
        except (KeyError, TypeError, ValueError, AttributeError):
            continue
    return out


def compter(resolues, n2, g):
    """Points d'une citadelle dans la manche g : (points, défauts comptés, heure du dernier point). Trente énigmes par jour au plus (jour UTC ; trois avant le 30/12/2026).
    Les 10 points de bienvenue (oui d'Arthur, 02/01/2027, 9 h 03) : dès la première preuve juste, toutes manches confondues, ou dès l'accueil d'une citadelle partenaire ; le premier des deux. Une seule fois."""
    jours, bons, fin = {}, 0, 0
    for t in sorted((resolues or {}).get(g, {}).values()):
        j = datetime.fromtimestamp(t, timezone.utc).date()
        jours[j] = jours.get(j, 0) + 1
        if jours[j] <= PAR_JOUR:
            bons, fin = bons + 1, t
    n2 = min([t for h in (resolues or {}).values() for t in h.values()] + ([n2] if n2 else []), default=None)
    if n2 and g == "1" and n2 >= CLOTURE:
        n2 = None  # première preuve et accueil après la clôture : hors manche
    if n2:
        fin = max(fin, n2 if g == "e" else max(n2, int(OUVERTURE)))
    return bons * DEFAUT + (SUJET if n2 else 0), bons, fin


if __name__ == "__main__":
    print("PREUVE JUSTE" if verifier(sys.argv[1], int(sys.argv[2]), sys.argv[3], [int(x) for x in sys.argv[4:]]) else "NE CASSE PAS")
