import fitz,re,json,os
from PIL import Image
d=fitz.open('progra.pdf');Z=2.2
heads=[]
for i,p in enumerate(d):
  if i==11: continue  # tableau récapitulatif
  for b in p.get_text('blocks'):
    t=b[4].replace('\n',' ').strip()
    if re.match(r'(LUNDI|MARDI|MERCREDI|JEUDI|VENDREDI|SAMEDI|DIMANCHE)\s+\d+',t): heads.append((i,b[1]-14,t))
heads.sort()
TOP,BOT=40,842-40
def seg(p,y0,y1):
  pg=d[p];pm=pg.get_pixmap(matrix=fitz.Matrix(Z,Z),clip=fitz.Rect(30,y0,566,y1));return Image.frombytes('RGB',(pm.width,pm.height),pm.samples)
def trim(im):
  # retire les bandes blanches en bas
  import numpy as np;a=np.asarray(im.convert('L'));rows=np.where(a.min(axis=1)<245)[0]
  return im.crop((0,0,im.width,min(im.height,rows.max()+20))) if len(rows) else None
out={}
MAP=[('ROW × DOUBLE','2026-12-29'),('GO BIG','2026-12-14'),('JUNGLE','2026-12-15'),('VEGAS','2026-12-16'),('Push press HEAVY','2026-12-17'),('BIG FRESHY','2026-12-18'),('KELLY','2026-12-19'),('DOUBLE-UNDERS','2026-12-21'),('PARTNER OPEN','2026-12-22'),('12 DAYS','2026-12-23'),('TURKISH','2026-12-24'),('SCAREDY','2026-12-28'),('EMOM','2026-12-30'),('ROW X THRUSTERS','2027-01-04')]
os.makedirs('img',exist_ok=True)
for n,(p,y,t) in enumerate(heads):
  ep,ey=(heads[n+1][0],heads[n+1][1]) if n+1<len(heads) else (len(d)-1,BOT)
  parts=[];cp,cy=p,max(TOP,y)
  while (cp,cy)<(ep,ey):
    y1=ey if cp==ep else BOT
    if cp==11: cp+=1;cy=TOP;continue
    if y1-cy>8:
      im=trim(seg(cp,cy,y1))
      if im: parts.append(im)
    cp+=1;cy=TOP
  date=next((dt for k,dt in MAP if k.lower() in t.lower()),None)
  print(t[:50],'->',date,len(parts))
  if not date or not parts: continue
  W=max(i.width for i in parts);H=sum(i.height for i in parts)
  can=Image.new('RGB',(W,H),'white');yy=0
  for i in parts: can.paste(i,(0,yy));yy+=i.height
  can.save(f'img/{date}.jpg',quality=82,optimize=False);out[date]=f'prog/img/{date}.jpg'
json.dump({'source':'PROGRA BOX','dates':sorted(out)},open('img/index.json','w'))
