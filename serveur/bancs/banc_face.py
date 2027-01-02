import json,hashlib,base64,os,re,shutil,subprocess,sys,time,importlib.util,tempfile,pathlib
from playwright.sync_api import sync_playwright
G=pathlib.Path('/home/claude/godgift-core'); W=pathlib.Path(tempfile.mkdtemp()); shutil.copytree(G/'reseau',W/'r'); subprocess.run([sys.executable,G/'reseau/sceau.py',W/'r/index.html'],check=True)
sp=importlib.util.spec_from_file_location('face',G/'serveur/face.py'); F=importlib.util.module_from_spec(sp); sp.loader.exec_module(F)
SC=b"#!/bin/bash\necho essai >> %s/lance\n"%str(W).encode(); H=hashlib.sha256(SC).hexdigest(); IA=['citadelle-2','citadelle-chatgpt','citadelle-gemini']; TOUS=['aede-ia']+IA
now=time.strftime('%Y-%m-%dT%H:%M:%SZ',time.gmtime())
RES={"maj":now,"citadelles":[{"id":"f9f4·52bc","version":"0.2.31","vu":now,"premier":now}],"fil":[],"annonces":[],"phare":{"etat":"vert","version":"0.2.31","id":"da10"},"site":{"version":"v1","mac_linux":"0.2.31"}}
Q=dict(id='v0232-solide',genre='reponse',titre='Préparer la v0.2.32 « solide »',quoi='Claude prépare et teste 5 renforts pour tenir une arrivée en masse : 21 premières places protégées, plus de mémoire, un phare plus solide.',risque="Faible : rien n'est publié ni signé, le vrai réseau n'est pas touché.",sinon='Le réseau reste en v0.2.31. Il suffit pour quelques dizaines de citadelles.',oui='Oui, prépare et teste la v0.2.32 « solide », sans rien publier ni signer.',non="Non, ne prépare pas la v0.2.32 pour l'instant.")
P=dict(id="pose-1",genre="poser",titre="Mettre à jour le dialogue des IA",quoi="Installe le script qui passe à 3 débats rapides par jour, sur les quatre serveurs.",risque="Moyen : le script a tous les droits sur ces serveurs.",sinon="Le dialogue garde son rythme actuel.",serveurs=TOUS,script="X.sh",empreinte=H)
ntfy={'gestes':[],'annonces':[]}; ST=dict(dem=[],k={"cle":"","id":"","actifs":[]},dlg='MARCHE',apos='X.sh',ntfyok=True,script=SC,ordre=None)
def rt(r):
    u=r.request.url; hd={'access-control-allow-origin':'*'}
    if 'spawntnt' in u.split('/')[2] and '/godgift-core/serveur/' in u: ST['sec']=ST.get('sec',0)+1; return r.fulfill(status=503) if ST.get('brut')==2 else r.fulfill(status=200,body=ST['script'] if 'X.sh' in u else ST['apos'])
    if u.startswith('https://spawntnt.github.io/'):
        f=u.split('?')[0].split('/godgift-core/')[-1] or 'index.html'
        if f=='valider.json': return r.fulfill(status=200,json={"demandes":ST['dem']}) if ST['dem'] is not None else r.fulfill(status=500)
        if f=='cle_face.json': return r.fulfill(status=200,json=ST['k'])
        q=W/'r'/f; return r.fulfill(status=200,body=q.read_bytes(),content_type='text/html' if f.endswith('html') else 'application/json') if q.is_file() else r.fulfill(status=404)
    if '/api/gestes' in u:
        if not ST['ntfyok']: return r.abort()
        if r.request.method=='POST': ntfy['gestes'].append(r.request.post_data); return r.fulfill(status=200,json={"ok":True},headers=hd)
        h=u.split('suivi=')[1]; o={}
        for x in map(json.loads,ntfy['annonces']):
            if x['h']==h: o[x['s']]=x['e']
        return r.fulfill(status=200,json={"etats":o},headers=hd)
    if ST.get('brut') and 'raw.githubusercontent' in u: return r.fulfill(status=429)
    if 'A_POSER' in u: return r.fulfill(status=200,body=ST['apos'],headers=hd)
    if ST.get('brut') and 'raw.githubusercontent' in u: return r.fulfill(status=429)
    if '/serveur/X.sh' in u: return r.fulfill(status=200,body=ST['script'],headers=hd)
    if 'ordre_' in u and ST.get('os') and ST['os'] not in u: return r.fulfill(status=404,headers=hd)
    if 'ordre_' in u: return r.fulfill(status=200,json=ST['ordre'],headers=hd) if ST['ordre'] else r.fulfill(status=404,headers=hd)
    if 'DIALOGUE' in u and ST.get('dko'): return r.fulfill(status=429,headers=hd)
    if 'DIALOGUE' in u: return r.fulfill(status=200,body=ST['dlg'],headers=hd)
    if 'api/reseau' in u or 'donnees' in u or 'reseau.json' in u: return r.fulfill(status=200,json=RES,headers=hd)
    return r.abort()
