#!/bin/bash
# Citadelle GodGift Core permanente et autonome. Même script pour un serveur neuf (cloud-init, en root) et pour citadelle-2 (déjà installée).
# Elle s'annonce au phare, se met à jour seule sur la signature d'Arthur, et participe au contrôle croisé : un compte rendu signé par jour, et une
# réponse à textes fixes aux comptes rendus des autres (4 par jour au plus). Aucune IA, aucun secret, aucune porte ouverte sauf SSH.
# Le nom vient du serveur : citadelle-…    Arrêt des échanges : systemctl disable --now aede-echange-auto.timer
set -u; umask 022; exec > >(tee /var/log/citadelle-permanente.log) 2>&1
ok(){ echo "VERT $*"; }; ko(){ echo "ROUGE $*"; }
B=/opt/godgift; C=$B/citadelle; S=godgift; U=/etc/systemd/system; N=$(hostname -s)
[ "$(id -u)" = 0 ] && [[ "$N" =~ ^citadelle-[a-z0-9-]{1,20}$ ]] && [ ! -f $U/godgift-phare.service ] || { ko "0 nom de serveur attendu : citadelle-quelque-chose (ici : $N). ARRÊT, rien touché"; exit 1; }
ESSAI=; [ -f /etc/aede-essai ] && ESSAI=1  # machine de banc : citadelle déclarée « essai », aucun message envoyé
echo "== $N - $(TZ=Europe/Paris date '+%d/%m/%Y %H:%M:%S') Paris"
if [ ! -f $U/$S.service ]; then
  V=0.2.31; P=$B/GodGift_Core_v$V; H=83389b8dd9e7bb605f0dd83c7f1a6496f8eabf7c93e30f5889ad905017c749c5
  export DEBIAN_FRONTEND=noninteractive; apt-get update -q >/dev/null; apt-get install -y -q python3 openssh-client curl sudo ufw unattended-upgrades >/dev/null && ok "1 outils"
  ufw allow 22/tcp >/dev/null; ufw --force enable >/dev/null && ok "2 pare-feu : SSH seulement"
  id gg >/dev/null 2>&1 || useradd --system --home-dir $B --create-home --shell /usr/sbin/nologin gg
  install -d -o root -g root -m 755 $B; install -d -o gg -g gg -m 700 $C $B/temoins
  T=$(mktemp -d); curl -fsS --retry 5 --max-time 120 -o $T/a.tgz https://www.angedeleau.com/telecharger/GodGift_Core_v${V}_mac_linux.tar.gz
  [ "$(sha256sum $T/a.tgz | cut -d' ' -f1)" = $H ] && ok "3 archive v$V conforme" || { ko "3 archive : ARRÊT"; exit 1; }
  [ -d $P ] || tar xzf $T/a.tgz -C $B --no-same-owner; chown -R root:root $P; chmod -R a+rX,go-w $P
  G(){ (cd / && sudo -u gg env HOME=$B GODGIFT_HOME=$C GODGIFT_TEMOINS=$B/temoins GODGIFT_SANS_CONSOLE=1 python3 -B $P/godgift.py "$@"); }
  if [ ! -f $C/identite.json ]; then  # phrase de la clé humaine : tirée au hasard, utilisée une fois, jamais écrite
    if [ -n "$ESSAI" ]; then printf 'NON\nNON\n' | G install --test >/dev/null 2>&1
    else X=$(head -c 32 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 32); printf '%s\n%s\nNON\n' "$X" "$X" | G install --oui >/dev/null 2>&1; unset X; fi; fi
  [ -f $C/identite.json ] && ok "4 citadelle $(python3 -c "import json;i=json.load(open('$C/identite.json'))['citadelle'];print(i[:4]+'·'+i[4:8])")" || { ko "4 installation : ARRÊT"; exit 1; }
  G annoncer on | tail -1 | cut -c1-120
  cat > $U/$S.service <<EOF
[Unit]
Description=GodGift Core v$V - $N
After=network-online.target
Wants=network-online.target
[Service]
User=gg
Group=gg
Environment=HOME=$B GODGIFT_HOME=$C GODGIFT_TEMOINS=$B/temoins GODGIFT_SANS_CONSOLE=1 GODGIFT_OUVRIR=0
ExecStart=/usr/bin/python3 $P/godgift.py start
Restart=always
RestartSec=5
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
ReadWritePaths=$C $B/temoins
PrivateTmp=yes
PrivateDevices=yes
ProtectKernelTunables=yes
ProtectKernelModules=yes
ProtectControlGroups=yes
RestrictSUIDSGID=yes
LockPersonality=yes
MemoryMax=400M
TasksMax=128
[Install]
WantedBy=multi-user.target
EOF
  systemctl daemon-reload; systemctl enable --now $S >/dev/null 2>&1; sleep 8; systemctl is-active --quiet $S && ok "5 service actif" || { ko "5 service : ARRÊT"; exit 1; }
  G presenter | tail -1 | cut -c1-120
