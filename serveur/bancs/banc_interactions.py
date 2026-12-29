import json
from playwright.sync_api import sync_playwright
src=open('/home/claude/godgift-core/reseau/interactions.html').read().replace("script-src 'sha256-SCEAU'","script-src 'unsafe-inline'")
R=open('/tmp/r.json').read();ok=True
def t(n,c):
    global ok;ok&=bool(c);print('VERT' if c else 'ROUGE',n)
with sync_playwright() as p:
    b=p.chromium.launch()
    for w,h in [(1366,650),(1920,1080),(390,664),(360,640)]:
        pg=b.new_page(viewport={'width':w,'height':h});er=[];pg.on('pageerror',lambda e:er.append(str(e)))
        pg.route('**/*',lambda r:r.fulfill(body=R,content_type='application/json',headers={'access-control-allow-origin':'*'}) if 'reseau.json' in r.request.url else r.fulfill(body=src,content_type='text/html'))
        pg.goto('https://x.test/');pg.wait_for_selector('#carte svg .n')
        t(f'{w} sans erreur',not er) or print(er)
        t(f'{w} un seul ecran',pg.evaluate("document.documentElement.scrollHeight<=innerHeight&&document.documentElement.scrollWidth<=innerWidth&&[...document.querySelectorAll('button')].filter(b=>b.offsetParent).every(b=>{const r=b.getBoundingClientRect();return r.bottom<=innerHeight&&r.right<=innerWidth})"))
        t(f'{w} suite entiere',pg.evaluate("[...document.querySelectorAll('.m')].every(m=>m.getBoundingClientRect().bottom<=document.querySelector('#suite').getBoundingClientRect().bottom+1)"))
        pg.screenshot(path=f'/tmp/im/i{w}.png')
        n=pg.inner_text('#leg');print(repr(n),pg.inner_text('#dit'))
        pg.click('#jouer');pg.wait_for_timeout(1700);t(f'{w} rejeu',pg.locator('.fl.on').count()==2 and pg.inner_text('#dit').startswith('2/'));pg.click('#jouer')
        while pg.is_enabled('#ap'):
            pg.click('#ap');t(f'{w} debat '+pg.inner_text('#rang'),pg.evaluate("[...document.querySelectorAll('.m')].every(m=>m.getBoundingClientRect().bottom<=document.querySelector('#suite').getBoundingClientRect().bottom+1)"))
    b.close()
print('BANC','VERT' if ok else 'ROUGE')
