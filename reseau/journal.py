"""Journal des empreintes du réseau (31/12/2026). Le réseau efface les messages après 7 jours ; ce journal garde pour toujours, de chaque message
vu au relevé, sa date, son genre et son empreinte : jamais son texte, jamais son auteur. Qui a gardé la copie d'un message peut ainsi prouver plus tard
qu'il existait à cette date. Le fichier ne fait que grandir : une ligne par message, jamais récrite.
Usage : journal.py reseau.json journal.jsonl   (lit reseau.json.empreintes, écrit par relever.py)"""
import json, os, re, sys
SRC, J, PLEIN = sys.argv[1] + ".empreintes", sys.argv[2], 50_000_000
DATE, GENRE, EMPREINTE = re.compile(r"\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d{1,6})?Z"), re.compile(r"[a-z_]{1,24}"), re.compile(r"[0-9a-f]{16,64}")


def bonne(x):
    """Pure : une ligne du journal, [date, genre, empreinte], et rien d'autre."""
    return isinstance(x, list) and len(x) == 3 and all(isinstance(y, str) for y in x) and bool(DATE.fullmatch(x[0]) and GENRE.fullmatch(x[1]) and EMPREINTE.fullmatch(x[2]))


anciennes, vues = [], set()
if os.path.exists(J):
    if os.path.getsize(J) > PLEIN:
        sys.exit("journal plein (50 Mo) : à découper par année avant d'y ajouter")
    with open(J, encoding="utf-8") as f:
        for l in f:
            l = l.rstrip("\n")
            try:
                x = json.loads(l)
            except ValueError:
                x = None
            if not bonne(x):  # abîmé : on s'arrête plutôt que de récrire un journal faux
                sys.exit("journal illisible : rien n'est écrit")
            anciennes.append(l)
            vues.add(x[2])
try:
    with open(SRC, encoding="utf-8") as f:
        lues = json.load(f)
except (OSError, ValueError):
    sys.exit("pas d'empreintes à lire : journal inchangé")
ajout = []
for x in sorted(x for x in (lues if isinstance(lues, list) else []) if bonne(x)):
    if x[2] not in vues:
        vues.add(x[2])
        ajout.append(json.dumps(x, separators=(",", ":")))
if ajout:
    with open(J + ".neuf", "w", encoding="utf-8") as f:
        f.write("".join(l + "\n" for l in anciennes + ajout))
        f.flush()
        os.fsync(f.fileno())
    os.replace(J + ".neuf", J)  # jamais un journal à moitié écrit
print("journal :", len(anciennes), "ligne(s) gardée(s),", len(ajout), "ajoutée(s)")
