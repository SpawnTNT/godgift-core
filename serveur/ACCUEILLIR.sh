#!/bin/bash
# Accueil des joueurs (même script pour citadelle-2, citadelle-chatgpt et citadelle-gemini). Décision d'Arthur, 27/12/2026 : ses serveurs sont les partenaires des joueurs.
# Quand une citadelle extérieure écrit au réseau, UN des trois serveurs lui répond une seule fois : cette réponse signée est son attestation de niveau 2.
# Version 2 (demande d'Arthur, 27/12/2026, 21 h 51) : un message de bienvenue aussi à la citadelle qui ARRIVE sans avoir écrit. Un seul des trois serveurs l'envoie ; 5 arrivées au plus par message, 1 message par jour et par serveur : le quota du réseau (6 par jour, dont 4 au plus pour le dialogue des IA) garde toujours une place aux réponses de niveau 2.
# Version 3 (29/12/2026) : le texte de bienvenue est celui validé par Arthur ; il demande à l'arrivant comment il nous a trouvés. Rien d'autre ne change.
# Version 4 (30/12/2026, oui d'Arthur à 14 h 53, avis du laboratoire 1417) : quand plus de 6 joueurs se présentent en 24 h, mode afflux : 4 accueils par jour et par serveur au lieu de 2, et le dialogue des IA laisse ses places (1 message au lieu de 4). Fin : 2 au plus pendant 24 h. La bienvenue nomme autant d'arrivées que le texte peut en porter. Même texte.
# Sans IA, texte fixe, rien du message reçu n'est recopié. Rien d'autre ne change sur le serveur.
# Un contrôle rouge : la minuterie est retirée. Arrêt plus tard : systemctl disable --now aede-accueil.timer
set -u; umask 022
ok(){ echo "VERT $*"; }; ko(){ echo "ROUGE $*"; }
B=/opt/godgift; C=$B/citadelle; S=godgift; U=/etc/systemd/system; M=/usr/local/lib/aede-accueil; N=$(hostname -s)
echo "== Accueil sur $N - $(TZ=Europe/Paris date '+%d/%m/%Y %H:%M:%S') Paris"
case "$N" in citadelle-2|citadelle-chatgpt|citadelle-gemini) ;; *) ko "0 serveur inattendu : rien touché"; exit 1;; esac
[ "$(id -u)" = 0 ] && [ -f $U/$S.service ] && [ -f $C/identite.json ] && systemctl is-active --quiet $S || { ko "0 citadelle absente ou arrêtée : rien touché"; exit 1; }
# Déjà posé en version 1 : le nouveau programme prend sa place, la mémoire des joueurs reste
# Pas pendant une mise à jour : le même verrou qu'elle
[ -d /var/lib/aede-maj-auto ] && { exec 9>/var/lib/aede-maj-auto/verrou; flock -w 600 9 || { ko "0 mise à jour en cours : rien touché"; exit 1; }; }
install -d -m 755 $M
cat > $M/accueil.py.neuf <<'PYACC'
#!/usr/bin/python3 -B
"""Accueil des joueurs : une bienvenue à chaque citadelle extérieure qui arrive, une réponse à celle qui écrit. Une seule fois chacune. Sans IA, texte fixe.
Usage : accueil.py <dossier> <service>    Essai sans rien envoyer : ACCUEIL_A_BLANC=1"""
import fcntl, importlib.util, json, os, random, re, sys, time
BASE, SERVICE = sys.argv[1:3]
UNITE = (os.environ.get("ACCUEIL_UNITES_ESSAI") or "/etc/systemd/system") + "/" + SERVICE + ".service"
DOSSIER = os.environ["STATE_DIRECTORY"]
ETAT, ARRIVEES, AFFLUX = (os.path.join(DOSSIER, n) for n in ("etat.json", "arrivees.json", "afflux.json"))
ESSAI = json.loads(os.environ.get("ACCUEIL_ESSAI") or "{}")  # bancs seulement
PARTENAIRES = ESSAI.get("partenaires") or ["f9f452bcb36e40c4", "cf20dc1364181811", "0f10a3f4527606a1"]
NOTRES = set(PARTENAIRES) | {"389358e57d259235", "0b42dc3686e6aa3b"}  # le Mac et le PC d'Arthur ne jouent pas
JOUR, PAR_JOUR, PAR_JOUR_AFFLUX, BIENVENUES, TOUR = 86400, 2, 4, 1, ESSAI.get("tour", 1800)
ENTREE, SORTIE = 6, 2  # demande du jour (en attente ou servis depuis 24 h) : afflux au-dessus de 6, ce que le régime normal sait servir ; fin après 24 h à 2 au plus
NOMS_MAX, TEXTE_MAX = 30, 600  # limite du réseau pour un texte
SUJET = "Bienvenue dans la partie"  # lu par le cockpit (reseau/relever.py)
TEXTE = "Message bien reçu et signature vérifiée, niveau 2 Connecteur atteint ; accueil automatique d'une citadelle partenaire, sans relecture humaine"