fi
systemctl is-active --quiet $S && [ -f $C/identite.json ] && ok "6 $S actif" || { ko "6 $S inactif : ARRÊT"; exit 1; }
chown root:root $B; chmod 755 $B
# Mise à jour signée
L=/usr/local/lib/aede-maj-auto; install -d -m 755 $L
cat > $L/maj_auto.py <<'PYMAJ'
#!/usr/bin/python3 -I
# Mise à jour automatique d'une citadelle GodGift Core. Un seul feu vert : la SIGNATURE d'Arthur (Certum, SimplySign).
# Le site ne fait qu'annoncer. Rien n'est posé si le programme Windows de cette version n'est pas signé par SA clé, ou si un fichier diffère
# de la liste que cette signature couvre. Jamais de retour à une version plus ancienne. Si la nouvelle version ne tient pas : retour automatique.
# Usage : maj_auto.py <service> <dossier> <compte> [port]      Arrêt : systemctl disable --now aede-maj-auto.timer
import fcntl, hashlib, io, json, os, re, shutil, struct, subprocess, sys, tarfile, tempfile, time, urllib.request, zlib
from datetime import datetime

SITE = os.environ.get("MAJ_SITE_ESSAI") or "https://www.angedeleau.com"
UNITES = os.environ.get("MAJ_UNITES_ESSAI") or "/etc/systemd/system"
ETAT = os.environ.get("MAJ_ETAT_ESSAI") or "/var/lib/aede-maj-auto"
# Clé publique du certificat d'Arthur (série 0F38CDF02576DE3D25039E63D4270995). À son renouvellement : nouveau script à approuver.
N = int("bcdc8260810a81a987885cdd42cb46513e9016728f3e9175a8cf322d6ff87d02e61451953cc8ee9b3d9579c4bea0c41d2a6edbb28ac10f92d257009faa127384ddb15f674b05323218b1a6f6241e25e6cbd6e80d976b3bfa37935f7ce53ca51504e57a5a90166187f3ee9136fb4f13c0948e57c8e76785bb6fc55df082f040f2b12268c74d651ce0106ceb783d513fe879f899becad49120d416d2ed2eacfcd6382ddf434362ad46ad004c40b140dd7d955fe8eea4a5c962c0bb779552d1ac9cea52682be1b156cbf7f57f1ff30babeb9ecd699c0e6a1a94d420e4ca6917f8437d0be46016401bd42effc835d676ba578b73671791815a395ce9360252784a64dd2ff7984f05cfb745b46a5fc6a5a99c30c32c37fd18efafa140bde34d40a4cd7ae776fe3f85800db58bba008ceae136d0bf182030d0f4a5f3827db9a7fc269e3cb00a220f0ac2d166c2918d0dff827bdd02e869724ca7fc2ecc0d3982fe6d0584ffec58ac41f0006d6aa427da3ead5e5bf8a5cb20628040421fea05d39c07e128daa882ce16c316fb1d258ffe6ce7ac915aa3a781f258a38986b7ce24d7ef4078807c2a5f31ffdeece991e0606ee96e93fa8534db37c95adf48126793571bf353ffbac98e23830b7927ece1c49529a3fd3eac3214380aa27fe382b4f4c66471a4df90e8658a5342946ca23befe739a2ce890af7c2d27a06be2ab34b60049c2f", 16)
E = 65537
PREFIXE = bytes.fromhex("3031300d060960864801650304020105000420")  # DigestInfo SHA-256
FICHIERS = ["LISEZMOI.md", "LOIS.txt", "MANIFEST.sha256", "cockpit.html", "godgift.py", "installer.sh", "onboarding.html"]


class Refus(Exception):
    pass


def exiger(c, quoi):
    if not c:
        raise Refus(quoi)


def sha(b):
    return hashlib.sha256(b).hexdigest()


def lire(chemin, maxi):
    q = urllib.request.Request(SITE + chemin, headers={"User-Agent": "GodGift-Core", "Cache-Control": "no-cache"})
    with urllib.request.urlopen(q, timeout=60) as r:
        b = r.read(maxi + 1)
        n = r.headers.get("Content-Length")
    if n and n.isdigit() and len(b) < min(int(n), maxi + 1):
        raise OSError("téléchargement coupé")  # une panne n'est pas un mauvais fichier : on réessaiera
    exiger(len(b) <= maxi, "réponse trop grande")
    return b


