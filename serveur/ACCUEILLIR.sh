#!/bin/bash
# Accueil des joueurs (même script pour citadelle-2, citadelle-chatgpt et citadelle-gemini). Décision d'Arthur, 27/12/2026 : ses serveurs sont les partenaires des joueurs.
# Quand une citadelle extérieure écrit au réseau, UN des trois serveurs lui répond une seule fois : cette réponse signée est son attestation de niveau 2.
# Version 2 (demande d'Arthur, 27/12/2026, 21 h 51) : un message de bienvenue aussi à la citadelle qui ARRIVE sans avoir écrit. Un seul des trois serveurs l'envoie ; 5 arrivées au plus par message, 1 message par jour et par serveur : le quota du réseau (6 par jour, dont 4 au plus pour le dialogue des IA) garde toujours une place aux réponses de niveau 2.
# Version 3 (29/12/2026) : le texte de bienvenue est celui validé par Arthur ; il demande à l'arrivant comment il nous a trouvés. Rien d'autre ne change.
# Version 4 (30/12/2026, oui d'Arthur à 14 h 53, avis du laboratoire 1417) : quand plus de 6 joueurs se présentent en 24 h, mode afflux : 4 accueils par jour et par serveur au lieu de 2, et le dialogue des IA laisse ses places (1 message au lieu de 4). Fin : 2 au plus pendant 24 h. La bienvenue nomme autant d'arrivées que le texte peut en porter. Même texte.
# Version 5 (31/12/2026, demande d'Arthur du 30/12 à 23 h 11 : « dès l'arrivée, un super accompagnement » ; relevé du 30/12 : les joueurs restent 1 à 4 minutes, nos bienvenues
# arrivaient 32 à 57 minutes après eux) : un passage toutes les 30 secondes environ au lieu de 10 minutes. Tant qu'il lui reste une place ce jour-là, le serveur désigné répond
# à son premier passage ; s'il se tait, le suivant répond 75 secondes après, le troisième à 150 secondes (30 et 60 minutes avant).
# Juste avant chaque envoi, le serveur relit le réseau et se tait si un autre vient de répondre. Il reste une fenêtre courte (le temps de lire puis d'envoyer : une seconde environ,
# davantage si un phare est en panne) où deux serveurs en droit au même instant répondent tous les deux : rare, et sans autre effet qu'un message en double.
# Après un envoi refusé (quota du jour atteint, phare qui refuse ou injoignable), le serveur n'envoie plus rien pendant 10 minutes : il ne frappe pas au phare à chaque passage.
# Quand le programme en service admet 50 envois par jour ET qu'aucun des deux autres serveurs n'a parlé depuis 24 h sous une version d'avant la 0.2.38 : 3 bienvenues et 3 accueils
# par jour et par serveur, au lieu de 1 et 2. Les arrivées ne sont plus regroupées par tranches de 10 minutes : chacune prend une bienvenue, dans la limite du jour ; celles qui
# restent sont saluées ensemble quand une place se libère. Les textes ne changent pas.
# Sans IA, texte fixe, rien du message reçu n'est recopié. Rien d'autre ne change sur le serveur.
# Un contrôle rouge : la version d'avant et sa minuterie sont remises ; s'il n'y en avait pas, l'accueil est retiré. Arrêt plus tard : systemctl disable --now aede-accueil.timer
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
ETAT, ARRIVEES, AFFLUX, REFUS = (os.path.join(DOSSIER, n) for n in ("etat.json", "arrivees.json", "afflux.json", "refus.json"))
ESSAI = json.loads(os.environ.get("ACCUEIL_ESSAI") or "{}")  # bancs seulement
PARTENAIRES = ESSAI.get("partenaires") or ["f9f452bcb36e40c4", "cf20dc1364181811", "0f10a3f4527606a1"]
NOTRES = set(PARTENAIRES) | {"389358e57d259235", "0b42dc3686e6aa3b", "2bd64ec89341b5b0"}  # le serveur de Mistral n'est pas un joueur ; le Mac et le PC d'Arthur ne jouent pas
JOUR, TOUR, PAUSE_REFUS = 86400, ESSAI.get("tour", 75), ESSAI.get("pause_refus", 600)  # v5 : le suivant prend le relais 75 s après (30 min avant) ; 10 min sans envoi après un refus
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


def vtuple(v):
    """Pure : « 0.2.38-candidat » donne (0, 2, 38) ; illisible : (0, 0, 0)."""
    m = re.match(r"(\d+)\.(\d+)\.(\d+)", str(v or ""))
    return tuple(int(x) for x in m.groups()) if m else (0, 0, 0)


