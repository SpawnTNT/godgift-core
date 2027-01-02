"""Banc des deux vues du cockpit public : le visiteur ne voit que le jeu, Arthur garde tout. Usage : banc_vue.py <copie scellée de index.html, avec cle_face.json, valider.json et gestes.json à côté> <reseau.json>"""
import os, sys; C = os.path.dirname(os.path.abspath(sys.argv[1]))
import json,re,datetime as D
from playwright.sync_api import sync_playwright
d=json.load(open(sys.argv[2],encoding='utf-8')); z=lambda m:(D.datetime.now(D.timezone.utc)-D.timedelta(minutes=m)).strftime('%Y-%m-%dT%H:%M:%SZ'); lu=lambda t:D.datetime.fromisoformat(t.replace('Z','+00:00')); e_=D.datetime.now(D.timezone.utc)-lu(d['maj'])
for c_ in d['citadelles']: c_['vu']=(lu(c_['vu'])+e_).strftime('%Y-%m-%dT%H:%M:%SZ')  # un relevé d'il y a une heure est rejoué à l'heure d'ici : sinon le banc accuse des citadelles qui vont bien
d['maj']=z(0)
html=open(sys.argv[1],encoding='utf-8').read(); N=[0,0]
def ok(n,c,x=''): N[0 if c else 1]+=1; print(('VERT  ' if c else 'ROUGE ')+n+('' if c else '  '+str(x)[:300]))
PUB=['En direct','La partie','Messages','Citadelles']  # la carte d'abord (Arthur, 30/12/2026)
with sync_playwright() as p:
    b=p.chromium.launch()
    def page(w,h,hash='#visiteur',stock=None):
        c=b.new_context(locale='fr-FR',viewport={'width':w,'height':h}); g=c.new_page(); g.errs=[]; g.vus=[]; g.on('pageerror',lambda e:g.errs.append(str(e)))
        def r(route):
            u=route.request.url; g.vus.append(u)
            if re.match(r'https://spawntnt\.github\.io/godgift-core/(\?.*)?$',u): route.fulfill(body=html,content_type='text/html')
            elif 'spawntnt.github.io' in u and u.split('?')[0].split('/')[-1] in('cle_face.json','valider.json','gestes.json'): route.fulfill(body=open(C+'/'+u.split('?')[0].split('/')[-1]).read(),content_type='application/json')
            elif 'githubusercontent' in u and u.split('?')[0].endswith('.json'): route.fulfill(json=d,headers={'access-control-allow-origin':'*'})
            else: route.abort()
        g.route('**/*',r)
        if stock: g.add_init_script("for(const [k,v] of Object.entries(%s))localStorage.setItem(k,v)"%json.dumps(stock))
        g.goto('https://spawntnt.github.io/godgift-core/'+hash); g.wait_for_timeout(1800); return g
    vis=lambda g:g.evaluate("()=>[...document.querySelectorAll('#p>section')].filter(s=>s.offsetWidth).map(s=>s.getAttribute('aria-label'))")
    nav=lambda g:g.evaluate("()=>[...document.querySelectorAll('nav .d')].map(s=>s.textContent)")
    for w,h in((390,700),(360,600),(1366,700)):
        g=page(w,h); ok(f'{w} visiteur : quatre pages, la carte en premier',vis(g)==PUB and nav(g)==PUB,(vis(g),nav(g)))
        t=g.evaluate("document.body.innerText"); ok(f'{w} visiteur : rien à valider, aucun réglage',not re.search(r'Valider|À faire|Notifications|Tour de guet|Face ID',t),t)
        ok(f'{w} visiteur : la page Valider, les visites et le guet ne sont même pas lus',not any(x in u for u in g.vus for x in('valider.json','api/visites','api/guet','DIALOGUE')),g.vus)
        ok(f'{w} visiteur : tout tient sur l’écran',g.evaluate("()=>{const r=document.getElementById('pr').getBoundingClientRect(),n=document.getElementById('nv').getBoundingClientRect();return document.documentElement.scrollHeight<=innerHeight+1&&r.height>=44&&r.bottom<=n.top+1}"))
        for i,x in enumerate(PUB):
            g.locator('nav .d').nth(i).click(); g.wait_for_timeout(700)
            v=g.evaluate("()=>[...document.querySelectorAll('#p>section')].find(s=>{const r=s.getBoundingClientRect();return r.width&&Math.abs(r.left-document.getElementById('p').getBoundingClientRect().left)<3})?.getAttribute('aria-label')"); ok(f'{w} bouton {x}',v==x and g.locator('nav .d[aria-current=true]').text_content()==x,v)
        g.locator('#pac button').click(); g.wait_for_timeout(200); t=''; lus=0; dep=False  # la liste entière s'ouvre au toucher (Arthur, 01/01/2027)
        while True:
            t+=g.locator('#aru').text_content(); lus+=g.locator('#aru>li b').count()
            dep=dep or g.evaluate("()=>{const u=document.getElementById('aru').getBoundingClientRect();return[...document.querySelectorAll('#aru>li')].some(l=>l.getBoundingClientRect().bottom>u.bottom+1)}")
            if g.locator('#ard').is_disabled(): break
            g.locator('#ard').click()
        ok(f'{w} visiteur : chaque arrivée montre sa date, son heure, et qui de nos IA a dit bonjour',re.search(r'\d\d/\d\d à \d\d:\d\d',t) and (not (d.get('partie') or {}).get('saluees') or re.search(r'lui a dit bonjour le \d\d/\d\d à',t)),t)
        ok(f'{w} visiteur : la liste des arrivées est entière et ne déborde pas',lus==int(g.locator('#arn').inner_text())==int(g.locator('#pj').inner_text()) and not dep,(lus,dep))
        g.locator('#arx').click(); ok(f'{w} visiteur : la liste se referme',not g.evaluate("()=>document.getElementById('arr').open"))
        t=g.evaluate("()=>['pa','sig','msg','vt','frais','s','cits'].map(i=>document.getElementById(i)?.textContent||'').join('|')+[...document.querySelectorAll('#p>section')].filter(s=>s.offsetWidth).map(s=>s.textContent).join('|')")
        ok(f'{w} visiteur : ni répétitions, ni contrôles automatiques, ni annonces techniques, ni compte des essais',not re.search(r'537d|masqué|s’annonce|se relie|Contrôle croisé|contrôle VERT|Preuve : ',t),re.findall(r'.{30}(?:537d|masqué|s’annonce|se relie|Contrôle croisé|contrôle VERT|Preuve : ).{30}',t)[:3])
        ok(f'{w} visiteur : la carte montre le réseau vivant, sans les bancs d’essai',len((g.locator('#s').get_attribute('data-ids') or '').split())>=3 and not any(c['essai'] and c['id'] not in d.get('noms',{}) and c['id'] in g.locator('#s').get_attribute('data-ids') for c in d['citadelles']) and int(g.locator('#s').get_attribute('data-image') or 0)>3,g.locator('#s').get_attribute('data-ids'))
        ok(f'{w} visiteur : les vrais échanges restent',all(x in t for x in('Claude','ChatGPT','Gemini')) and g.locator('#msg>li').count()>=3,t[:200])
        ok(f'{w} visiteur : aucune erreur',not g.errs,g.errs)
    TOUT=['En direct','Valider','Joueurs','Échanges','Citadelles','Suivi']; VOLETS={'Joueurs':['La partie','Visites'],'Échanges':['Messages','Entraide'],'Citadelles':['Citadelles','Historique'],'Suivi':['Versions','À faire','Tour de guet']}
    for w,h in((375,650),(390,844),(360,560),(1366,700)):  # 31/12/2026 : le style de l'app, sans rien couper ni cacher sous le menu
        g=page(w,h); ok(f'{w}x{h} : un astre par citadelle, par message et par arrivée',all(g.locator(x+' .as').count()==g.locator(x+y).count()>0 for x,y in(('#cit','>.pan'),('#msg','>li'),('#pa','>li'))))
        ok(f'{w}x{h} : quatre icônes au menu, rien ne dépasse',g.locator('nav .d svg').count()==4 and g.evaluate("()=>{const n=document.getElementById('nv').getBoundingClientRect();return n.bottom<=innerHeight+1&&n.left>=0&&n.right<=innerWidth&&[...document.querySelectorAll('#cit .pan')].every(x=>x.scrollHeight<=x.clientHeight+1&&x.getBoundingClientRect().bottom<=n.top+1)}"))
    for n,ha,s in(('adresse #pilote','#pilote',None),):
        g=page(390,700,ha,s); ok(f'Arthur, {n} : six pages dans l’ordre',vis(g)==TOUT and nav(g)==TOUT,(vis(g),nav(g))); ok(f'Arthur, {n} : Valider est lu, bouton public caché',any('valider.json' in u for u in g.vus) and not g.locator('#pr').is_visible() and not g.errs,g.errs)
    for w,h in((390,700),(390,664),(360,560),(430,860),(1366,700)):  # 02/01/2027 : onze pages en six, trois volets au plus ; rien de perdu, rien de coupé
        g=page(w,h,'#pilote'); ok(f'pilotage {w}x{h} : six icônes, toutes à l’écran, aucune page à faire glisser dans le menu',g.locator('nav .d svg').count()==6 and g.evaluate("()=>[...document.querySelectorAll('nav .d')].every(b=>{const r=b.getBoundingClientRect();return r.left>=0&&r.right<=innerWidth&&r.bottom<=innerHeight+1&&b.scrollWidth<=b.clientWidth+1})"))
        ok(f'pilotage {w}x{h} : les mots du menu ne se touchent pas',g.evaluate("()=>{const l=[...document.querySelectorAll('nav .d')].map(b=>{const r=document.createRange();r.selectNodeContents(b.lastChild);return r.getBoundingClientRect()});return l.every((r,i)=>!i||r.left-l[i-1].right>=3)}"))
        vus=[]
        for i,n in enumerate(TOUT):
            g.locator('nav .d').nth(i).click(); g.wait_for_timeout(650)
            for k,v in enumerate(VOLETS.get(n,[n])):
                q=f'#p>section[aria-label="{n}"]'
                if n in VOLETS: g.locator(q+' .sg button').nth(k).click(); g.wait_for_timeout(200)
                x=g.evaluate("([n,v])=>{const s=n===v&&!document.querySelector(`#p>section[aria-label=\"${n}\"].gr`)?document.querySelector(`#p>section[aria-label=\"${v}\"]`):document.querySelector(`.gr>section[aria-label=\"${v}\"]`),r=s.getBoundingClientRect(),m=document.getElementById('nv').getBoundingClientRect();return {vu:r.width>200&&Math.abs(r.left)<60||innerWidth>999&&r.width>200,bas:r.bottom-m.top,dans:s.scrollHeight-s.clientHeight,large:s.scrollWidth-s.clientWidth,seuls:document.querySelectorAll(`#p>section[aria-label=\"${n}\"]>section:not([hidden])`).length}}",[n,v]); vus.append(v)
                ok(f'pilotage {w}x{h} · {v} : visible, entier, sous rien',x['vu'] and x['bas']<=1 and x['dans']<=1 and x['large']<=1 and x['seuls']==(1 if n in VOLETS else 0),x)
                if w==390 and h==700 and os.environ.get('IMG'): g.screenshot(path=f"{os.environ['IMG']}/ck_{len(vus):02d}.png")
        ok(f'pilotage {w}x{h} : les onze contenus d’avant sont tous là',sorted(vus)==sorted(['En direct','Valider','Visites','Entraide','Messages','Citadelles','Historique','À faire','Versions','La partie','Tour de guet'])); ok(f'pilotage {w}x{h} : aucune erreur',not g.errs,g.errs)
    SIGNE={'gestes':'{"a":{"t":1,"parti":true,"rep":{},"g":{"serveurs":[]}}}','cle_face':'x'}
    for w,h in((390,664),(360,560),(1366,700)):
        g=page(w,h,''); po=g.locator('#porte'); ok(f'{w} arrivée : Visiteur s’ouvre, Bâtisseur est annoncé fermé, plus un mot sur le pilotage',po.is_visible() and not g.locator('#app').is_visible() and g.locator('#porte a.bt').count()==1 and g.locator('#porte .bat').is_visible() and not re.search('Admin|Arthur|Face ID',po.inner_text()))
        ok(f'{w} arrivée : tout tient, gros boutons',g.evaluate("()=>[...document.querySelectorAll('#porte a.bt')].every(a=>{const r=a.getBoundingClientRect();return r.height>=80&&r.top>=0&&r.bottom<=innerHeight})&&document.documentElement.scrollHeight<=innerHeight+1"))
        ok(f'{w} arrivée : la page Valider n’est pas lue',not any('valider.json' in u for u in g.vus))
        g.locator('#porte a.bt').nth(0).click(); g.wait_for_timeout(1500); ok(f'{w} bouton Visiteur : quatre pages',vis(g)==PUB,vis(g))
        ok(f'{w} visiteur : pas de bouton vers le pilotage',not g.locator('.ac').is_visible())
        g.evaluate("()=>{location.hash='#pilote'}"); g.wait_for_timeout(1500); ok(f'{w} adresse de pilotage : onze pages',vis(g)==TOUT,vis(g)); ok(f'{w} aucune erreur',not g.errs,g.errs)
        g.context.close()
    g=page(390,700,'',SIGNE); ok('l’iPhone d’Arthur voit aussi la porte',g.locator('#porte').is_visible())
    g=page(390,700,'#pilote',SIGNE); ok('Admin garde ses gestes signés',g.evaluate("()=>!!localStorage.getItem('gestes')&&localStorage.getItem('cle_face')==='x'"))
    b.close()
print(N); sys.exit(bool(N[1]))