# ---- signature Authenticode : clé d'Arthur seule, sans autorité extérieure ----
def der(b, i=0):
    """Un élément DER : (étiquette, début du contenu, fin)."""
    exiger(i + 2 <= len(b), "DER")
    t, l, i = b[i], b[i + 1], i + 2
    if l & 0x80:
        n = l & 0x7F
        exiger(1 <= n <= 4 and i + n <= len(b), "DER")
        l, i = int.from_bytes(b[i:i + n], "big"), i + n
    exiger(i + l <= len(b), "DER")
    return t, i, i + l


def enfants(b, i, f):
    out = []
    while i < f:
        t, d, g = der(b, i)
        exiger(g <= f, "DER")
        out.append((t, i, d, g))
        i = g
    return out


OID = {k: bytes.fromhex(v) for k, v in {"signedData": "2a864886f70d010702", "spc": "2b060104018237020104", "sha256": "608648016503040201",
                                       "contentType": "2a864886f70d010903", "messageDigest": "2a864886f70d010904"}.items()}


def verifier_signature(exe):
    """Vérifie l'exe ; rend les octets réellement couverts par la signature."""
    exiger(exe[:2] == b"MZ" and len(exe) > 1000, "ce n'est pas un exe")
    pe = struct.unpack_from("<I", exe, 0x3C)[0]
    exiger(pe < len(exe) - 300 and exe[pe:pe + 4] == b"PE\0\0", "ce n'est pas un exe")
    o = pe + 24
    m = struct.unpack_from("<H", exe, o)[0]
    exiger(m in (0x10B, 0x20B), "PE")
    c, d = o + 64, o + (112 if m == 0x20B else 96) + 32
    deb, taille = struct.unpack_from("<II", exe, d)
    exiger(d + 8 < deb and taille > 8 and deb + taille == len(exe), "signature absente ou suivie d'autre chose")
    couvert = exe[:c] + exe[c + 4:d] + exe[d + 8:deb]
    l, _, typ = struct.unpack_from("<IHH", exe, deb)
    exiger(typ == 2 and 8 < l <= taille and taille - l < 8, "table de signature")
    p = exe[deb + 8:deb + l]
    t, i, f = der(p)
    x = enfants(p, i, f)
    exiger(t == 0x30 and p[x[0][2]:x[0][3]] == OID["signedData"], "PKCS#7")
    _, i, f = der(p, x[1][2])
    sd = enfants(p, i, f)  # version, algorithmes, contenu, certificats…, signataires
    ci = enfants(p, sd[2][2], sd[2][3])
    exiger(p[ci[0][2]:ci[0][3]] == OID["spc"], "contenu inattendu")
    _, i, f = der(p, ci[1][2])  # SpcIndirectDataContent
    contenu = p[i:f]
    md = enfants(p, *enfants(p, i, f)[1][2:4])  # DigestInfo : algorithme, empreinte
    alg = enfants(p, md[0][2], md[0][3])
    exiger(p[alg[0][2]:alg[0][3]] == OID["sha256"] and md[1][0] == 4 and p[md[1][2]:md[1][3]] == hashlib.sha256(couvert).digest(),
           "le programme a été modifié après sa signature")
    exiger(sd[-1][0] == 0x31, "signataires")
    sg = enfants(p, sd[-1][2], sd[-1][3])
    exiger(len(sg) == 1, "un seul signataire attendu")
    s = enfants(p, sg[0][2], sg[0][3])  # version, émetteur, algorithme, attributs signés, algorithme, signature
    alg = enfants(p, s[2][2], s[2][3])
    exiger(p[alg[0][2]:alg[0][3]] == OID["sha256"] and s[3][0] == 0xA0 and s[5][0] == 4, "signataire")
    attr = {}
    for a in enfants(p, s[3][2], s[3][3]):
        k = enfants(p, a[2], a[3])
        v = enfants(p, k[1][2], k[1][3])
        nom = p[k[0][2]:k[0][3]]
        exiger(nom not in attr and len(v) == 1, "attributs")
        attr[nom] = p[v[0][2]:v[0][3]]
    exiger(attr.get(OID["contentType"]) == OID["spc"] and attr.get(OID["messageDigest"]) == hashlib.sha256(contenu).digest(), "attributs signés")
    signe = b"\x31" + p[s[3][1] + 1:s[3][3]]  # RFC 5652 : l'ensemble est signé sous l'étiquette SET
    sig, k = p[s[5][2]:s[5][3]], (N.bit_length() + 7) // 8
    exiger(len(sig) == k, "longueur de signature")
    clair = pow(int.from_bytes(sig, "big"), E, N).to_bytes(k, "big")
    fin = PREFIXE + hashlib.sha256(signe).digest()
    exiger(clair == b"\0\1" + b"\xff" * (k - 3 - len(fin)) + b"\0" + fin, "ce n'est pas la signature d'Arthur")
    return exe[:deb]


