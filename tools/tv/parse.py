#!/usr/bin/env python3
"""Lit l'export texte du doc PROGRA BOX et produit tv.json (contenu de l'écran TV de la box).
Usage : python3 tools/tv/parse.py <progra.txt> [prog.json] [tv.json]
Chaque séance du doc est rattachée à une date de prog.json par son titre (WOD principal)."""
import re,sys,json,unicodedata
src=sys.argv[1];pj=sys.argv[2] if len(sys.argv)>2 else 'prog.json';out=sys.argv[3] if len(sys.argv)>3 else 'tv.json'
T=open(src,encoding='utf-8-sig').read().replace('\r','')
L=T.split('\n')
DAY=re.compile(r'^\s*(LUNDI|MARDI|MERCREDI|JEUDI|VENDREDI|SAMEDI|DIMANCHE)\b\s+(\d{1,2})?\s*([A-ZÉÛa-zéû\.]*)\s+(.*)$')
def nrm(s):s=unicodedata.normalize('NFD',s);s=''.join(c for c in s if unicodedata.category(c)!='Mn');s=re.sub(r'[^a-z0-9]+',' ',s.lower()).strip();return ' '.join(w for w in s.split() if w not in('x','et','and','the','de','du'))
CAPS=re.compile(r"^[A-ZÀ-ÖØ-Ý0-9][A-ZÀ-ÖØ-Ý0-9 ·'’&/+\-–:!?.()×#%]*$")
TIME=re.compile(r'\s+(\d{1,2}(?:\s*[–-]\s*\d{1,2}(?::\d{2})?)?)\s*:?\s*$')
KEY=re.compile(r"^(WARM[ -]?UP|SKILL|WOD|ACCESSORY|ACCESSOIRE|FOCUS|COOL[ -]?DOWN|FINISHER|STRENGTH|FORCE|MOBILIT|ÉTIREMENT|RETOUR AU CALME|TEST)\b")
def is_head(s):
    s=s.strip()
    if not s or s.startswith('▸') or len(s)>60 or s.endswith(':'): return False
    if not KEY.match(s): return False
    if s.startswith('TEST') and not TIME.search(s): return False
    if re.match(r'^WOD\s+(NO[EË]L|DU|SUR)',s): return False
    return bool(CAPS.match(s))
sess=[];cur=None
for ln in L:
    m=DAY.match(ln)
    if m and not ln.startswith('\t'):
        rest=m.group(4).strip()
        title=re.sub(r'\s{2,}\S+$','',rest).strip() if re.search(r'\s{2,}',rest) else rest
        cur={'day':m.group(1),'title':title.strip().lstrip(':·–- ').strip(),'lines':[]};sess.append(cur);continue
    if cur is not None: cur['lines'].append(ln)
def parse(s):
    lines=s['lines'];o={'title':s['title'],'stim':'','versions':[],'notes':[],'blocks':[],'focus':[]}
    i=0;mode=None;blk=None;blank=False;lastlab=None
    while i<len(lines):
        raw=lines[i];t=raw.strip();i+=1
        if t in('WARM UP & SKILLS','WOD & Focus'):mode='blocks';blk=None;continue
        if mode!='blocks':
            if t=='STIMULUS':mode='stim';continue
            if t=='VERSIONS':mode='ver';continue
            if mode in('stim','ver','note') and is_head(t) and t not in('RX','INTER','DÉB','DEB','SCALED','RX+','ÉLITE','ELITE'):
                mode='note';o['notes'].append({'h':t,'t':''});continue
            if not t:continue
            if mode=='stim':o['stim']=(o['stim']+' '+t).strip()
            elif mode=='ver':
                if t in('RX','INTER','DÉB','DEB','SCALED','RX+','ÉLITE','ELITE'):lastlab=t;o['versions'].append({'l':t,'t':''})
                elif o['versions']:o['versions'][-1]['t']=(o['versions'][-1]['t']+' '+t).strip()
            elif mode=='note' and o['notes']:o['notes'][-1]['t']=(o['notes'][-1]['t']+'\n'+t).strip()
            continue
        if re.fullmatch(r'[_\-–—\s]+',t or '_'):t=''
        if not t:
            if blk is not None: blank=True
            continue
        if is_head(t) and not raw.startswith('\t'):
            tm=TIME.search(t);h=TIME.sub('',t).strip() if tm else t
            blk={'h':h,'tm':tm.group(1).replace(' ','') if tm else '','t':[],'f':[]};o['blocks'].append(blk);blank=False;continue
        if blk is None:continue
        if t.startswith('▸'):
            f=t.lstrip('▸').strip()
            (o['focus'] if (blank and blk['h'].startswith('WOD')) else blk['f']).append(f);continue
        if blank and blk['f']: # texte après une ligne vide : nouveau paragraphe du même bloc
            pass
        blk['t'].append(t);blank=False
    for b in o['blocks']:b['t']='\n'.join(b['t']).strip()
    keep=[]
    for b in o['blocks']:
        if b['h'].startswith('FOCUS'):
            o['focus']+=b['f']+([x for x in b['t'].split('\n') if x.strip()] if b['t'] else [])
        else: keep.append(b)
    o['blocks']=keep
    # Déroulé de la séance : « 0–4 brief · 4–13 général · … » (minutes depuis le début du cours)
    for l in lines:
        segs=re.findall(r'(\d{1,3})\s*[–-]\s*(\d{1,3})\s+([^·;\n]+)',l)
        if len(segs)>=3 and ('DÉROUL' in l.upper() or re.match(r'\s*0\s*[–-]',l)):
            o['tl']=[{'a':int(a),'b':int(b),'l':x.strip().rstrip('.').strip()} for a,b,x in segs];break
    return o
S=[parse(s) for s in sess]
P=json.load(open(pj))['wods']
tv={}
used=set()
def wtitles(w):
    r=[w.get('title','')]+[x.get('title','') for x in (w.get('more') or [])]
    return [nrm(x) for x in r if x]
for d,w in sorted(P.items()):
    if not w:continue
    ts=wtitles(w);best=None
    for k,s in enumerate(S):
        if k in used:continue
        n=nrm(s['title'])
        def ok(t):
            if not n or not t:return False
            if n==t or n in t or t in n:return True
            a,b=set(n.split()),set(t.split());return len(a&b)>=max(2,int(.6*min(len(a),len(b))+.5))
        if any(ok(t) for t in ts):best=k;break
    if best is None:continue
    used.add(best);tv[d]=S[best]
miss=[s['title'] for k,s in enumerate(S) if k not in used]
try:
    _old=json.load(open(out)).get('days',{})
except Exception:_old={}
for d,x in tv.items():
    if isinstance(_old.get(d),dict) and _old[d].get('adapt'):x['adapt']=_old[d]['adapt']
json.dump({'v':1,'days':tv},open(out,'w'),ensure_ascii=False,indent=0)
print('séances doc:',len(S),'rattachées:',len(tv));print('non rattachées:',miss)
