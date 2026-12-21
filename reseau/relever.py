"""Relève PUBLIQUE du phare d'AEDE -> reseau.json (pour la page « Réseau GodGift en direct »).
Aucune signature n'est faite ici ; les données sont celles que tout le monde peut lire au phare."""
import json, sys, time, urllib.request
from datetime import datetime, timezone
U, OUT = sys.argv[1].rstrip("/"), sys.argv[2]
def lire(p):
    with urllib.request.urlopen(U + p, timeout=15) as r:
        return json.loads(r.read(2_000_000))
out = {"maj": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), "phare": {"etat": "rouge"}, "citadelles": [], "messages": {}, "fil": []}
try:
    c = lire("/gg/carte")
    out["phare"] = {"etat": "vert", "id": str(c.get("citadelle", ""))[:4] + "·" + str(c.get("citadelle", ""))[4:8], "version": c.get("version")}
except Exception as e:
    out["phare"]["erreur"] = str(e)[:120]
try:
    for p in lire("/gg/presences")[:256]:
        k = p.get("carte", {})
        cid = str(k.get("citadelle", ""))
        out["citadelles"].append({"id": cid[:4] + "·" + cid[4:8], "version": k.get("version"), "essai": bool(k.get("test")),
                                  "vu": p.get("vu"), "premier": p.get("premier")})
except Exception as e:
    out["presences_erreur"] = str(e)[:120]
try:
    r = lire("/gg/relais?depuis=0")
    for x in (r.get("messages") or [])[:400]:
        m = x.get("m", {}) if isinstance(x, dict) else {}
        t = m.get("type", "?")
        out["messages"][t] = out["messages"].get(t, 0) + 1
        cid = str(m.get("de", {}).get("citadelle", ""))
        c = m.get("corps", {}) if isinstance(m.get("corps"), dict) else {}
        quoi = c.get("sujet") or c.get("titre") or c.get("verdict") or ""
        out["fil"].append({"t": m.get("t"), "type": t, "de": cid[:4] + "·" + cid[4:8], "quoi": str(quoi)[:80]})
    out["fil"] = sorted(out["fil"], key=lambda x: str(x["t"]), reverse=True)[:8]
except Exception as e:
    out["relais_erreur"] = str(e)[:120]
json.dump(out, open(OUT, "w", encoding="utf-8"), ensure_ascii=False)
print(json.dumps(out, ensure_ascii=False)[:600])