def fichier_de_l_exe(b, voulu):
    """Un fichier rangé dans l'exe PyInstaller (format CArchive), lu dans la partie signée seulement."""
    j = b.rfind(b"MEI\014\013\012\013\016")
    exiger(j > 0 and j + 88 <= len(b), "archive interne absente")
    _, lon, toc, ltoc, _, _ = struct.unpack("!8sIIII64s", b[j:j + 88])
    base = j + 88 - lon
    exiger(base > 0 and toc + ltoc <= lon, "archive interne")
    i, f, trouve = base + toc, base + toc + ltoc, []
    while i < f:
        n, pos, lc, lu, comp, _ = struct.unpack_from("!IIIIBc", b, i)
        exiger(18 < n <= f - i and pos + lc <= lon, "archive interne")
        if b[i + 18:i + n].rstrip(b"\0").decode("utf-8", "replace") == voulu:
            brut = b[base + pos:base + pos + lc]
            trouve.append(zlib.decompressobj().decompress(brut, 5_000_000) if comp else brut)
        i += n
    exiger(len(trouve) == 1, voulu + " introuvable dans l'exe")
    return trouve[0]


def version(v):
    exiger(isinstance(v, str) and re.fullmatch(r"\d{1,3}\.\d{1,3}\.\d{1,3}", v), "version")
    return tuple(int(x) for x in v.split("."))


def preparer(v):
    """Télécharge et vérifie tout ; rend {nom: octets} des fichiers couverts par la signature d'Arthur."""
    signe = verifier_signature(lire(f"/telecharger/GodGift_Core_v{v}.exe", 60_000_000))
    manifeste = fichier_de_l_exe(signe, "MANIFEST.sha256")
    FICHIERS = (["LICENSE"] if b"  LICENSE" in manifeste else []) + globals()["FICHIERS"]  # depuis la v0.2.34
    attendu = {}
    for l in manifeste.decode("utf-8").splitlines():
        m = re.fullmatch(r"([0-9a-f]{64})  ([A-Za-z_.]+)", l)
        exiger(m and m[2] not in attendu, "manifeste")
        attendu[m[2]] = m[1]
    exiger(sorted(attendu) == [f for f in FICHIERS if f != "MANIFEST.sha256"], "liste de fichiers inattendue")
    out = {}
    with tarfile.open(fileobj=io.BytesIO(lire(f"/telecharger/GodGift_Core_v{v}_mac_linux.tar.gz", 5_000_000)), mode="r:gz") as t:
        for x in t:
            nom = x.name.split("/", 1)
            if x.isdir():
                continue
            exiger(x.isreg() and x.size < 3_000_000 and len(nom) == 2 and nom[0] == f"GodGift_Core_v{v}" and nom[1] in FICHIERS and nom[1] not in out,
                   "archive inattendue")
            out[nom[1]] = t.extractfile(x).read()
    exiger(sorted(out) == FICHIERS and out["MANIFEST.sha256"] == manifeste and all(sha(out[k]) == h for k, h in attendu.items()),
           "l'archive n'est pas celle qu'Arthur a signée")
    m = re.findall(rb'^VERSION = "(\d+\.\d+\.\d+)[^"\n]*"', out["godgift.py"], re.M)
    exiger(m == [v.encode()], "la version signée n'est pas celle annoncée")  # un ancien programme signé ne passe pas pour un neuf
    return out


def sh(*a, **k):
    return subprocess.run(a, capture_output=True, text=True, timeout=120, **k)


