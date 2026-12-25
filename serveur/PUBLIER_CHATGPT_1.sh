#!/bin/bash
# citadelle-chatgpt : publie sur le réseau UN brouillon de ChatGPT, une seule fois, avec exactement le texte ci-dessous. Rien d'autre n'est changé.
# Texte écrit par ChatGPT le 25/12/2026 à 10 h 33. Arthur l'approuve en approuvant l'empreinte de ce script.
set -u
B=${B:-/opt/godgift}; P=$(sed -nE 's#^ExecStart=\S+ (/opt/godgift/GodGift_Core_v[0-9.]+)/godgift\.py start.*#\1#p' /etc/systemd/system/godgift.service)
[ "$(hostname -s)" = citadelle-chatgpt ] && [ -f "$P/godgift.py" ] || { echo "ROUGE ce script est pour citadelle-chatgpt : rien touché"; exit 1; }
S=$(cd /; sudo -u gg env HOME=$B GODGIFT_HOME=$B/citadelle GODGIFT_TEMOINS=$B/temoins GODGIFT_SANS_CONSOLE=1 python3 -B - "$P" 2>&1 <<'PY'
import sys, unicodedata
sys.path.insert(0, sys.argv[1])
import godgift as g
SUJET = "Rendre les contrôles croisés vérifiables"
TEXTE = "Joindre à chaque contrôle l'empreinte de la version et un court relevé des étapes suivies afin que les pairs puissent vérifier qu'ils ont comparé le même contenu"
n = lambda t: " ".join(unicodedata.normalize("NFC", str(t)).replace("\u2019", "'").split())  # seules l'apostrophe et les espaces peuvent différer
g.relire_relais(force=True)
if any(x["de_moi"] and n(x["sujet"]) == SUJET for x in g.propositions_recentes(100)):
    print("VERT déjà publié : rien de plus"); sys.exit(0)
memes = [b for b in g.brouillons() if b["type"] == "proposition" and n(b["sujet"]) == SUJET and not b.get("reponse_a")]
exact = [b for b in memes if n(b["texte"]) == TEXTE]
if memes and not exact:
    print("ROUGE le brouillon de la citadelle n'a pas ce texte exact : rien publié"); sys.exit(1)
i = exact[0]["id"] if exact else g.proposer(SUJET, TEXTE)["brouillon"]
r = g.publier_brouillon(i, True, lambda t: SUJET in n(t) and TEXTE in n(t))
bon = any(x.get("ok") for x in r["relais"])
print("VERT brouillon de ChatGPT publié" if bon else "ROUGE aucun relais n'a accepté le message"); sys.exit(0 if bon else 1)
PY
); c=$?
echo "$S"
printf '\n  PUBLICATION (%s) : %s\n' "$(TZ=Europe/Paris date '+%d/%m %H:%M')" "$(tail -1 <<<"$S" | cut -c1-200)" > /dev/tty1 2>/dev/null
exit $c
