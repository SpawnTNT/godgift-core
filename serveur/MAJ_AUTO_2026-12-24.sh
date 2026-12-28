#!/bin/bash
# aede-ia et citadelle-2 (même script) : mise à jour automatique de GodGift Core. Seul feu vert ensuite : la signature SimplySign d'Arthur.
# Une fois par demi-heure, le serveur lit la version annoncée sur angedeleau.com ; il ne pose que ce que la clé d'Arthur a signé, jamais une version
# plus ancienne, et revient seul à la version d'avant si la nouvelle ne tient pas.
# Aucun secret. Arrêt : systemctl disable --now aede-maj-auto.timer
set -u
L=/usr/local/lib/aede-maj-auto; U=/etc/systemd/system/aede-maj-auto
ok(){ echo "VERT $*"; }; ko(){ echo "ROUGE $*"; }
if [ -f /etc/systemd/system/godgift-phare.service ]; then A="godgift-phare /opt/godgift-phare ggphare 8790"
elif [ -f /etc/systemd/system/godgift.service ]; then A="godgift /opt/godgift gg"
else ko "0 ni phare ni citadelle ici : ARRÊT, rien touché"; exit 1; fi
set -- $A; S=$1; B=$2
[ -d $B/citadelle ] && systemctl is-active --quiet $S && ok "0 service $S trouvé, actif" || { ko "0 service $S : ARRÊT, rien touché"; exit 1; }
chown root:root $B; chmod 755 $B  # programmes à root ; citadelle et témoins restent au compte du service
install -d -m 755 $L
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
cat > $U.service <<EOF
[Unit]
Description=Mise a jour signee par Arthur ($S)
After=network-online.target
[Service]
Type=oneshot
ExecStart=$L/maj_auto.py $A
TimeoutStartSec=600
PrivateTmp=yes
EOF
cat > $U.timer <<'EOF'
[Unit]
Description=Mise a jour signee, chaque demi-heure
[Timer]
OnBootSec=300
OnUnitInactiveSec=1800
RandomizedDelaySec=300
[Install]
WantedBy=timers.target
EOF
systemctl daemon-reload
if systemctl start aede-maj-auto.service; then ok "1 premier passage : $(journalctl -u aede-maj-auto -n 8 --no-pager -o cat | grep -E 'à jour|VERT 3' | tail -1)"
else ko "1 premier passage : $(journalctl -u aede-maj-auto -n 8 --no-pager -o cat | grep -E 'ROUGE|rien' | tail -1) (le service garde sa version ; nouvel essai dans 30 min)"; fi
systemctl enable --now aede-maj-auto.timer >/dev/null 2>&1; systemctl is-active --quiet aede-maj-auto.timer && ok "2 minuterie active" || { ko "2 minuterie"; exit 1; }
systemctl is-active --quiet $S && ok "3 $S actif : $(grep -o 'GodGift_Core_v[0-9.]*[0-9]' /etc/systemd/system/$S.service | head -1)" || { ko "3 $S inactif"; exit 1; }
echo "== FIN"