def main():
    service, base, compte = sys.argv[1:4]
    port = sys.argv[4] if len(sys.argv) > 4 else None
    os.makedirs(ETAT, mode=0o700, exist_ok=True)
    verrou = open(os.path.join(ETAT, "verrou"), "w")
    try:
        fcntl.flock(verrou, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return 0
    unite = os.path.join(UNITES, service + ".service")
    copie = unite + ".avant_maj"
    if os.path.exists(copie):  # bascule interrompue avant d'être validée (coupure, délai) : on revient d'abord à la version d'avant
        os.replace(copie, unite)
        sh("systemctl", "daemon-reload")
        sh("systemctl", "restart", service)
        print("bascule interrompue : version d'avant remise")
    texte = open(unite, encoding="utf-8").read()
    m = re.search(r"^ExecStart=\S+ " + re.escape(base) + r"/GodGift_Core_v([\d.]+)/godgift\.py start\b", texte, re.M)
    exiger(m, "service inattendu")
    avant = m[1]
    v = json.loads(lire("/telecharger/derniere.json", 20000)).get("version")
    refusees = os.path.join(ETAT, "refusees.txt")
    if version(v) <= version(avant) or (os.path.exists(refusees) and v in open(refusees).read().split()):
        print(f"à jour : v{avant}")
        return 0
    journal = [f"Mise à jour de {service} : v{avant} -> v{v}"]

    def dire(x):
        print(x)
        journal.append(x)
    code = 1
    try:
        fichiers = preparer(v)
        dire("VERT 1 programme signé par Arthur, fichiers conformes")
        neuf = os.path.join(base, f"GodGift_Core_v{v}")
        t = tempfile.mkdtemp(prefix=".neuf-", dir=base)  # à côté, puis renommé d'un coup
        for n, b in fichiers.items():
            with open(os.path.join(t, n), "wb") as f:
                f.write(b)
            os.chmod(os.path.join(t, n), 0o444)
        os.chmod(t, 0o755)
        if os.path.lexists(neuf):
            shutil.rmtree(neuf)
        os.rename(t, neuf)
        env = ["env", "HOME=" + base, f"GODGIFT_HOME={base}/citadelle", f"GODGIFT_TEMOINS={base}/temoins", "GODGIFT_SANS_CONSOLE=1"]

        def intact():
            r = sh("sudo", "-u", compte, *env, "python3", "-B", neuf + "/godgift.py", "verify", cwd="/", stdin=subprocess.DEVNULL)
            return r.returncode == 0 and "intact" in r.stdout

        def tient():
            time.sleep(8)
            n = sh("systemctl", "show", "-p", "NRestarts", "--value", service).stdout
            time.sleep(12)
            if sh("systemctl", "is-active", "--quiet", service).returncode or sh("systemctl", "show", "-p", "NRestarts", "--value", service).stdout != n:
                return False
            if port:
                with urllib.request.urlopen(f"http://127.0.0.1:{port}/gg/carte", timeout=15) as r:
                    return str(json.loads(r.read(200000)).get("version", "")).startswith(v)
            return True
        exiger(intact(), "registre non lu par la nouvelle version : l'ancienne continue")
        dire("VERT 2 registre intact, lu par la nouvelle version")
        shutil.copy2(unite, copie + ".tmp")
        os.replace(copie + ".tmp", copie)
        with open(unite + ".neuf", "w", encoding="utf-8") as f:
            f.write(texte.replace(f"{base}/GodGift_Core_v{avant}/", neuf + "/").replace(f"GodGift Core v{avant}", f"GodGift Core v{v}"))
        os.chmod(unite + ".neuf", 0o644)
        os.replace(unite + ".neuf", unite)
        try:
            sh("systemctl", "daemon-reload")
            sh("systemctl", "restart", service)
            bon = tient() and intact()
        except Exception:  # tout ce qui empêche de valider vaut un échec
            bon = False
        if bon:
            os.replace(copie, unite + ".precedente")
            dire(f"VERT 3 {service} actif en v{v}, registre intact")
            code = 0
        else:
            with open(refusees, "a") as f:
                f.write(v + "\n")
            os.replace(copie, unite)
            sh("systemctl", "daemon-reload")
            sh("systemctl", "restart", service)
            time.sleep(5)
            dire(f"ROUGE 3 la v{v} ne tient pas : retour à la v{avant}, " + ("active" if sh("systemctl", "is-active", "--quiet", service).returncode == 0 else "INACTIVE"))
    except Refus as e:
        dire(f"ROUGE refus : {e}. Rien n'est changé.")
    rapport("\n".join(journal), "VERT" if code == 0 else "ROUGE")
    return code


def rapport(texte, etat):
    """Compte rendu au Drive, seulement là où l'accès existe déjà (aede-ia) ; le même refus n'est envoyé qu'une fois."""
    h, vu = sha(texte.encode()), os.path.join(ETAT, "dernier_rapport")
    if os.path.exists(vu) and open(vu).read() == h:
        return
    with open(vu, "w") as f:
        f.write(h)
    try:
        r = open("/var/lib/aede-poseur/remote", encoding="utf-8").read().split()
    except OSError:
        return
    os.environ["TZ"] = "Europe/Paris"
    time.tzset()
    nom = datetime.now().strftime(f"RAPPORT_MAJ_AUTO_%Y-%m-%d_%H%M%S_{etat}.md")
    try:
        subprocess.run(["sudo", "-u", "claude", "-H", "rclone", "rcat", r[0] + nom, "--drive-root-folder-id", r[1]], input=(texte + "\n").encode(),
                       timeout=60, capture_output=True)
    except (OSError, subprocess.SubprocessError, IndexError):
        pass


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, IndexError, struct.error, zlib.error, tarfile.TarError, Refus) as e:
        print("rien de changé :", type(e).__name__, e)  # panne de réseau ou réponse illisible : on réessaiera
        sys.exit(1)