def places(admis, autres):
    """Pure : (accueils par jour et par serveur, les mêmes pendant un afflux, bienvenues par jour). autres : la version sous laquelle chacun des deux autres serveurs
    a parlé en dernier depuis 24 h. 3, 4 et 3 (pris sur les 8 places que le dialogue des IA garde chaque jour aux joueurs) seulement si le programme d'ici admet 50 envois
    par jour ET si aucun autre n'en est resté à une version d'avant la 0.2.38 : son programme ne garderait pas nos messages au-delà du sixième de la journée, et il
    répondrait une deuxième fois. Sinon 2, 4 et 1, comme avant."""
    return (3, 4, 3) if int(admis) >= 50 and all(vtuple(v) >= (0, 2, 38) for v in autres) else (2, 4, 1)


def en_pause(t):
    """Vrai pendant les 10 minutes qui suivent un envoi refusé. Fichier absent ou illisible : pas de pause."""
    try:
        return 0 <= t - float(json.load(open(REFUS, encoding="utf-8"))["t"]) < PAUSE_REFUS
    except (OSError, ValueError, KeyError, TypeError):
        return False


def nom(cid):
    return cid[:4] + "-" + cid[4:8]  # le réseau refuse le point médian


def lire_reseau(g):
    """Relit les phares. Faux si aucun n'a été lu en entier : sans cela, on pourrait répondre après un autre."""
    lu = g.relire_relais(force=True) or []
    return any(isinstance(y, dict) and "erreur" not in y and not y.get("reste") for y in lu)


def accueillis(g):
    """Les joueurs déjà accueillis par l'un des trois, lus dans les messages signés."""
    M = g._messages("proposition")
    return {M[x["m"]["corps"]["reponse_a"]]["m"]["de"]["citadelle"] for x in M.values()
            if x["m"]["de"]["citadelle"] in PARTENAIRES and x["m"]["corps"].get("sujet") == SUJET and x["m"]["corps"].get("reponse_a") in M}


def saluees(g, vues):
    """Parmi ces citadelles, celles à qui l'on ne doit plus de bienvenue : déjà nommées par l'un des trois, ou qui ont déjà écrit (la réponse de niveau 2 leur parle)."""
    d = set()
    for x in g._messages("proposition").values():
        m = x["m"]
        if m["de"]["citadelle"] in vues:
            d.add(m["de"]["citadelle"])
        if m["de"]["citadelle"] in PARTENAIRES and m["corps"].get("sujet") == SUJET_ARRIVEE:
            d.update(cid for cid in vues if nom(cid) in m["corps"].get("texte", ""))
    return d


def arrivees(g, moi, t, faits, bienvenues):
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
    for cid in saluees(g, vues):  # déjà saluée par l'un des trois, ou elle a déjà écrit : vu dans les messages signés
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
    if len({y for y in dits.values() if t - y < JOUR}) >= bienvenues:
        print("plafond du jour atteint pour les bienvenues")
        return
    place = (TEXTE_MAX - len(TEXTE_ARRIVEE.format(""))) // len(", 0000-0000")
    if not os.environ.get("ACCUEIL_A_BLANC"):
        time.sleep(ESSAI.get("pause", 0))  # bancs seulement : le temps qu'un autre serveur réponde
        if not lire_reseau(g):  # v5 : toujours relire juste avant d'envoyer ; un autre serveur a pu saluer pendant ce passage
            print("réseau non relu avant la bienvenue : au prochain passage")
            return
        for cid in saluees(g, neuves):
            dits.setdefault(cid, 0)
        garder(dits, ARRIVEES)
        neuves = [c for c in neuves if c not in dits]
        if not neuves:
            print("un autre serveur vient de saluer")
            return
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
        garder({"t": time.time()}, REFUS)  # v5 : 10 minutes sans rien envoyer, au lieu de frapper au phare à chaque passage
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
    if en_pause(time.time()):
        print("pause de 10 minutes après un envoi refusé")
        return 0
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
    if not lire_reseau(g):
        print("aucun phare lu en entier : au prochain passage")
        return 0
    t = time.time()  # après la lecture : un message reçu à l'instant est déjà passé
    vers = {}  # la version sous laquelle chacun des deux autres serveurs a parlé en dernier depuis 24 h
    for x in g._messages("proposition").values():
        c, tm = x["m"]["de"]["citadelle"], g._iso_ts(x["m"].get("t")) or 0
        if c in PARTENAIRES and c != moi and t - JOUR < tm < t + 700 and tm > vers.get(c, (0,))[0]:
            vers[c] = (tm, x["m"]["de"].get("version"))
    par_jour, par_jour_afflux, bienvenues = places(g.QUOTA_JOUR.get("proposition", 6), [v for _, v in vers.values()])
    M, premiers = g._messages("proposition"), {}
    for cid in accueillis(g):  # déjà accueilli par l'un des trois, vu dans les messages signés
        faits.setdefault(cid, 0)  # gardé : le message du joueur s'efface au bout de 7 jours, pas notre mémoire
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
    plafond = par_jour_afflux if foule else par_jour
    print(len(premiers), "joueur(s) à accueillir" + (", mode afflux" if foule else ""))
    # Ordre tiré au sort : un flot de clés jetables ne peut pas passer toujours devant. Le rang du joueur n'en dépend pas : sa date est celle de son message
    for cid, (recu, k) in random.sample(sorted(premiers.items()), len(premiers)):
        # Chacun son tour : un serveur désigné par l'identifiant, puis le suivant 75 s après s'il se tait (30 min avant la v5)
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
        time.sleep(ESSAI.get("pause", 0))  # bancs seulement : le temps qu'un autre serveur réponde
        if not lire_reseau(g):  # v5 : toujours relire juste avant d'envoyer ; un autre serveur a pu répondre pendant ce passage
            print("réseau non relu avant de répondre : au prochain passage")
            return 0
        for c in accueillis(g):
            faits.setdefault(c, 0)
        garder(faits)
        if cid in faits:
            print("un autre serveur vient de répondre à", g.short(cid))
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
            garder({"t": time.time()}, REFUS)  # v5 : 10 minutes sans rien envoyer ; pas de bienvenue non plus dans ce passage
            return 0
        print("accueilli :", g.short(cid))
    arrivees(g, moi, t, faits, bienvenues)  # après les réponses : elles passent d'abord dans le quota partagé
    return 0