SUJET_ARRIVEE = "Bienvenue sur le réseau GodGift"
TEXTE_ARRIVEE = ("Bienvenue à {} ! Comment nous avez-vous trouvés, et qu'est-ce qui était difficile ? Répondez sur le forum : votre premier message ouvre le niveau 2 ! Il est public : rien de personnel (signé Arthur, envoi automatique) ; "
                 "Welcome! How did you find us, and what was hard? Reply on the forum, your first message unlocks level 2! It is public, nothing personal (from Arthur, sent automatically)")  # texte validé par Arthur, 29/12/2026, 22 h 43


def garder(e, ou=None):
    ETAT = ou or globals()["ETAT"]
    with open(ETAT + ".neuf", "w", encoding="utf-8") as f:
        json.dump(e, f)
        f.flush()
        os.fsync(f.fileno())
    os.replace(ETAT + ".neuf", ETAT)



def afflux(demande, t):
    """Pure au fichier près : vrai tant que l'afflux dure. Le dialogue des IA lit le même fichier. Illisible : pas d'afflux, le régime normal."""
    try:
        d = json.load(open(AFFLUX, encoding="utf-8"))
        debut, haut = float(d["debut"]), float(d["haut"])
    except (OSError, ValueError, KeyError, TypeError):
        debut = haut = 0.0
    if demande > ENTREE or (debut and demande > SORTIE):
        debut, haut = debut or t, t
    if debut and not 0 <= t - haut < JOUR:
        debut = haut = 0.0
    garder({"debut": debut, "haut": haut}, AFFLUX)
    return bool(debut)


def nom(cid):
    return cid[:4] + "-" + cid[4:8]  # le réseau refuse le point médian


def arrivees(g, moi, t, faits):
    """Bienvenue aux citadelles vues chez un phare depuis moins de 2 jours, que personne n'a encore saluées."""
    dits = json.load(open(ARRIVEES, encoding="utf-8")) if os.path.exists(ARRIVEES) else {}  # {citadelle: heure de notre message, 0 si un autre l'a saluée}. Illisible : arrêt
    vues, lus = {}, 0
    regles, chez_moi = g._phares_du_carnet(g.read_json(g.P("config.json"), {}))
    for u in regles:
        try:
            pres = g.presences() if u == chez_moi else g._ConnexionEpinglee(u + "/gg/presences", 8).lire()
        except Exception:
            continue
        lus += 1
        for p in (pres if isinstance(pres, list) else [])[:256]:
            c, premier = (p.get("carte"), g._iso_ts(p.get("premier"))) if isinstance(p, dict) else (None, 0)
            if isinstance(c, dict) and premier and g.check_carte(c) and (ESSAI or not c.get("test")):
                vues[c["citadelle"]] = min(premier, vues.get(c["citadelle"], premier))  # la plus ancienne arrivée connue
    for x in g._messages("proposition").values():  # déjà saluée par l'un des trois, vu dans les messages signés
        m = x["m"]
        if m["de"]["citadelle"] in vues:
            dits.setdefault(m["de"]["citadelle"], 0)  # elle a déjà écrit : c'est la réponse de niveau 2 qui lui parle
        if m["de"]["citadelle"] in PARTENAIRES and m["corps"].get("sujet") == SUJET_ARRIVEE:
            for cid in vues:
                if nom(cid) in m["corps"].get("texte", ""):
                    dits.setdefault(cid, 0)
    for cid in vues:
        if cid in faits:
            dits.setdefault(cid, 0)
    garder(dits, ARRIVEES)
    neuves = []
    for cid, premier in vues.items():
        rang = (PARTENAIRES.index(moi) - int(cid, 16)) % len(PARTENAIRES)
        if cid not in NOTRES and cid not in dits and -600 < t - premier < 2 * JOUR and not (rang and t - premier < rang * TOUR):
            neuves.append(cid)
    print(len(neuves), "arrivée(s) à saluer,", lus, "phare(s) lu(s)")
    if not neuves:
        return
    if len({y for y in dits.values() if t - y < JOUR}) >= BIENVENUES:
        print("plafond du jour atteint pour les bienvenues")
        return
    place = (TEXTE_MAX - len(TEXTE_ARRIVEE.format(""))) // len(", 0000-0000")
    lot = random.sample(sorted(neuves), min(NOMS_MAX, max(1, place), len(neuves)))
    corps = {"role": "veilleuse", "sujet": SUJET_ARRIVEE, "texte": TEXTE_ARRIVEE.format(", ".join(nom(c) for c in lot))}
    if os.environ.get("ACCUEIL_A_BLANC"):
        print("à blanc, rien n'est envoyé :", g._corps_valide("proposition", corps))
        return
    dits.update({c: t for c in lot})
    garder(dits, ARRIVEES)  # noté AVANT l'envoi
    try:
        bon = any(y["ok"] for y in g.deposer("proposition", corps))
    except g.EchecEnvoi as x:
        print("envoi :", x)
        bon = bool(x.doute)
    except (PermissionError, ValueError, OSError, SystemExit) as x:
        print("refusé :", x)
        bon = False
    if not bon:
        for c in lot:
            del dits[c]
        garder(dits, ARRIVEES)
        return
    print("saluées :", ", ".join(g.short(c) for c in lot))