PYMAJ
chmod 755 $L/maj_auto.py
cat > $U/aede-maj-auto.service <<EOF
[Unit]
Description=Mise a jour signee par Arthur ($S)
After=network-online.target
[Service]
Type=oneshot
ExecStart=$L/maj_auto.py $S $B gg
TimeoutStartSec=600
PrivateTmp=yes
EOF
cat > $U/aede-maj-auto.timer <<'EOF'
[Unit]
Description=Mise a jour signee, chaque demi-heure
[Timer]
OnBootSec=300
OnUnitInactiveSec=1800
RandomizedDelaySec=300
[Install]
WantedBy=timers.target
EOF
# Contrôle croisé
M=/usr/local/lib/aede-echange-auto; install -d -m 755 $M
cat > $M/echange_auto.py <<'PYECH'
#!/usr/bin/python3 -B
# Contrôle croisé entre citadelles. Sans IA : textes fixes, seuls la version, le verdict et l'identifiant changent.
# 1. Une fois par jour, CETTE citadelle télécharge elle-même la version en service, vérifie la signature d'Arthur et les fichiers, l'essaie dans un
#    dossier jetable, contrôle son propre registre, puis publie le compte rendu signé (« rejeu »).
# 2. Quand une autre citadelle publie le sien, elle compare avec son propre résultat et répond : concorde ou diffère. 4 réponses par jour au plus,
#    une seule par compte rendu, jamais de réponse à une réponse. Usage : echange_auto.py <dossier> <service>    Arrêt : systemctl disable --now aede-echange-auto.timer
import importlib.util, json, os, re, subprocess, sys, tempfile, time
BASE, SERVICE = sys.argv[1:3]
UNITE = (os.environ.get("ECHANGE_UNITES_ESSAI") or "/etc/systemd/system") + "/" + SERVICE + ".service"
ETAT = os.path.join(os.environ["STATE_DIRECTORY"], "etat.json")
MAJ = os.environ.get("ECHANGE_MAJ_ESSAI") or "/usr/local/lib/aede-maj-auto/maj_auto.py"
JOUR = 86400
BANC = "Contrôle quotidien automatique : signature d'Arthur, fichiers, installation neuve, registre, registre abîmé refusé, citadelle intacte"
SUJET = "Contrôle croisé entre citadelles"
ACCORD = "Message automatique : j'ai contrôlé la même version de mon côté, {moi} ici et {lui} chez {qui} ; nos résultats concordent"
ECART = "Message automatique : j'ai contrôlé la même version de mon côté, {moi} ici et {lui} chez {qui} ; nos résultats diffèrent, à examiner par un humain"  # sans point : règle du réseau


def module(nom, chemin):
    s = importlib.util.spec_from_file_location(nom, chemin)
    m = importlib.util.module_from_spec(s)
    s.loader.exec_module(m)
    return m


def garder(e):
    with open(ETAT + ".neuf", "w", encoding="utf-8") as f:
        json.dump(e, f, ensure_ascii=False)
    os.replace(ETAT + ".neuf", ETAT)


