"""Écrit reseau/chantiers.json : les pièces construites que les trois IA relisent (règle, essais, vrai code). Usage : faire_chantiers.py <dossier du site>. Le code vient du fichier en ligne, jamais recopié à la main."""
import json, os, re, subprocess, sys
S = sys.argv[1]; J = open(S + "/site/pieces.js", encoding="utf-8").read(); essais = subprocess.run(["node", "banc_pieces.mjs"], cwd=S, capture_output=True, text=True).stdout.splitlines()
if any(l.startswith("ROUGE") for l in essais): sys.exit("un essai est rouge : rien n'est publié")
def bout(debut, fin): i = J.index(debut); return J[i:J.index(fin, i) if fin else len(J)].strip()
commun = bout("export const MARGE", "export async function controlerFraicheur"); fait = lambda n: [l[6:].split(" : ", 1)[1][:200] for l in essais if l.startswith(f"VERT  pièce {n} :")]
P = [
 {"nom": "Fraîcheur des contrôles réseau", "version": 1, "conclusion": "", "regle": "Reçoit la carte signée de chaque phare et le dernier bloc Bitcoin lu chez deux sources. Rend, pour chaque phare : frais, périmé, avance, faux ou muet. L'heure de l'appareil du joueur ne sert jamais. Sans aucune source Bitcoin, aucune conclusion. Bitcoin admet deux heures d'erreur sur l'heure d'un bloc, d'où la marge. canon, verifier et identifiant viennent du programme : forme canonique, signature Ed25519, empreinte de clé.", "essais": fait(3), "code": commun + "\n" + bout("export async function controlerFraicheur", "// sceaux :")},
 {"nom": "Hauteur Bitcoin des sceaux", "version": 1, "conclusion": "", "regle": "Reçoit le dernier sceau signé de chaque phare et l'heure du même bloc chez deux sources. Rend : juste, sans bloc car posé hors ligne, attente, inconnu, écart, désaccord, faux ou muet. Une source muette est nommée. Un écart se voit, il ne bloque jamais un sceau. Un sceau est attendu entre deux heures avant et trois heures après l'heure de son bloc.", "essais": fait(4), "code": commun + "\n" + bout("export async function controlerHauteurs", None)}]
E = json.load(open(sys.argv[2], encoding="utf-8"))["fil"]   # le relevé public : pour ranger chaque avis sous la conclusion qui a décidé la pièce
for p, m in zip(P, ("fraîcheur des contr", "hauteur Bitcoin")): p["conclusion"] = next((f["e"] for f in E if f["quoi"].startswith("Conclusion : ") and m in f["quoi"]), "")
json.dump({"pieces": P}, open(os.path.dirname(os.path.abspath(__file__)) + "/chantiers.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
for p in P: print(p["nom"], len(p["regle"]), len(p["code"]), len(p["essais"]), p["conclusion"][:12])
