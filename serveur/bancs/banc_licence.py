"""Banc du fichier LICENSE dans la mise à jour des serveurs, avec les vrais fichiers signés. Usage : banc_licence.py <dossier telecharger du site>"""
import re, sys, io, tarfile, importlib.util, os, subprocess, tempfile
T, R = sys.argv[1], os.path.dirname(os.path.dirname(os.path.abspath(__file__))); N = [0, 0]
def ok(n, c, x=''): N[0 if c else 1] += 1; print(('VERT  ' if c else 'ROUGE ') + n + ('' if c else f'  {x}'))
pose = re.search(r"<<'PY'\n(.*?)\nPY\n", open(R + '/ACCEPTER_LICENCE.sh', encoding='utf-8').read(), re.S)[1]
for src in ('MAJ_AUTO_2026-12-24.sh', 'CITADELLE_PERMANENTE.sh'):
    m = re.search(r"maj_auto\.py <<'PYMAJ'\n(.*?)\nPYMAJ\n", subprocess.run(['git', '-C', R, 'show', '4dd9073:serveur/' + src], capture_output=True, text=True).stdout, re.S)[1] + '\n'
    f = tempfile.mkdtemp() + '/maj_auto.py'; open(f, 'w').write(m)
    def charge():
        s = importlib.util.spec_from_file_location('m', f); g = importlib.util.module_from_spec(s); s.loader.exec_module(g); return g
    def essai(v, piege=None):
        g = charge()
        def lire(u, maxi):
            b = open(T + '/' + u.split('/')[-1], 'rb').read()
            if piege and u.endswith('.gz'):
                o = io.BytesIO()
                with tarfile.open(fileobj=io.BytesIO(b)) as a, tarfile.open(fileobj=o, mode='w:gz') as z:
                    for x in a:
                        if not x.isfile(): z.addfile(x); continue
                        d = a.extractfile(x).read()
                        if piege == 'sans' and x.name.endswith('LICENSE'): continue
                        if piege == 'change' and x.name.endswith('LICENSE'): d += b'x'; x.size = len(d)
                        z.addfile(x, io.BytesIO(d))
                    if piege == 'plus': i = tarfile.TarInfo(f'GodGift_Core_v{v}/EXTRA'); i.size = 1; z.addfile(i, io.BytesIO(b'x'))
                b = o.getvalue()
            return b
        g.lire = lire
        try: return sorted(g.preparer(v))
        except g.Refus as e: return str(e)
    ok(src + ' avant : v0.2.33 acceptée', len(essai('0.2.33')) == 7); ok(src + ' avant : v0.2.34 refusée (la panne)', essai('0.2.34') == 'liste de fichiers inattendue', essai('0.2.34'))
    for tour in (1, 2):
        r = subprocess.run([sys.executable, '-B', '-', f], input=pose, text=True, capture_output=True); ok(f'{src} pose {tour}', r.returncode == 0 and ('déjà fait' in r.stdout) == (tour == 2), r)
    x = essai('0.2.34'); ok(src + ' après : v0.2.34 acceptée, 8 fichiers', isinstance(x, list) and len(x) == 8 and 'LICENSE' in x, x)
    ok(src + ' après : v0.2.33 toujours acceptée', len(essai('0.2.33')) == 7)
    for p in ('sans', 'change', 'plus'): x = essai('0.2.34', p); ok(f'{src} archive piégée « {p} » refusée', isinstance(x, str), x)
    for a, b in ((m.replace('manifeste = fichier', 'manif = fichier'), 'autre programme'),):
        open(f, 'w').write(a); r = subprocess.run([sys.executable, '-B', '-', f], input=pose, text=True, capture_output=True); ok(f'{src} {b} : rien touché', r.returncode != 0 and open(f).read() == a)
print(N); sys.exit(bool(N[1]))