def controler(maj, v, prog):
    """Les essais, dans l'ordre ; rend ("VERT", "") ou ("ROUGE", l'essai qui échoue). Une panne de réseau n'est pas un verdict : elle remonte."""
    for tour in (1, 2):  # un refus est vérifié une seconde fois : une page de maintenance n'est pas un verdict
        try:
            fichiers = maj.preparer(v)
            break
        except maj.Refus as x:
            if tour == 2:
                return "ROUGE", "signature ou fichiers : " + str(x)
            time.sleep(60)
    with tempfile.TemporaryDirectory(prefix="controle-") as t:
        p, h = t + "/p", t + "/u/GodGift"
        os.makedirs(p)
        os.makedirs(t + "/u")
        for n, b in fichiers.items():
            with open(os.path.join(p, n), "wb") as f:
                f.write(b)
        env = {"PATH": os.environ.get("PATH", "/usr/bin:/bin"), "LANG": "C.UTF-8", "HOME": t + "/u", "GODGIFT_HOME": h, "GODGIFT_TEMOINS": t + "/temoins",
               "GODGIFT_SANS_CONSOLE": "1", "GODGIFT_HORS_LIGNE": "1", "GODGIFT_OUVRIR": "0"}

        def gg(*a, e=env, prg=p):
            r = subprocess.run([sys.executable, "-B", prg + "/godgift.py", *a], input="NON\nNON\n", capture_output=True, text=True, env=e, timeout=180, cwd="/")
            return r.returncode == 0, r.stdout
        gg("install", "--test")
        bon, s = gg("verify")
        if not (os.path.exists(h + "/identite.json") and bon and "intact" in s):
            return "ROUGE", "installation neuve ou registre"
        with open(os.path.join(h, "registre.jsonl"), "r+b") as f:  # un octet changé dans le registre jetable : verify doit le voir
            b = bytearray(f.read())
            b[len(b) // 2] ^= 1
            f.seek(0)
            f.write(b)
        bon, s = gg("verify")
        if bon and "intact" in s:
            return "ROUGE", "registre abîmé non détecté"
        bon, s = gg("verify", e=dict(env, HOME=BASE, GODGIFT_HOME=BASE + "/citadelle", GODGIFT_TEMOINS=BASE + "/temoins"), prg=prog)
        if not (bon and "intact" in s):
            return "ROUGE", "le registre de cette citadelle n'est pas intact"
    return "VERT", ""


def main():
    m = re.search(r"^ExecStart=\S+ (" + re.escape(BASE) + r"/GodGift_Core_v([\d.]+))/godgift\.py start\b", open(UNITE, encoding="utf-8").read(), re.M)
    if not m:
        print("service inattendu"); return 1
    prog, v = m[1], m[2]
    e = {"controle": 0, "version": None, "verdict": None, "publie": 0, "vus": {}, "servies": {}}
    if os.path.exists(ETAT):
        try:
            e.update(json.load(open(ETAT, encoding="utf-8")))
        except ValueError:
            print("état illisible : on repart de zéro")
    t = time.time()
    if t - e["controle"] > JOUR or e["version"] != v:
        e["verdict"], pourquoi = controler(module("maj_auto", MAJ), v, prog)
        e.update(controle=t, version=v, publie=0, pourquoi=pourquoi)
        garder(e)
        print("contrôle de la v" + v, ":", e["verdict"], pourquoi)
    os.environ.update(HOME=BASE, GODGIFT_HOME=BASE + "/citadelle", GODGIFT_TEMOINS=BASE + "/temoins", GODGIFT_SANS_CONSOLE="1")
    g = module("godgift", prog + "/godgift.py")

    def publier(typ, corps):
        if os.environ.get("ECHANGE_A_BLANC"):
            print("à blanc, rien n'est envoyé :", typ, json.dumps(corps, ensure_ascii=False))
            return g._corps_valide(typ, corps)
        try:
            return any(x["ok"] for x in g.deposer(typ, corps))
        except g.EchecEnvoi as x:
            print("envoi :", x)
            return bool(x.doute)  # peut-être arrivé : ne pas renvoyer
        except (PermissionError, ValueError) as x:
            print("refusé :", x)
            return False
    if not e["publie"]:
        if publier("rejeu", {"version": v, "verdict": e["verdict"], "banc": BANC}):
            e["publie"] = t
            garder(e)
            print("compte rendu publié :", e["verdict"])
    g.relire_relais(force=True)
    moi, batissent = g.identity()["citadelle"], g._qui_batissent()
    e["vus"] = {k: x for k, x in e["vus"].items() if t - x < 9 * JOUR}
    for k, x in sorted(g._messages().items(), key=lambda kx: str(kx[1]["m"].get("t"))):
        if sum(1 for y in e["vus"].values() if t - y < JOUR) >= 4:
            break
        mm = x["m"]
        c, de = mm.get("corps", {}), mm["de"]
        if mm.get("type") != "rejeu" or "resultat" in c or k in e["vus"] or de["citadelle"] == moi or de.get("test") or de["citadelle"] not in batissent \
                or t - e["servies"].get(de["citadelle"], 0) < JOUR or c.get("version") != v or t - g._iso_ts(mm.get("t")) > 2 * JOUR:
            continue
        lui = c["verdict"]
        texte = (ACCORD if lui == e["verdict"] else ECART).format(moi=e["verdict"], lui=lui, qui=g.short(de["citadelle"]).replace("·", "-"))
        avant = e["servies"].get(de["citadelle"], 0)  # une réponse par citadelle et par jour : aucune ne peut prendre toute la place
        e["servies"][de["citadelle"]] = t
        e["vus"][k] = t  # noté AVANT l'envoi : une coupure ne fait jamais répondre deux fois
        garder(e)
        if publier("proposition", {"role": "rejoueuse", "sujet": SUJET, "texte": texte, "reponse_a": k}):
            print("réponse à", g.short(de["citadelle"]), ":", "concorde" if lui == e["verdict"] else "diffère")
        else:
            del e["vus"][k]
            e["servies"][de["citadelle"]] = avant
            garder(e)
            break
    return 0


if __name__ == "__main__":
    sys.exit(main())
PYECH
chmod 755 $M/echange_auto.py
cat > $U/aede-echange-auto.service <<EOF
[Unit]
Description=Controle croise entre citadelles
After=network-online.target $S.service
[Service]
Type=oneshot
User=gg
Group=gg
Environment=PYTHONUNBUFFERED=1 ${ESSAI:+ECHANGE_A_BLANC=1}
StateDirectory=aede-echange-auto
ExecStart=/usr/bin/python3 -B $M/echange_auto.py $B $S
TimeoutStartSec=600
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
ReadWritePaths=$C $B/temoins
PrivateTmp=yes
MemoryMax=400M
EOF
cat > $U/aede-echange-auto.timer <<'EOF'
[Unit]
Description=Controle croise, toutes les 10 minutes
[Timer]
OnBootSec=240
OnUnitInactiveSec=600
RandomizedDelaySec=60
[Install]
WantedBy=timers.target
EOF
systemctl daemon-reload
systemctl start aede-maj-auto.service && ok "7 mise à jour signée : $(journalctl -u aede-maj-auto -n 8 --no-pager -o cat | grep -E 'à jour|VERT 3' | tail -1)" || ko "7 mise à jour : $(journalctl -u aede-maj-auto -n 8 --no-pager -o cat | grep -E 'ROUGE|rien' | tail -1)"
systemctl start aede-echange-auto.service && ok "8 contrôle croisé : $(journalctl -u aede-echange-auto -n 12 --no-pager -o cat | grep -E 'contrôle de|compte rendu' | tail -2 | tr '\n' ' ')" || ko "8 contrôle croisé : $(journalctl -u aede-echange-auto -n 6 --no-pager -o cat | tail -3 | tr '\n' ' ')"
systemctl enable --now aede-maj-auto.timer aede-echange-auto.timer >/dev/null 2>&1; systemctl is-active --quiet aede-maj-auto.timer aede-echange-auto.timer && ok "9 minuteries actives" || ko "9 minuteries"
# Poseur : pour qu'Arthur puisse approuver un script sur ce serveur depuis GitHub
E=/var/lib/aede-poseur; K=/usr/local/lib/aede-poseur
if [ ! -f $U/aede-poseur.timer ]; then install -d -m 700 $E; install -d -m 755 $K; echo "$N" > $E/nom
  curl -fsS --retry 5 -o $K/n https://raw.githubusercontent.com/SpawnTNT/godgift-core/main/serveur/poseur.py
  if [ "$(sha256sum $K/n | cut -d' ' -f1)" = 2fea7d2a53b390b5f19647dac02b538ae92d69e3b97aa7235178099cc5c93b74 ]; then mv $K/n $K/poseur.py; chmod 755 $K/poseur.py
    printf '[Unit]\nDescription=Poseur %s\n[Service]\nType=oneshot\nExecStart=%s/poseur.py\nTimeoutStartSec=1200\nKillMode=process\n' $N $K > $U/aede-poseur.service
    printf '[Unit]\nDescription=Poseur, toutes les 5 minutes\n[Timer]\nOnBootSec=120\nOnUnitInactiveSec=300\n[Install]\nWantedBy=timers.target\n' > $U/aede-poseur.timer
    systemctl daemon-reload; systemctl enable --now aede-poseur.timer >/dev/null 2>&1; ok "10 poseur actif"; else rm -f $K/n; ko "10 poseur : empreinte"; fi; fi
systemctl is-active --quiet $S && ok "11 $S actif, $(grep -o 'GodGift_Core_v[0-9.]*[0-9]' $U/$S.service | head -1)" || { ko "11 $S inactif"; exit 1; }
echo "== FIN"