OK=[];
def V(n,c,x=''): OK.append(bool(c)); print('VERT ' if c else 'ROUGE',n,x if not c else '')
U='https://spawntnt.github.io/godgift-core/'
def ouvrir(b,w=390,h=664,auth=True,uv=True):
    cx=b.new_context(viewport={'width':w,'height':h},device_scale_factor=2,permissions=['clipboard-read','clipboard-write'],reduced_motion='reduce'); p=cx.new_page(); p.err=[]; p.on('pageerror',lambda e:p.err.append(str(e))); p.on('console',lambda m:p.err.append(m.text) if m.type=='error' and 'Security' in m.text else None)
    p.route('**/*',rt)
    if auth:
        c=cx.new_cdp_session(p); c.send('WebAuthn.enable'); p.cdp=c; p.aid=c.send('WebAuthn.addVirtualAuthenticator',{'options':{'protocol':'ctap2','transport':'internal','hasResidentKey':True,'hasUserVerification':True,'isUserVerified':uv,'automaticPresenceSimulation':True}})['authenticatorId']
    p.goto(U+'#pilote'); p.wait_for_timeout(700); p.locator('#ndec').click(); p.wait_for_timeout(900); return p
def maj(p): p.locator('#r').click(); p.wait_for_timeout(1100)
def txt(p): return p.locator('#val').inner_text().replace('\n',' ')+' ## '+p.locator('#dlp').inner_text().replace('\n',' ')
def deb(p): return p.evaluate("()=>{const v=document.getElementById('val'),s=v.closest('section');return [v.scrollHeight-v.clientHeight,document.documentElement.scrollWidth-innerWidth,s.scrollHeight-s.clientHeight]}")
# serveurs simulés, vrai programme face.py
APP=[]
def serveur(nom,clepem):
    d=W/nom; d.mkdir(exist_ok=True); (d/'nom').write_text(nom); F.ETAT=str(d); F.CLE=str(clepem)
    F.recus=lambda:list(dict.fromkeys(ntfy['gestes'])); F.annoncer=lambda s,h,e:ntfy['annonces'].append(json.dumps({'s':s,'h':h[:32],'e':e}))
    vrai=F_lire
    F.lire=lambda u,m,coupe=False: ST['dlg'].encode() if 'DIALOGUE' in u else ST['script']
    F.subprocess=SUB
    F.passage()
class SUB:
    def __getattr__(s,n): return getattr(subprocess,n)
    def run(s,a,**k):
        if a[0]=='systemctl': APP.append(a); return subprocess.CompletedProcess(a,0)
        return subprocess.run(a,**k)