if __name__ == "__main__":
    sys.exit(main())
PYACC
EN_MARCHE=non; systemctl is-active --quiet aede-accueil.timer && EN_MARCHE=oui
[ $EN_MARCHE = oui ] && [ -f $M/accueil.py ] && cp -p $M/accueil.py $M/accueil.py.avant || rm -f $M/accueil.py.avant  # la version en marche, pour le retour arrière
[ -f $M/accueil.py.avant ] && [ -f $U/aede-accueil.timer ] && cp -p $U/aede-accueil.timer $M/minuterie.avant || rm -f $M/minuterie.avant  # v5 : sa minuterie aussi (10 minutes avant, 30 secondes maintenant)
# v5 : aucun passage pendant la pose (toutes les 30 s, il tomberait dedans ou serait pris pour le passage à blanc) : minuterie arrêtée, passage en cours attendu une minute au plus
systemctl stop aede-accueil.timer >/dev/null 2>&1; for i in $(seq 60); do [ "$(systemctl is-active aede-accueil.service 2>/dev/null)" = activating ] || break; sleep 1; done
python3 -c "import ast,sys; ast.parse(open(sys.argv[1],encoding='utf-8').read())" $M/accueil.py.neuf && mv -f $M/accueil.py.neuf $M/accueil.py && chmod 755 $M/accueil.py && ok "1 programme écrit" || { ko "1 programme illisible : rien lancé"; [ $EN_MARCHE = oui ] && systemctl start aede-accueil.timer >/dev/null 2>&1; exit 1; }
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
Description=Accueil des joueurs, toutes les 30 secondes
[Timer]
OnActiveSec=60
OnBootSec=300
OnUnitInactiveSec=25
RandomizedDelaySec=5
AccuracySec=1s
[Install]
WantedBy=timers.target
EOF
systemctl daemon-reload
retirer(){ ko "$*"; if [ -f $M/accueil.py.avant ]; then mv -f $M/accueil.py.avant $M/accueil.py; [ -f $M/minuterie.avant ] && mv -f $M/minuterie.avant $U/aede-accueil.timer; rm -rf $U/aede-accueil.service.d; systemctl daemon-reload; systemctl enable aede-accueil.timer >/dev/null 2>&1; systemctl restart aede-accueil.timer; systemctl is-active --quiet aede-accueil.timer && echo "RETOUR FAIT : version précédente de l'accueil remise en marche" || ko "version précédente remise, minuterie arrêtée"; exit 1; fi
  systemctl disable --now aede-accueil.timer >/dev/null 2>&1; rm -f $U/aede-accueil.timer $U/aede-accueil.service; systemctl daemon-reload; echo "RETOUR FAIT : accueil retiré, citadelle inchangée"; exit 1; }
# Premier passage à blanc, avec les mêmes droits que le vrai service
install -d $U/aede-accueil.service.d; printf '[Service]\nEnvironment=ACCUEIL_A_BLANC=1\n' > $U/aede-accueil.service.d/essai.conf; systemctl daemon-reload
systemctl start aede-accueil.service; R=$?; J=$(journalctl -u aede-accueil -n 8 --no-pager -o cat | grep -E 'joueur|partenaire|inattendu|Error' | tail -1)
rm -rf $U/aede-accueil.service.d; systemctl daemon-reload
[ $R = 0 ] && ok "2 passage à blanc : $J" || retirer "2 passage à blanc : $J"
systemctl enable aede-accueil.timer >/dev/null 2>&1; systemctl restart aede-accueil.timer; systemctl is-active --quiet aede-accueil.timer && ok "3 accueil en route, un passage toutes les 30 secondes" || retirer "3 minuterie"  # restart : la minuterie déjà en marche prend le nouveau rythme tout de suite
systemctl is-active --quiet $S && ok "4 citadelle toujours en marche" || retirer "4 citadelle arrêtée"
echo "== FIN"
