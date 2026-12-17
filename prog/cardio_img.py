# Images des séances Cardio (doc CARDIO & CORE ABS) pour les coachs.
# 1) Lire le doc en vue /mobilebasic dans le navigateur, extraire chaque ligne du tableau (nom | warm-up | séance, gras = **…**) dans prog/cardio_data.json
# 2) Adapter `SEMAINES` ci-dessous, lancer depuis la racine : python3 prog/cardio_img.py
# 3) Les images vont dans progimg/cardio-AAAA-MM-JJ.jpg et la clé 'cardio' de progimg/index.json est complétée.
import os,json as _j
import json,html,re
from playwright.sync_api import sync_playwright
D=json.load(open('prog/cardio_data.json'))
# Une ligne par semaine : (titre, dates) ; les lignes de cardio_data.json suivent le même ordre
SEMAINES=[('CARDIO & CORE ABS · DU 21 AU 27 DÉCEMBRE',['2026-12-21','2026-12-22']),
 ('CARDIO & CORE ABS · DU 28 DÉCEMBRE AU 3 JANVIER',['2026-12-28','2026-12-29','2026-12-30']),
 ('CARDIO & CORE ABS · DU 4 AU 10 JANVIER',['2027-01-04','2027-01-05','2027-01-06','2027-01-07']),
 ('CARDIO & CORE ABS · DU 11 AU 17 JANVIER',['2027-01-11','2027-01-12','2027-01-13','2027-01-14'])]
dates=[d for _,L in SEMAINES for d in L];TITRES={d:t for t,L in SEMAINES for d in L}
assert len(dates)==len(D)
def cell(t):
    out=[]
    for line in t.split('\n'):
        parts=re.split(r'(\*\*.*?\*\*)',line);h=''
        for p in parts:
            if p.startswith('**') and p.endswith('**') and len(p)>=4: h+='<b>'+html.escape(p[2:-2])+'</b>'
            else: h+=html.escape(p)
        out.append('<p>'+(h.replace('  ','&nbsp; ') if h.strip() else '&nbsp;')+'</p>')
    return ''.join(out)
with sync_playwright() as pw:
    b=pw.chromium.launch();pg=b.new_page(viewport={'width':590,'height':800},device_scale_factor=2)
    for d,(n,w,s) in zip(dates,D):
        doc=f"""<html><head><style>body{{margin:0;background:#fff;font-family:Arial,Helvetica,sans-serif;color:#000}}
        .wrap{{padding:14px 12px 16px}} .t{{font-size:12px;font-weight:700;letter-spacing:.06em;color:#444;margin:0 0 6px}}
        table{{border-collapse:collapse;width:100%;table-layout:fixed}} td{{border:1px solid #000;padding:6px 7px;vertical-align:top;font-size:14.5px;line-height:1.25}}
        td p{{margin:0}} th{{border:1px solid #000;font-weight:400;font-size:14.5px;padding:6px;text-align:center}}</style></head><body><div class="wrap" id="w">
        <p class="t">{html.escape(TITRES[d])}</p>
        <table><colgroup><col style="width:24%"><col style="width:33%"><col style="width:43%"></colgroup>
        <tr><th></th><th>WARM UP</th><th>SÉANCE</th></tr>
        <tr><td>{cell(n)}</td><td>{cell(w)}</td><td>{cell(s)}</td></tr></table></div></body></html>"""
        pg.set_content(doc);pg.locator('#w').screenshot(path=f'/tmp/cardio-{d}.png')
    b.close()
from PIL import Image
for d in dates:
    im=Image.open(f'/tmp/cardio-{d}.png').convert('RGB');im.save(f'progimg/cardio-{d}.jpg',quality=85);print(d,im.size)
J=_j.load(open('progimg/index.json'));J['cardio']=sorted(set(J.get('cardio',[]))|set(dates));_j.dump(J,open('progimg/index.json','w'))