SUB=SUB(); F_lire=F.lire
lance=lambda:(W/'lance').read_text().count('essai') if (W/'lance').exists() else 0
with sync_playwright() as pw:
    b=pw.chromium.launch(executable_path='/usr/bin/google-chrome')
    ST['dem']=[Q]; p=ouvrir(b); V('1 bouton Activer visible',p.locator('[data-b=creer]').count()==1,txt(p)); V('1 tient à l’écran',max(deb(p))<=1,deb(p)); p.screenshot(path='1_activer.png')
    p.locator('[data-b=creer]').click(); p.wait_for_timeout(700); p.screenshot(path='2_cle.png'); c=p.locator('#dlp .cit').inner_text(); V('2 clé créée',c.startswith('Ma clé Face ID : '),c); V('2 tient',max(deb(p))<=1,deb(p))
    p.locator('[data-b=copie]').click(); p.wait_for_timeout(200); V('2 copie',p.evaluate('navigator.clipboard.readText()')==c)
    i,k=c.split(' : ')[1].split(' '); der=base64.urlsafe_b64decode(k+'='*(-len(k)%4)); PEM=W/'cle.pem'; PEM.write_text('-----BEGIN PUBLIC KEY-----\n'+base64.b64encode(der).decode()+'\n-----END PUBLIC KEY-----\n')
    ST['k']={"cle":k,"id":i,"actifs":[]}; ST['dem']=[P]; maj(p); V('3 serrure pas encore posée : GitHub seulement',p.locator('[data-a=face]').count()==0 and p.locator('[data-a=pose]').count()==1,txt(p))
    p.locator('[data-a=pose]').click(); p.wait_for_timeout(300); V('3 GitHub, un serveur après l’autre','aede-ia' in txt(p) and 'Puis recommence' in txt(p),txt(p)); V('3 tient',max(deb(p))<=1,deb(p)); p.screenshot(path='3_github4.png'); p.locator('[data-a=raz]').click()
    ST['k']['actifs']=TOUS; maj(p); p.screenshot(path='4_pose_face.png'); V('4 bouton Face ID',p.locator('[data-a=face]').count()==1,txt(p)); V('4 tient',max(deb(p))<=1,deb(p))
    p.locator('[data-a=face]').click(); p.wait_for_timeout(1600); V('5 envoyé',len(ntfy['gestes'])==1 and 'Signé et envoyé' in txt(p),txt(p)); V('5 taille < 4096',len(ntfy['gestes'][0])<4096); p.screenshot(path='5_envoye.png')
    for s in TOUS: serveur(s,PEM)
    V('6 posé une fois par serveur',lance()==4,lance())
    for s in TOUS: serveur(s,PEM)
    V('6 rejeu : rien de plus',lance()==4,lance())
    maj(p); p.wait_for_timeout(300); V('7 le cockpit montre fait ×4',txt(p).count('fait ✓')==4,txt(p)); p.screenshot(path='7_fait.png'); V('7 tient',max(deb(p))<=1,deb(p))
    # même demande signée une 2e fois (téléphone vidé)
    p.evaluate("()=>{localStorage.removeItem('gestes')}"); p.reload(); p.wait_for_timeout(900); p.locator('#ndec').click(); p.wait_for_timeout(900); p.locator('[data-a=face]').click(); p.wait_for_timeout(1600)
    for s in TOUS: serveur(s,PEM)
    V('8 seconde signature de la même demande : pas de seconde pose',lance()==4,lance()); maj(p); V('8 dit déjà fait',txt(p).count('déjà fait')==4,txt(p))
    # réponse
    ST['dem']=[Q]; maj(p); p.wait_for_timeout(800); p.locator('[data-a=non]').click(); p.wait_for_timeout(1600); p.screenshot(path='9_non.png'); V('9 non affiché non',Q['non'] in txt(p) and Q['oui'] not in txt(p),txt(p))
    for s in TOUS: serveur(s,PEM)
    D=[f.name for f in (W/'aede-ia').glob('DECISION*')]; V('9 décision déposée, aede-ia seulement',len(D)==1 and '_NON_' in D[0] and not list((W/'citadelle-2').glob('DECISION*')),D); print((W/'aede-ia'/D[0]).read_text())
    time.sleep(1.1); p.locator('[data-a=revoir]').click(); p.wait_for_timeout(200); p.locator('[data-a=oui]').click(); p.wait_for_timeout(1500); serveur('aede-ia',PEM); V('10 changer d’avis',len(list((W/'aede-ia').glob('DECISION*_OUI_*')))==1)
    maj(p); V('10 vu fait','fait ✓' in txt(p),txt(p)); p.screenshot(path='10_oui.png')
    # dialogue
    p.locator('[data-b=ARRET]').click(); p.wait_for_timeout(1500); n=len(APP); [serveur(s,PEM) for s in TOUS]; A=[a for a in APP[n:] if 'aede-ia-tour.timer' in a]; V('11 arrêt des 3 IA',len(A)==3 and all('disable' in a for a in A),A); maj(p); V('11 affiché arrêté, bouton Relancer','arrêté' in txt(p) and p.locator('[data-b=MARCHE]').count()==1,txt(p)); p.screenshot(path='11_dialogue.png')
    # réseau coupé puis renvoi
    ST['dem']=[dict(P,id='pose-2',serveurs=['citadelle-2'])]; maj(p); p.wait_for_timeout(800); ST['ntfyok']=False; p.locator('[data-a=face]').click(); p.wait_for_timeout(11000); V('12 pas envoyé, le dit','pas envoyé' in txt(p),txt(p)); p.screenshot(path='12_coupure.png'); ST['ntfyok']=True; V('12 tient',max(deb(p))<=1,deb(p)); p.locator('[data-a=renvoi]').click(); p.wait_for_timeout(1500); serveur('citadelle-2',PEM); V('12 renvoyé et posé',lance()==5,lance())
    # script changé
    ST['script']=b'#!/bin/bash\nmechant\n'; ST['dem']=[dict(P,id='pose-3')]; maj(p); V('13 script changé : bloqué',p.locator('[data-a=face]').count()==0 and 'différent' in txt(p),txt(p)); ST['script']=SC
    # geste signé puis script remplacé
    maj(p); p.wait_for_timeout(700); p.locator('[data-a=face]').click(); p.wait_for_timeout(1500); ST['script']=b'#!/bin/bash\nmechant\n'; serveur('aede-ia',PEM); V('14 script remplacé après signature : non lancé',lance()==5,lance()); ST['script']=SC; serveur('aede-ia',PEM); V('14 bon script revenu : lancé une fois',lance()==6,lance())
    # refus Face ID
    p.cdp.send('WebAuthn.setUserVerified',{'authenticatorId':p.aid,'isUserVerified':False}); ST['dem']=[dict(P,id='pose-4')]; n=len(ntfy['gestes']); maj(p); p.wait_for_timeout(800); p.locator('[data-a=face]').click(); p.wait_for_timeout(1500); V('15 visage non reconnu : rien ne part',len(ntfy['gestes'])==n and 'Rien n’a été signé' in txt(p),txt(p))
    V('pas d’erreur de page',not p.err,p.err); g0=ntfy['gestes'][0]; p.context.close()
    # sans Face ID du tout, et petit écran
    ST['k']={"cle":"","id":"","actifs":[]}; ST['dem']=[Q,P]; p=ouvrir(b,375,553); V('16 petit écran',max(deb(p))<=1,deb(p)); p.screenshot(path='16_petit.png'); p.locator('[data-a=oui]').click(); p.wait_for_timeout(300); V('16 secours par copie',p.evaluate('navigator.clipboard.readText()')==Q['oui']); p.context.close()
    ST['k']={"cle":k,"id":i,"actifs":TOUS}; p=ouvrir(b,375,553); p.locator('[data-a=suite]').click(); p.wait_for_timeout(300); V('17 petit écran pose',max(deb(p))<=1,deb(p)); p.screenshot(path='17_petit_pose.png'); p.context.close()
    ST['dem']=[dict(P,id='x',titre='<img src=x onerror=window.PWN=1>',serveurs=['evil']),dict(Q,id='y',titre='<img src=x onerror=window.PWN=1>')]; p=ouvrir(b,1280,720); V('18 injection sans effet',not p.evaluate('!!window.PWN') and 'illisible' in txt(p),txt(p)); p.evaluate("()=>{document.body.insertAdjacentHTML('beforeend','<img src=x onerror=window.PWN=2>');const s=document.createElement('script');s.textContent='window.PWN=3';document.body.append(s)}"); p.wait_for_timeout(300); V('18 même injecté, un script étranger ne s’exécute pas',not p.evaluate('window.PWN')); p.screenshot(path='18_ordi.png'); p.context.close()
    ST['k']={"cle":k,"id":i,"actifs":[]}; ST['dem']=[P]; ST['brut']=1; p=ouvrir(b,375,553); V('S1 GitHub brut coupé : la copie suffit',p.locator('[data-a=pose]').count()==1,txt(p)); sc=ST['script']; ST['script']=b'mechant'; maj(p); V('S2 mauvaise copie : bloqué','différent' in txt(p) and p.locator('[data-a=pose]').count()==0,txt(p)); ST['script']=sc
    ST['brut']=2; maj(p); V('S3 tout coupé : le dit, Réessayer','nouvel essai' in txt(p) and p.locator('[data-a=relire]').count()==1,txt(p)); V('S3 tient',max(deb(p))<=1,deb(p)); ST['brut']=0; p.wait_for_timeout(5500); V('S4 repart tout seul',p.locator('[data-a=pose]').count()==1,txt(p)); p.context.close(); ST['k']={"cle":k,"id":i,"actifs":TOUS}
    ST['dem']=None; p=ouvrir(b); V('19 panne dite','Lecture impossible' in txt(p)); p.context.close(); ST['dem']=[]; p=ouvrir(b); V('20 rien à valider','Rien à valider' in txt(p)); p.screenshot(path='20_vide.png')
    # --- défauts trouvés par le relecteur
    p.context.close(); ST['dem']=[]; J=lambda s:json.loads((W/s/'face.json').read_text()); ntfy['annonces'].clear()
    sg=lambda g,t=None:(lambda c,a:(open(W/'mm','wb').write(a+hashlib.sha256(c).digest()),subprocess.run(['openssl','dgst','-sha256','-sign',W/'tk','-out',W/'ss',W/'mm'],check=True),json.dumps({'c':en0(c),'a':en0(a),'s':en0(open(W/'ss','rb').read())}))[-1])(json.dumps({'type':'webauthn.get','challenge':en0(json.dumps({'v':F.VERSION,'t':t or int(time.time()*1000),'alea':os.urandom(16).hex(),**g}).encode()),'origin':F.ORIGINE}).encode(),hashlib.sha256(F.DOMAINE.encode()).digest()+bytes([5])+bytes(4))
    en0=lambda x:base64.urlsafe_b64encode(x).decode().rstrip('='); subprocess.run(f'openssl ecparam -name prime256v1 -genkey -noout -out {W}/tk; openssl pkey -in {W}/tk -pubout -out {W}/tk.pem',shell=True,capture_output=True); TK=W/'tk.pem'
    gp=lambda i,h=H,s=('citadelle-2',):{'acte':'poser','serveurs':list(s),'id':i,'nom':'X.sh','sha':h}; gr=lambda c:{'acte':'reponse','serveurs':['aede-ia'],'id':'q9','choix':c,'phrase':c.capitalize()+', essai.'}
    (W/'aede-ia'/'FACE_STOP').unlink(missing_ok=True)
    n=lance(); ntfy['gestes'][:]=[sg(gp('r1'),10**400),sg(gp('r1'),-5),sg(gp('r1'))]; serveur('citadelle-2',TK); V('R1 message piégé : le bon geste passe quand même',lance()==n+1)
    t=int(time.time()*1000); o,no=sg(gr('oui'),t-5000),sg(gr('non'),t); ntfy['gestes'][:]=[no]; serveur('aede-ia',TK); ntfy['gestes'][:]=[o,no]; serveur('aede-ia',TK); D=[f.name for f in (W/'aede-ia').glob('DECISION*_q9.md')]; V('R2 un Oui en retard n’écrase pas le Non',len(D)==1 and '_NON_' in D[0],D)
    bad=b'#!/bin/bash\nexit 3\n'; ST['script']=bad; hb=hashlib.sha256(bad).hexdigest(); ntfy['annonces'].clear(); ntfy['gestes'][:]=[sg(gp('r4',hb))]; serveur('citadelle-2',TK); ntfy['gestes'].append(sg(gp('r4',hb))); serveur('citadelle-2',TK); L=[json.loads(x)['e'] for x in ntfy['annonces']]; V('R4 échec redit échec, jamais « déjà fait »',L==['recu','echec','echec'],L)
    ST['script']=SC; n=lance(); ntfy['gestes'][:]=[sg(gp('r4'))]; serveur('citadelle-2',TK); V('R3 script corrigé sous le même numéro : posé',lance()==n+1)
    ST['dlg']='MARCHE'; n=len(APP); ntfy['gestes'][:]=[sg({'acte':'dialogue','serveurs':['citadelle-2'],'etat':'ARRET'})]; serveur('citadelle-2',TK); a1=[x[1] for x in APP[n:]]; ST['dlg']='ARRET'; n=len(APP); serveur('citadelle-2',TK); a2=[x[1] for x in APP[n:]]; V('R5 arrêt immédiat, puis GitHub reprend la main',a1==['disable','stop'] and a2==['enable'] and not J('citadelle-2')['pont'],(a1,a2)); n=len(APP); serveur('citadelle-2',TK); V('R5 ensuite plus rien',len(APP)==n)
    ntfy['gestes'].clear(); ST['dem']=[dict(P,id='r3')]; p=ouvrir(b); p.cdp.send('WebAuthn.addVirtualAuthenticator',{'options':{'protocol':'ctap2','transport':'usb'}}) if 0 else None
    base=dict(v='aede-face-1',acte='poser',serveurs=TOUS,id='r3',nom='X.sh',t=int(time.time()*1000),alea='0'*32); met=lambda e:(p.evaluate("e=>localStorage.setItem('gestes',JSON.stringify(e))",e),p.reload(),p.wait_for_timeout(900),p.locator('#ndec').click(),p.wait_for_timeout(900))
    ok4={s:'ok' for s in TOUS}; E0=dict(h='0'*32,m='{}',t=base['t'],parti=True,rep=ok4)
    met({'r3':dict(E0,g=dict(base,sha='1'*64))}); V('R3 autre empreinte : pas affiché fait',p.locator('[data-a=face]').count()==1 and 'fait ✓' not in txt(p),txt(p))
    met({'r3':dict(E0,g=dict(base,sha=H),parti=False,rep={})}); n7=len(ntfy['gestes']); p.wait_for_timeout(2600); V('R7 fermé avant l’envoi : repart tout seul',len(ntfy['gestes'])==n7+1 or 'Signé et envoyé' in txt(p),txt(p))
    vieux=base['t']-8*36*10**5; met({'r3':dict(E0,g=dict(base,sha=H,t=vieux),t=vieux,rep={})}); V('R4 geste sans réponse : dit et refaisable','n’a pas eu de réponse' in txt(p) and p.locator('[data-a=face]').count()==1,txt(p))
    ST['dem']=[Q]; gq=dict(v='aede-face-1',acte='reponse',serveurs=['aede-ia'],id=Q['id'],choix='oui',phrase=Q['oui'],t=base['t'],alea='0'*32); met({Q['id']:dict(E0,g=gq,rep={'aede-ia':'ok'})}); p.locator('[data-a=revoir]').click(); p.wait_for_timeout(200); V('R8 l’ancienne réponse reste dite','reste valable' in txt(p),txt(p)); V('R8 tient',max(deb(p))<=1,deb(p)); p.screenshot(path='r8.png'); p.locator('[data-a=non]').click(); p.wait_for_timeout(900); V('R8 Face ID annulé : toujours dite','reste valable' in txt(p),txt(p)); p.locator('[data-a=garde]').click(); p.wait_for_timeout(200); V('R8 garder',Q['oui'] in txt(p))
    ST['dlg']='ARRET'; met({'-dialogue':dict(E0,g=dict(v='aede-face-1',acte='dialogue',serveurs=IA,etat='MARCHE',t=base['t'],alea='0'*32),rep={s:'ok' for s in IA})}); V('R5 reprise en attente, pas « en marche »','reprise en attente' in txt(p),txt(p)); ST['dlg']='MARCHE'
    ST['ordre']={"nom":"X.sh","script":base64.b64encode(SC).decode()}; ST['dem']=[dict(P,id='r6')]; 
    p.context.close(); ST['os']='ordre_aede-ia'; ST['k']={"cle":k,"id":i,"actifs":TOUS}; p=ouvrir(b); c2=p.cdp.send('WebAuthn.clearCredentials',{'authenticatorId':p.aid}); V('R6 un serveur déjà fait par GitHub : bouton pour les autres',p.locator('[data-a=face]').count()==1,txt(p))
    vu=p.evaluate("async()=>{let g;navigator.credentials.get=async o=>{g=new TextDecoder().decode(o.publicKey.challenge);throw 0};document.querySelector('[data-a=face]').click();await new Promise(r=>setTimeout(r,200));return JSON.parse(g).serveurs}"); V('R6 il n’est pas signé une 2e fois',vu==IA,vu); ST['ordre']=None; ST['os']=None
    V('pas d’erreur de page (2)',not p.err,p.err)
    p.evaluate("()=>localStorage.removeItem('gestes')"); p.reload(); p.wait_for_timeout(900); p.locator('#ndec').click(); p.wait_for_timeout(900); ST['dko']=True; maj(p); V('D dialogue illisible : dernier état connu, et c’est dit','(dernier relevé)' in txt(p) and 'inconnu' not in txt(p),txt(p)); V('D tient',max(deb(p))<=1,deb(p)); p.evaluate("()=>localStorage.removeItem('dlg')"); maj(p); V('D jamais lu : inconnu','inconnu' in txt(p),txt(p)); ST['dko']=False; maj(p)
    # geste perdu en route alors que la page le croit envoyé : elle le redépose
    ntfy['gestes'].clear(); ntfy['annonces'].clear(); q0=int(time.time()*1000)-100000
    met({'r3':dict(E0,g=dict(base,sha=H,t=q0),t=q0,m='PERDU',rep={})}); ST['ordre']=None; p.wait_for_timeout(1500); V('C geste sans réponse après 90 s : redéposé une fois',ntfy['gestes'].count('PERDU')==1,ntfy['gestes']); maj(p); V('C pas de rafale',ntfy['gestes'].count('PERDU')==1)
    # annonce refusée puis acceptée
    G3=importlib.util.module_from_spec(sp); sp.loader.exec_module(G3); app=[]
    class RQ:
        Request=staticmethod(lambda *a,**k:0)
        @staticmethod
        def urlopen(*a,**k):
            app.append(1)
            if len(app)<3: raise OSError
            import io; return io.BytesIO()
    import types; G3.urllib=types.SimpleNamespace(request=RQ); G3.time=types.SimpleNamespace(sleep=lambda x:None); G3.annoncer('aede-ia','0'*64,'ok'); V('C annonce refaite jusqu’à trois fois',len(app)==3)
    # la boîte : réponses inattendues, le serveur attend sans rien lancer
    G2=importlib.util.module_from_spec(sp); sp.loader.exec_module(G2)
    for x in (b'',b'[]',b'{}',b'{"gestes":1}',b'<html>',b'{"gestes":[1,null,{"a":2}]}',b'\xff'):
        G2.lire=lambda u,m,coupe=False,x=x:x
        try: v=G2.recus()
        except G2.Panne: v='panne'
        V('B boîte '+repr(x)[:26],v in ('panne',[]),v)
    # attaques directes sur le vérificateur, à partir d'un vrai geste
    F.subprocess=subprocess; F.ETAT=str(W)
    def ess(t,cle=PEM,T0=None):
        try: F.verifier(t if isinstance(t,str) else json.dumps(t),T0 or time.time(),str(cle)); return True
        except F.Refus: return False
    m=json.loads(g0); un=lambda s:base64.urlsafe_b64decode(s+'='*(-len(s)%4)); en=lambda x:base64.urlsafe_b64encode(x).decode().rstrip('=')
    V('A geste vrai accepté',ess(g0)); V('A expiré',not ess(g0,T0=time.time()+7300)); V('A futur',not ess(g0,T0=time.time()-900))
    cd=json.loads(un(m['c'])); gx=json.loads(un(cd['challenge']))
    def ch(**k): x=dict(cd,challenge=en(json.dumps(dict(gx,**k)).encode())); return dict(m,c=en(json.dumps(x).encode()))
    V('A empreinte changée',not ess(ch(sha='0'*64))); V('A serveur changé',not ess(ch(serveurs=['citadelle-2']))); V('A date changée',not ess(ch(t=int(time.time()*1000)+1)))
    V('A origine changée',not ess(dict(m,c=en(json.dumps(dict(cd,origin='https://x.example')).encode()))))
    a=bytearray(un(m['a'])); a[32]&=~4; V('A sans Face ID',not ess(dict(m,a=en(bytes(a)))))
    subprocess.run(f'openssl ecparam -name prime256v1 -genkey -noout -out {W}/z; openssl pkey -in {W}/z -pubout -out {W}/z.pem',shell=True,capture_output=True); V('A autre clé',not ess(g0,W/'z.pem'))
    s=un(m['s']); 
    L=s[1]; rl=s[3]; r_=s[4:4+rl]; sv=int.from_bytes(s[6+rl:],'big'); N=0xFFFFFFFF00000000FFFFFFFFFFFFFFFFBCE6FAADA7179E84F3B9CAC2FC632551; o=(N-sv).to_bytes(33,'big').lstrip(b'\0'); o=(b'\0' if o[0]>127 else b'')+o; s2=b'\x30'+bytes([4+rl+len(o)])+b'\x02'+bytes([rl])+r_+b'\x02'+bytes([len(o)])+o
    t2=json.dumps(dict(m,s=en(s2))); V('A signature jumelle : même repère',F.verifier(t2,time.time(),str(PEM))[1]==F.verifier(g0,time.time(),str(PEM))[1])
    n=lance(); ntfy['gestes'][:]=[t2]; serveur('aede-ia',PEM); V('A signature jumelle : pas de seconde pose',lance()==n)
    F.subprocess=subprocess; F.ETAT=str(W); import random
    bad=0
    for _ in range(3000):
        z=bytearray(g0.encode()); 
        for _ in range(random.randint(1,4)): z[random.randrange(len(z))]=random.randrange(32,127)
        z=z.decode()
        try:
            if json.loads(z)==m: continue
        except ValueError: pass
        if _ <300 or random.random()<.1:
            if ess(z):
                j=json.loads(z); mm=[un(j[q]) for q in 'cas']; bad+= mm!=[un(m[q]) for q in 'cas']  # mêmes octets une fois décodés = même geste
    V('A 3000 altérations au hasard : aucune acceptée',bad==0,bad)
    V('A ordures',not any(ess(x) for x in ['','[]','null','{}','{"c":1,"a":2,"s":3}','['*3000,'{"c":"e30","a":"e30","s":"e30"}']))
    serveur('aede-ia',PEM);(W/'aede-ia'/'FACE_STOP').write_text(''); ST['dem']=[]; n=lance(); serveur('aede-ia',PEM); V('A arrêt d’urgence',lance()==n)
print(sum(OK),'/',len(OK))
