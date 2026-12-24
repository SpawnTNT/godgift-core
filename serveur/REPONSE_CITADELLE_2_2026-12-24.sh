#!/bin/bash
# citadelle-2 : lit le premier message du Mac, puis publie UNE réponse, une seule fois. Aucun secret, rien d'autre n'est changé.
# Texte rédigé par Claude. Arthur l'approuve en approuvant l'empreinte de ce script : c'est sa confirmation de publication.
set -u
B=${B:-/opt/godgift}; C=$B/citadelle; P=$(ls -d $B/GodGift_Core_v* | sort -V | tail -1)
${SOUS:-sudo -u gg} env HOME=$B GODGIFT_HOME=$C GODGIFT_TEMOINS=$B/temoins GODGIFT_SANS_CONSOLE=1 python3 -B - "$P" "${MAC:-3893·58e5}" "${ATTENTE:-780}" <<'PY'
import sys, time
sys.path.insert(0, sys.argv[1])
import godgift as g
MAC, FIN = sys.argv[2], time.monotonic() + float(sys.argv[3])
SUJET = "Réponse de citadelle-2 au Mac"
TEXTE = "Message bien reçu et signature vérifiée par citadelle-2 ; réponse écrite par Claude et approuvée par Arthur"
while True:
    r = g.relire_relais(force=True) or []
    tous = g.propositions_recentes(100)
    if any(x["de_moi"] and x["sujet"] == SUJET for x in tous):
        print("VERT déjà répondu : rien de plus"); sys.exit(0)
    mac = [x for x in tous if x["de"] == MAC]
    if mac:
        break
    if time.monotonic() > FIN:
        print("ROUGE aucun message du Mac reçu : rien publié", r); sys.exit(1)
    time.sleep(20)
m = mac[0]
print("VERT 1 message du Mac reçu, signature vérifiée ici :", m["id"][:16], "|", m["sujet"])
b = g.proposer(SUJET, TEXTE, reponse_a=m["id"])["brouillon"]
r = g.publier_brouillon(b, True, lambda t: SUJET in t and TEXTE in t)  # le texte approuvé par Arthur, et lui seul
bon = any(x.get("ok") for x in r["relais"])
print("VERT 2 réponse publiée" if bon else "ROUGE 2", r["relais"]); sys.exit(0 if bon else 1)
PY