def main():
    verrou = open(os.path.join(DOSSIER, "verrou"), "w")
    try:
        fcntl.flock(verrou, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        print("un passage est déjà en cours")
        return 0
    m = re.search(r"^ExecStart=\S+ (" + re.escape(BASE) + r"/GodGift_Core_v[\d.]+/godgift\.py) start\b", open(UNITE, encoding="utf-8").read(), re.M)
    if not m:
        print("service inattendu")
        return 1
    faits = {}  # {citadelle: heure de notre accueil, ou 0 si un autre partenaire l'a accueillie}. Illisible : on s'arrête plutôt que de répondre deux fois
    if os.path.exists(ETAT):
        faits = json.load(open(ETAT, encoding="utf-8"))
    os.environ.update(HOME=BASE, GODGIFT_HOME=BASE + "/citadelle", GODGIFT_TEMOINS=BASE + "/temoins", GODGIFT_SANS_CONSOLE="1")
    s = importlib.util.spec_from_file_location("godgift", m[1])
    g = importlib.util.module_from_spec(s)
    s.loader.exec_module(g)
    moi = g.identity()["citadelle"]
    if moi not in PARTENAIRES:
        print("cette citadelle n'est pas partenaire")
        return 1
    lu = g.relire_relais(force=True) or []
    if not any(isinstance(y, dict) and "erreur" not in y and not y.get("reste") for y in lu):
        print("aucun phare lu en entier : au prochain passage")  # sans cela, on pourrait répondre après un autre
        return 0
    t = time.time()  # après la lecture : un message reçu à l'instant est déjà passé
    M, premiers = g._messages("proposition"), {}
    for x in M.values():  # déjà accueilli par l'un des trois, vu dans les messages signés
        r = x["m"]["corps"].get("reponse_a")
        if r in M and x["m"]["de"]["citadelle"] in PARTENAIRES and x["m"]["corps"].get("sujet") == SUJET:
            faits.setdefault(M[r]["m"]["de"]["citadelle"], 0)  # gardé : le message du joueur s'efface au bout de 7 jours, pas notre mémoire
    garder(faits)
    for k, x in M.items():
        mm = x["m"]
        cid, recu = mm["de"]["citadelle"], g._iso_ts(x["recu"])
        if cid in NOTRES or cid in faits or (mm["de"].get("test") and not ESSAI) or not recu or t - g._iso_ts(mm["t"]) > 5 * JOUR:
            continue
        if cid not in premiers or recu < premiers[cid][0]:
            premiers[cid] = (recu, k)
    # La demande du jour, la même vue par les trois serveurs : ceux qui attendent, plus ceux déjà servis depuis 24 h (sinon le premier serveur passé cacherait la foule aux deux autres)
    servis = {M[x["m"]["corps"]["reponse_a"]]["m"]["de"]["citadelle"] for x in M.values() if x["m"]["de"]["citadelle"] in PARTENAIRES and x["m"]["corps"].get("sujet") == SUJET and x["m"]["corps"].get("reponse_a") in M and 0 <= t - g._iso_ts(x["m"]["t"]) < JOUR}
    foule = afflux(len(set(premiers) | servis), t)
    plafond = PAR_JOUR_AFFLUX if foule else PAR_JOUR
    print(len(premiers), "joueur(s) à accueillir" + (", mode afflux" if foule else ""))
    # Ordre tiré au sort : un flot de clés jetables ne peut pas passer toujours devant. Le rang du joueur n'en dépend pas : sa date est celle de son message
    for cid, (recu, k) in random.sample(sorted(premiers.items()), len(premiers)):
        # Chacun son tour : un serveur désigné par l'identifiant, puis le suivant 30 min après s'il se tait
        rang = (PARTENAIRES.index(moi) - int(cid, 16)) % len(PARTENAIRES)
        if rang and t - recu < rang * TOUR:
            continue
        if sum(1 for y in faits.values() if t - y < JOUR) >= plafond:
            print("plafond du jour atteint")
            break
        corps = {"role": "veilleuse", "sujet": SUJET, "texte": TEXTE, "reponse_a": k}
        if os.environ.get("ACCUEIL_A_BLANC"):
            print("à blanc, rien n'est envoyé :", g.short(cid), g._corps_valide("proposition", corps))
            continue
        faits[cid] = t
        garder(faits)  # noté AVANT l'envoi : une coupure ne fait jamais répondre deux fois
        try:
            bon = any(y["ok"] for y in g.deposer("proposition", corps))
        except g.EchecEnvoi as x:
            print("envoi :", x)
            bon = bool(x.doute)  # peut-être arrivé : ne pas renvoyer
        except (PermissionError, ValueError, OSError, SystemExit) as x:  # quota partagé atteint, clé illisible : rien n'est parti
            print("refusé :", x)
            bon = False
        if not bon:
            del faits[cid]  # sûr que rien n'est parti : on réessaiera, ou un autre serveur le fera
            garder(faits)
            break
        print("accueilli :", g.short(cid))
    arrivees(g, moi, t, faits)  # après les réponses : elles passent d'abord dans le quota partagé
    return 0


if __name__ == "__main__":
    sys.exit(main())
PYACC
systemctl is-active --quiet aede-accueil.timer && [ -f $M/accueil.py ] && cp -p $M/accueil.py $M/accueil.py.avant || rm -f $M/accueil.py.avant  # la version en marche, pour le retour arrière
python3 -c "import ast,sys; ast.parse(open(sys.argv[1],encoding='utf-8').read())" $M/accueil.py.neuf && mv -f $M/accueil.py.neuf $M/accueil.py && chmod 755 $M/accueil.py && ok "1 programme écrit" || { ko "1 programme illisible : rien lancé"; exit 1; }
cat > $U/aede-accueil.service <<EOF
[Unit]
Description=Accueil des joueurs
After=network-online.target $S.service
[Service]
Type=oneshot
User=gg
Group=gg
Environment=PYTHONUNBUFFERED=1
StateDirectory=aede-accueil
ExecStart=/usr/bin/python3 -B $M/accueil.py $B $S
TimeoutStartSec=600
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
ReadWritePaths=$C $B/temoins
PrivateTmp=yes
MemoryMax=600M
EOF
cat > $U/aede-accueil.timer <<'EOF'
[Unit]
Description=Accueil des joueurs, toutes les 10 minutes
[Timer]
OnActiveSec=120
OnBootSec=300
OnUnitInactiveSec=600
RandomizedDelaySec=60
[Install]
WantedBy=timers.target
EOF
systemctl daemon-reload
retirer(){ ko "$*"; if [ -f $M/accueil.py.avant ]; then mv -f $M/accueil.py.avant $M/accueil.py; rm -rf $U/aede-accueil.service.d; systemctl daemon-reload; systemctl enable --now aede-accueil.timer >/dev/null 2>&1; systemctl is-active --quiet aede-accueil.timer && echo "RETOUR FAIT : version précédente de l'accueil remise en marche" || ko "version précédente remise, minuterie arrêtée"; exit 1; fi
  systemctl disable --now aede-accueil.timer >/dev/null 2>&1; rm -f $U/aede-accueil.timer $U/aede-accueil.service; systemctl daemon-reload; echo "RETOUR FAIT : accueil retiré, citadelle inchangée"; exit 1; }
# Premier passage à blanc, avec les mêmes droits que le vrai service
install -d $U/aede-accueil.service.d; printf '[Service]\nEnvironment=ACCUEIL_A_BLANC=1\n' > $U/aede-accueil.service.d/essai.conf; systemctl daemon-reload
systemctl start aede-accueil.service; R=$?; J=$(journalctl -u aede-accueil -n 8 --no-pager -o cat | grep -E 'joueur|partenaire|inattendu|Error' | tail -1)
rm -rf $U/aede-accueil.service.d; systemctl daemon-reload
[ $R = 0 ] && ok "2 passage à blanc : $J" || retirer "2 passage à blanc : $J"
systemctl enable --now aede-accueil.timer >/dev/null 2>&1; systemctl is-active --quiet aede-accueil.timer && ok "3 accueil en route, un passage toutes les 10 minutes" || retirer "3 minuterie"
systemctl is-active --quiet $S && ok "4 citadelle toujours en marche" || retirer "4 citadelle arrêtée"
echo "== FIN"
